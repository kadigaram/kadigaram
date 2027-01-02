import CoreLocation
import XCTest
@testable import KadigaramCore

@MainActor
final class LocationManagerTests: XCTestCase {
    private let firstCoordinate = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)

    func testSuccessfulReverseGeocodingNamesGPSLocation() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("Chennai, Tamil Nadu, India"))
        let manager = LocationManager(reverseGeocoder: geocoder)

        manager.updateGPSLocation(firstCoordinate)

        await assertEventually { manager.locationName == "Chennai, Tamil Nadu, India" }
        XCTAssertEqual(manager.location?.latitude, firstCoordinate.latitude)
        XCTAssertEqual(manager.location?.longitude, firstCoordinate.longitude)
        XCTAssertEqual(manager.gpsLocation?.name, "Chennai, Tamil Nadu, India")
        await assertRequestCount(geocoder, equals: 1)
    }

    func testGeocodingFailureRetainsUsableCoordinates() async {
        let geocoder = ReverseGeocoderStub(behavior: .failure)
        let manager = LocationManager(reverseGeocoder: geocoder)

        manager.updateGPSLocation(firstCoordinate)

        await assertRequestCount(geocoder, expected: 1)
        XCTAssertEqual(manager.locationName, "13.0827, 80.2707")
        XCTAssertEqual(manager.location?.latitude, firstCoordinate.latitude)
        XCTAssertEqual(manager.location?.longitude, firstCoordinate.longitude)
        XCTAssertEqual(manager.gpsLocation?.latitude, firstCoordinate.latitude)
    }

    func testBlankGeocodingResultRetainsCoordinates() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("  \n"))
        let manager = LocationManager(reverseGeocoder: geocoder)

        manager.updateGPSLocation(firstCoordinate)

        await assertRequestCount(geocoder, expected: 1)
        await settleTasks()
        XCTAssertEqual(manager.locationName, "13.0827, 80.2707")
    }

    func testManualSelectionPreventsDelayedGPSResultFromOverwritingIt() async {
        let geocoder = ReverseGeocoderStub(behavior: .suspended)
        let manager = LocationManager(reverseGeocoder: geocoder)
        manager.updateGPSLocation(firstCoordinate)
        await assertRequestCount(geocoder, expected: 1)

        manager.setManualLocation(latitude: -36.8509, longitude: 174.7645, name: "Auckland")
        await geocoder.finish(with: "Stale GPS name")
        await settleTasks()

        XCTAssertTrue(manager.isManual)
        XCTAssertEqual(manager.locationName, "Auckland")
        XCTAssertEqual(manager.location?.latitude, -36.8509)
        XCTAssertEqual(manager.location?.longitude, 174.7645)
    }

    func testManualModeDoesNotGeocodeOrAcceptGPSUpdates() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("Should not be used"))
        let manager = LocationManager(reverseGeocoder: geocoder)
        manager.setManualLocation(latitude: -36.8509, longitude: 174.7645, name: "Auckland")

        manager.updateGPSLocation(firstCoordinate)
        await settleTasks()

        await assertRequestCount(geocoder, equals: 0)
        XCTAssertEqual(manager.locationName, "Auckland")
        XCTAssertEqual(manager.location?.latitude, -36.8509)
        XCTAssertEqual(manager.location?.longitude, 174.7645)
        XCTAssertNil(manager.gpsLocation)
    }

    func testNearbyReadingsCauseOnlyOneGeocodingRequest() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("Chennai"))
        let manager = LocationManager(reverseGeocoder: geocoder)
        manager.updateGPSLocation(firstCoordinate)
        await assertEventually { manager.locationName == "Chennai" }

        // About 111 metres north and 108 metres east: both are below the 1 km threshold.
        manager.updateGPSLocation(CLLocationCoordinate2D(latitude: 13.0837, longitude: 80.2717))
        manager.updateGPSLocation(CLLocationCoordinate2D(latitude: 13.0822, longitude: 80.2702))
        await settleTasks()

        await assertRequestCount(geocoder, equals: 1)
        XCTAssertEqual(manager.location?.latitude, 13.0822)
        XCTAssertEqual(manager.location?.longitude, 80.2702)
        XCTAssertEqual(manager.locationName, "Chennai")
    }

    func testMovementOfAtLeastOneKilometreGeocodesAgain() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("Chennai region"))
        let manager = LocationManager(reverseGeocoder: geocoder)
        manager.updateGPSLocation(firstCoordinate)
        await assertRequestCount(geocoder, expected: 1)

        // About 2.22 km north of the first reading.
        manager.updateGPSLocation(CLLocationCoordinate2D(latitude: 13.1027, longitude: 80.2707))

        await assertRequestCount(geocoder, expected: 2)
        XCTAssertEqual(manager.location?.latitude, 13.1027)
    }

    func testInvalidGPSCoordinatesAreIgnored() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("Should not be used"))
        let manager = LocationManager(reverseGeocoder: geocoder)
        manager.updateGPSLocation(firstCoordinate)
        await assertRequestCount(geocoder, expected: 1)

        for coordinate in [
            CLLocationCoordinate2D(latitude: .nan, longitude: 80),
            CLLocationCoordinate2D(latitude: 13, longitude: .infinity),
            CLLocationCoordinate2D(latitude: 91, longitude: 80),
            CLLocationCoordinate2D(latitude: 13, longitude: 181),
        ] {
            manager.updateGPSLocation(coordinate)
        }
        await settleTasks()

        await assertRequestCount(geocoder, equals: 1)
        XCTAssertEqual(manager.location?.latitude, firstCoordinate.latitude)
        XCTAssertEqual(manager.location?.longitude, firstCoordinate.longitude)
    }

    func testInvalidManualCoordinatesClearLocationWithoutGeocoding() async {
        let geocoder = ReverseGeocoderStub(behavior: .immediate("Should not be used"))
        let manager = LocationManager(reverseGeocoder: geocoder)

        manager.setManualLocation(latitude: 91, longitude: 80, name: "Invalid")
        await settleTasks()

        XCTAssertTrue(manager.isManual)
        XCTAssertNil(manager.location)
        XCTAssertNil(manager.gpsLocation)
        XCTAssertEqual(manager.locationName, "Unknown")
        await assertRequestCount(geocoder, equals: 0)
    }

    private func assertEventually(condition: @MainActor () -> Bool) async {
        let satisfied = await waitUntil(condition: condition)
        XCTAssertTrue(satisfied)
    }

    private func assertRequestCount(_ geocoder: ReverseGeocoderStub, expected: Int) async {
        let arrived = await waitForRequestCount(geocoder, expected: expected)
        XCTAssertTrue(arrived, "Expected \(expected) geocoding request(s)")
    }

    private func assertRequestCount(_ geocoder: ReverseGeocoderStub, equals expected: Int) async {
        let count = await geocoder.requestCount
        XCTAssertEqual(count, expected)
    }

    private func waitUntil(condition: @MainActor () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(2)
        while ContinuousClock.now < deadline {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
        return condition()
    }

    private func settleTasks() async {
        for _ in 0..<20 {
            try? await Task.sleep(nanoseconds: 1_000_000)
        }
    }
}

private func waitForRequestCount(_ geocoder: ReverseGeocoderStub, expected: Int) async -> Bool {
    let deadline = ContinuousClock.now + .seconds(2)
    while ContinuousClock.now < deadline {
        if await geocoder.requestCount >= expected { return true }
        try? await Task.sleep(nanoseconds: 1_000_000)
    }
    return await geocoder.requestCount >= expected
}

private actor ReverseGeocoderStub: ReverseGeocoding {
    enum Behavior {
        case immediate(String?)
        case failure
        case suspended
    }

    private enum StubError: Error {
        case unavailable
    }

    private let behavior: Behavior
    private var continuations: [CheckedContinuation<String?, Error>] = []
    private(set) var requestCount = 0

    init(behavior: Behavior) {
        self.behavior = behavior
    }

    func name(for coordinate: CLLocationCoordinate2D) async throws -> String? {
        requestCount += 1
        switch behavior {
        case .immediate(let name):
            return name
        case .failure:
            throw StubError.unavailable
        case .suspended:
            return try await withCheckedThrowingContinuation { continuation in
                continuations.append(continuation)
            }
        }
    }

    func finish(with name: String?) {
        let pending = continuations
        continuations.removeAll()
        for continuation in pending {
            continuation.resume(returning: name)
        }
    }
}
