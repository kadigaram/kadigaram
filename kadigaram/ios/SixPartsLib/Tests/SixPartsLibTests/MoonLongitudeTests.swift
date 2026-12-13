import XCTest
import CoreLocation
@testable import SixPartsLib

/// Checks the Moon's longitude, which decides tithi and nakshatra.
final class MoonLongitudeTests: XCTestCase {

    private let calculator = AstronomicalCalculator()
    private let anywhere = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)

    /// Meeus, Astronomical Algorithms (2nd ed.), Example 47.a: 1992 April 12, 0h TD (JDE 2448724.5),
    /// geocentric longitude 133.162655 degrees before nutation.
    func testMeeusExample47a() {
        XCTAssertEqual(calculator.moonLongitude(julianEphemerisDay: 2448724.5), 133.162655, accuracy: 0.000001)
    }

    /// Reference longitudes (tropical, mean equinox of date, no nutation) from the Swiss Ephemeris 2.10
    /// (Moshier mode, with its own Delta T), at the given UTC times. Several of the times are sunrises
    /// in the panchangam reference tests where tithi or nakshatra changes within minutes.
    /// The old six-term formula missed these by 0.03 to 0.34 degrees.
    func testMatchesSwissEphemeris() {
        let cases: [(utc: String, longitude: Double)] = [
            ("2024-03-25T07:00:00Z", 185.1192),
            ("2025-01-29T12:36:00Z", 309.8564),
            ("2025-09-07T18:00:00Z", 345.2865),
            ("2026-04-08T00:31:00Z", 264.2815),
            ("2026-07-14T09:49:00Z", 112.0402),
            ("2026-11-26T12:26:00Z", 90.9902),
            ("2027-06-01T03:15:00Z", 21.9615),
            ("2030-12-31T23:00:00Z", 14.8618),
        ]
        let formatter = ISO8601DateFormatter()
        for c in cases {
            let date = formatter.date(from: c.utc)!
            let longitude = calculator.moonLongitude(date: date, location: anywhere)
            var difference = longitude - c.longitude
            if difference > 180 { difference -= 360 }
            if difference < -180 { difference += 360 }
            // 0.01 degree is about 70 seconds of the Moon's motion.
            XCTAssertLessThan(abs(difference), 0.01, "\(c.utc): Moon longitude \(longitude), reference \(c.longitude)")
        }
    }

    func testLongitudeIsNormalized() {
        let start = Date(timeIntervalSince1970: 1_767_225_600)  // 2026-01-01 00:00 UTC
        for hour in stride(from: 0, to: 24 * 60, by: 5) {
            let longitude = calculator.moonLongitude(date: start.addingTimeInterval(Double(hour) * 3600), location: anywhere)
            XCTAssertGreaterThanOrEqual(longitude, 0)
            XCTAssertLessThan(longitude, 360)
        }
    }
}
