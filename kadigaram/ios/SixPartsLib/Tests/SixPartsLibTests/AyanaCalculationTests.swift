import XCTest
import CoreLocation
@testable import SixPartsLib

/// Ayana follows the Sun's real north-south movement:
/// Uttarayanam from the December solstice (Sun at 270° tropical) and
/// Dakshinayanam from the June solstice (Sun at 90° tropical).
final class AyanaCalculationTests: XCTestCase {

    var calculator: AstronomicalCalculator!

    override func setUp() {
        super.setUp()
        calculator = AstronomicalCalculator()
    }

    override func tearDown() {
        calculator = nil
        super.tearDown()
    }

    // MARK: - Helper

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// A moment in UTC. Defaults to noon, away from midnight edge cases.
    private func date(year: Int, month: Int, day: Int, hour: Int = 12) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour)
        return utcCalendar.date(from: components)!
    }

    private let origin = CLLocationCoordinate2D(latitude: 0, longitude: 0)

    // MARK: - Uttarayanam (December solstice to June solstice)

    func testUttarayanamAfterDecemberSolstice() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 12, day: 22)), .uttarayanam, "Dec 22 2026 should be Uttarayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2027, month: 1, day: 13)), .uttarayanam, "Jan 13 2027, before Thai 1, should already be Uttarayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2027, month: 1, day: 15)), .uttarayanam, "Jan 15 2027 should be Uttarayanam")
    }

    func testUttarayanamMidPeriod() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 3, day: 20)), .uttarayanam, "Mar 20 should be Uttarayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 6, day: 20)), .uttarayanam, "Jun 20 should still be Uttarayanam")
    }

    // MARK: - Dakshinayanam (June solstice to December solstice)

    func testDakshinayanamAfterJuneSolstice() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 6, day: 22)), .dakshinayanam, "Jun 22 2026 should be Dakshinayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 7, day: 15)), .dakshinayanam, "Jul 15 2026, before Aadi 1, should already be Dakshinayanam")
    }

    func testDakshinayanamMidPeriod() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 8, day: 31)), .dakshinayanam, "Aug 31 should be Dakshinayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 9, day: 22)), .dakshinayanam, "Sep 22 should be Dakshinayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 12, day: 20)), .dakshinayanam, "Dec 20 should still be Dakshinayanam")
    }

    // MARK: - Switch at the solstice moment

    func testSwitchesAtDecemberSolstice2026() {
        // The December 2026 solstice is on Dec 21 at 20:50 UTC (3:50 PM EST).
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 12, day: 21, hour: 18)), .dakshinayanam, "Dec 21 2026 18:00 UTC, before the solstice")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 12, day: 21, hour: 23)), .uttarayanam, "Dec 21 2026 23:00 UTC, after the solstice")
    }

    func testSwitchesAtJuneSolstice2027() {
        // The June 2027 solstice is on Jun 21 at 14:10 UTC (10:10 AM EDT).
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2027, month: 6, day: 21, hour: 12)), .uttarayanam, "Jun 21 2027 12:00 UTC, before the solstice")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2027, month: 6, day: 21, hour: 16)), .dakshinayanam, "Jun 21 2027 16:00 UTC, after the solstice")
    }

    func testAyanaMatchesTropicalSunLongitude() {
        for (year, month, day) in [(2026, 3, 20), (2026, 6, 21), (2026, 9, 23), (2026, 12, 21)] {
            for hour in stride(from: 0, to: 24, by: 3) {
                let moment = date(year: year, month: month, day: day, hour: hour)
                let longitude = calculator.sunLongitude(date: moment, location: origin)
                let expected: Ayana = (longitude >= 90 && longitude < 270) ? .dakshinayanam : .uttarayanam
                XCTAssertEqual(calculator.calculateAyana(for: moment), expected, "Sun at \(longitude)° on \(moment)")
            }
        }
    }

    // MARK: - Whole years

    func testSwitchesTwiceAYearAtTheSolstices() {
        for year in 2024...2030 {
            var switches: [(month: Int, day: Int, to: Ayana)] = []
            var previous = calculator.calculateAyana(for: date(year: year, month: 1, day: 1))
            var day = date(year: year, month: 1, day: 2)
            let end = date(year: year + 1, month: 1, day: 1)
            while day < end {
                let current = calculator.calculateAyana(for: day)
                if current != previous {
                    let parts = utcCalendar.dateComponents([.month, .day], from: day)
                    switches.append((parts.month!, parts.day!, current))
                }
                previous = current
                day = utcCalendar.date(byAdding: .day, value: 1, to: day)!
            }

            XCTAssertEqual(switches.count, 2, "\(year) should switch Ayana exactly twice, got \(switches)")
            guard switches.count == 2 else { continue }

            XCTAssertEqual(switches[0].to, .dakshinayanam, "\(year): first switch should be to Dakshinayanam")
            XCTAssertEqual(switches[0].month, 6, "\(year): Dakshinayanam should start in June")
            XCTAssertTrue((20...22).contains(switches[0].day), "\(year): Dakshinayanam should start around Jun 21, got Jun \(switches[0].day)")

            XCTAssertEqual(switches[1].to, .uttarayanam, "\(year): second switch should be to Uttarayanam")
            XCTAssertEqual(switches[1].month, 12, "\(year): Uttarayanam should start in December")
            XCTAssertTrue((21...23).contains(switches[1].day), "\(year): Uttarayanam should start around Dec 21, got Dec \(switches[1].day)")
        }
    }

    // MARK: - Performance Test

    func testAyanaCalculationPerformance() {
        let testDate = Date()

        measure {
            for _ in 0..<1000 {
                _ = calculator.calculateAyana(for: testDate)
            }
        }
    }
}
