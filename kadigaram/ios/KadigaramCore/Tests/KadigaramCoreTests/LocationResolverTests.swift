import CoreLocation
import XCTest
@testable import KadigaramCore

final class LocationResolverTests: XCTestCase {
    private let chennai = LocationResult(
        name: "Chennai, Tamil Nadu",
        latitude: 13.0827,
        longitude: 80.2707,
        timeZoneIdentifier: "Asia/Kolkata"
    )
    private let auckland = LocationResult(
        id: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!,
        name: "Auckland, New Zealand",
        latitude: -36.8509,
        longitude: 174.7645,
        timeZoneIdentifier: "Pacific/Auckland"
    )
    private let deviceTimeZone = TimeZone(identifier: "America/Toronto")!

    func testManualLocationTakesPrecedenceOverGPS() {
        let resolved = LocationResolver.resolve(
            isManualLocation: true,
            manualLocation: auckland,
            gpsLocation: chennai,
            deviceTimeZone: deviceTimeZone
        )

        XCTAssertEqual(resolved.source, .manual)
        XCTAssertEqual(resolved.name, "Auckland, New Zealand")
        XCTAssertEqual(resolved.coordinate.latitude, -36.8509, accuracy: 0.000_000_1)
        XCTAssertEqual(resolved.coordinate.longitude, 174.7645, accuracy: 0.000_000_1)
        XCTAssertEqual(resolved.timeZone.identifier, "Pacific/Auckland")
    }

    func testGPSIsUsedWhenManualModeIsOff() {
        let resolved = LocationResolver.resolve(
            isManualLocation: false,
            manualLocation: auckland,
            gpsLocation: chennai,
            deviceTimeZone: deviceTimeZone
        )

        XCTAssertEqual(resolved.source, .gps)
        XCTAssertEqual(resolved.name, chennai.name)
        XCTAssertEqual(resolved.coordinate.latitude, chennai.latitude, accuracy: 0.000_000_1)
        XCTAssertEqual(resolved.coordinate.longitude, chennai.longitude, accuracy: 0.000_000_1)
        XCTAssertEqual(resolved.timeZone, deviceTimeZone)
    }

    func testGPSUsesDeviceTimeZoneNotARemoteManualTimeZone() {
        let gps = LocationResult(
            name: "Current location",
            latitude: 1.3521,
            longitude: 103.8198,
            timeZoneIdentifier: "Asia/Singapore"
        )
        let resolved = LocationResolver.resolve(
            isManualLocation: false,
            manualLocation: auckland,
            gpsLocation: gps,
            deviceTimeZone: deviceTimeZone
        )

        XCTAssertEqual(resolved.timeZone, deviceTimeZone)
    }

    func testMissingGPSUsesStableChennaiFallback() {
        let first = LocationResolver.resolve(
            isManualLocation: false,
            manualLocation: auckland,
            gpsLocation: nil,
            deviceTimeZone: deviceTimeZone
        )
        let second = LocationResolver.resolve(
            isManualLocation: false,
            manualLocation: chennai,
            gpsLocation: nil,
            deviceTimeZone: deviceTimeZone
        )

        XCTAssertEqual(first, LocationResolver.fallback)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.source, .fallback)
        XCTAssertEqual(first.result.id, LocationResolver.fallback.result.id)
        XCTAssertEqual(first.coordinate.latitude, 13.0827, accuracy: 0.000_000_1)
        XCTAssertEqual(first.coordinate.longitude, 80.2707, accuracy: 0.000_000_1)
        XCTAssertEqual(first.timeZone.identifier, "Asia/Kolkata")
    }

    func testInvalidManualCoordinatesUseValidGPS() {
        let invalidCoordinates = [
            CLLocationCoordinate2D(latitude: .nan, longitude: 80),
            CLLocationCoordinate2D(latitude: .infinity, longitude: 80),
            CLLocationCoordinate2D(latitude: 13, longitude: .nan),
            CLLocationCoordinate2D(latitude: 13, longitude: .infinity),
            CLLocationCoordinate2D(latitude: -90.0001, longitude: 80),
            CLLocationCoordinate2D(latitude: 90.0001, longitude: 80),
            CLLocationCoordinate2D(latitude: 13, longitude: -180.0001),
            CLLocationCoordinate2D(latitude: 13, longitude: 180.0001),
        ]

        for coordinate in invalidCoordinates {
            let manual = LocationResult(
                name: "Invalid",
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                timeZoneIdentifier: nil
            )
            let resolved = LocationResolver.resolve(
                isManualLocation: true,
                manualLocation: manual,
                gpsLocation: auckland,
                deviceTimeZone: deviceTimeZone
            )
            XCTAssertEqual(resolved.source, .gps, "Did not use GPS for invalid coordinate \(coordinate)")
            XCTAssertEqual(resolved.coordinate.latitude, auckland.latitude, accuracy: 0.000_000_1)
            XCTAssertEqual(resolved.coordinate.longitude, auckland.longitude, accuracy: 0.000_000_1)
        }
    }

    func testInvalidManualCoordinatesWithoutGPSFallBackToChennai() {
        let manual = LocationResult(name: "Invalid", latitude: 91, longitude: 80, timeZoneIdentifier: nil)
        let resolved = LocationResolver.resolve(
            isManualLocation: true,
            manualLocation: manual,
            gpsLocation: nil,
            deviceTimeZone: deviceTimeZone
        )
        XCTAssertEqual(resolved, LocationResolver.fallback)
    }

    func testInvalidGPSCoordinatesFallBackToChennai() {
        let invalidCoordinates = [
            CLLocationCoordinate2D(latitude: .nan, longitude: 80),
            CLLocationCoordinate2D(latitude: 13, longitude: .infinity),
            CLLocationCoordinate2D(latitude: 91, longitude: 80),
            CLLocationCoordinate2D(latitude: 13, longitude: 181),
        ]

        for coordinate in invalidCoordinates {
            let gps = LocationResult(
                name: "Invalid",
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                timeZoneIdentifier: nil
            )
            let resolved = LocationResolver.resolve(
                isManualLocation: false,
                manualLocation: auckland,
                gpsLocation: gps,
                deviceTimeZone: deviceTimeZone
            )
            XCTAssertEqual(resolved, LocationResolver.fallback, "Accepted invalid coordinate \(coordinate)")
        }
    }

    func testMissingOrInvalidManualTimeZoneUsesDeviceTimeZone() {
        for identifier in [nil, "", "Not/A_Time_Zone"] {
            let manual = LocationResult(
                name: auckland.name,
                latitude: auckland.latitude,
                longitude: auckland.longitude,
                timeZoneIdentifier: identifier
            )
            let resolved = LocationResolver.resolve(
                isManualLocation: true,
                manualLocation: manual,
                gpsLocation: nil,
                deviceTimeZone: deviceTimeZone
            )
            XCTAssertEqual(resolved.source, .manual)
            XCTAssertEqual(resolved.timeZone, deviceTimeZone)
        }
    }

    func testEmptyAndUnknownNamesBecomeCoordinates() {
        for name in ["", "  \n", "Unknown", " unknown  "] {
            let manual = LocationResult(
                name: name,
                latitude: auckland.latitude,
                longitude: auckland.longitude,
                timeZoneIdentifier: nil
            )
            let resolved = LocationResolver.resolve(
                isManualLocation: true,
                manualLocation: manual,
                gpsLocation: nil,
                deviceTimeZone: deviceTimeZone
            )
            XCTAssertEqual(resolved.name, "-36.8509, 174.7645")
        }
    }

    func testValidNameIsTrimmedAndCoordinatesAreFormattedDeterministically() {
        let manual = LocationResult(
            name: "  Auckland, New Zealand\n",
            latitude: -36.8509,
            longitude: 174.7645,
            timeZoneIdentifier: nil
        )
        let resolved = LocationResolver.resolve(
            isManualLocation: true,
            manualLocation: manual,
            gpsLocation: nil,
            deviceTimeZone: deviceTimeZone
        )

        XCTAssertEqual(resolved.name, "Auckland, New Zealand")
        XCTAssertEqual(
            LocationResolver.coordinateName(for: CLLocationCoordinate2D(latitude: 0, longitude: -0.00001)),
            "0.0000, -0.0000"
        )
    }

    func testEqualityIgnoresResultIDButComparesAllMeaningfulFields() {
        let first = LocationResolver.resolve(
            isManualLocation: true,
            manualLocation: auckland,
            gpsLocation: nil,
            deviceTimeZone: deviceTimeZone
        )
        let samePlaceWithNewID = LocationResult(
            id: UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!,
            name: auckland.name,
            latitude: auckland.latitude,
            longitude: auckland.longitude,
            timeZoneIdentifier: auckland.timeZoneIdentifier
        )
        let second = LocationResolver.resolve(
            isManualLocation: true,
            manualLocation: samePlaceWithNewID,
            gpsLocation: nil,
            deviceTimeZone: deviceTimeZone
        )

        XCTAssertNotEqual(first.result.id, second.result.id)
        XCTAssertEqual(first, second)
        XCTAssertNotEqual(first, LocationResolver.fallback)
        XCTAssertNotEqual(
            first,
            ResolvedLocation(result: second.result, source: .gps, timeZone: second.timeZone)
        )
        XCTAssertNotEqual(
            first,
            ResolvedLocation(result: second.result, source: second.source, timeZone: deviceTimeZone)
        )
    }
}
