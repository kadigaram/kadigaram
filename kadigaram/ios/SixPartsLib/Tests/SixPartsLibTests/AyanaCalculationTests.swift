import XCTest
@testable import SixPartsLib

/// Ayana follows the Tamil solar calendar:
/// Uttarayanam from Makara Sankranti (Thai 1, Sun at 270° sidereal) and
/// Dakshinayanam from Karka Sankranti (Aadi 1, Sun at 90° sidereal).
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

    // MARK: - Uttarayanam (Thai 1 to the end of Aani)

    func testUttarayanamAfterMakaraSankranti() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 1, day: 15)), .uttarayanam, "Jan 15 2026 (Thai 1) should be Uttarayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2027, month: 1, day: 15)), .uttarayanam, "Jan 15 2027 should be Uttarayanam")
    }

    func testUttarayanamMidPeriod() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 3, day: 20)), .uttarayanam, "Mar 20 should be Uttarayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 6, day: 21)), .uttarayanam, "Jun 21 should still be Uttarayanam")
    }

    func testUttarayanamLastDayOfAani() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 7, day: 15)), .uttarayanam, "Jul 15 2026 (end of Aani) should be Uttarayanam")
    }

    // MARK: - Dakshinayanam (Aadi 1 to the end of Margazhi)

    func testDakshinayanamAfterKarkaSankranti() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 7, day: 18)), .dakshinayanam, "Jul 18 2026 (Aadi) should be Dakshinayanam")
    }

    func testDakshinayanamMidPeriod() {
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 8, day: 31)), .dakshinayanam, "Aug 31 should be Dakshinayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 9, day: 22)), .dakshinayanam, "Sep 22 should be Dakshinayanam")
    }

    func testDakshinayanamThroughMargazhi() {
        // The old fixed-date rule switched to Uttarayanam on Dec 22. In the Tamil
        // calendar Margazhi is still Dakshinayanam until Thai 1.
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 12, day: 21)), .dakshinayanam, "Dec 21 should be Dakshinayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 12, day: 22)), .dakshinayanam, "Dec 22 (Margazhi) should be Dakshinayanam")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2027, month: 1, day: 13)), .dakshinayanam, "Jan 13 2027 (end of Margazhi) should be Dakshinayanam")
    }

    // MARK: - Switch at the Sankranti moment

    func testSwitchesAtMakaraSankranti2026() {
        // Makara Sankranti 2026 is on Jan 14, mid-morning UTC (afternoon in India).
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 1, day: 14, hour: 5)), .dakshinayanam, "Early Jan 14 2026 UTC, before Sankranti")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 1, day: 14, hour: 14)), .uttarayanam, "Later Jan 14 2026 UTC, after Sankranti")
    }

    func testSwitchesAtKarkaSankranti2026() {
        // Karka Sankranti 2026 is on Jul 16, evening UTC.
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 7, day: 16, hour: 12)), .uttarayanam, "Midday Jul 16 2026 UTC, before Sankranti")
        XCTAssertEqual(calculator.calculateAyana(for: date(year: 2026, month: 7, day: 17, hour: 0)), .dakshinayanam, "Jul 17 2026 00:00 UTC, after Sankranti")
    }

    func testAyanaMatchesSiderealSunLongitude() {
        for (year, month, day) in [(2026, 1, 14), (2026, 4, 14), (2026, 7, 16), (2026, 10, 17)] {
            for hour in stride(from: 0, to: 24, by: 3) {
                let moment = date(year: year, month: month, day: day, hour: hour)
                let longitude = calculator.siderealSunLongitude(date: moment)
                let expected: Ayana = (longitude >= 90 && longitude < 270) ? .dakshinayanam : .uttarayanam
                XCTAssertEqual(calculator.calculateAyana(for: moment), expected, "Sun at \(longitude)° on \(moment)")
            }
        }
    }

    // MARK: - Whole years

    func testSwitchesTwiceAYearAroundThaiAndAadi1() {
        for year in 2024...2030 {
            var switches: [(month: Int, day: Int, to: Ayana)] = []
            var previous = calculator.calculateAyana(for: date(year: year - 1, month: 12, day: 31))
            var day = date(year: year, month: 1, day: 1)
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

            XCTAssertEqual(switches[0].to, .uttarayanam, "\(year): first switch should be to Uttarayanam")
            XCTAssertEqual(switches[0].month, 1, "\(year): Uttarayanam should start in January")
            XCTAssertTrue((13...15).contains(switches[0].day), "\(year): Uttarayanam should start around Jan 14, got Jan \(switches[0].day)")

            XCTAssertEqual(switches[1].to, .dakshinayanam, "\(year): second switch should be to Dakshinayanam")
            XCTAssertEqual(switches[1].month, 7, "\(year): Dakshinayanam should start in July")
            XCTAssertTrue((15...18).contains(switches[1].day), "\(year): Dakshinayanam should start around Jul 16, got Jul \(switches[1].day)")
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
