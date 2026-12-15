import XCTest
import CoreLocation
@testable import KadigaramCore
import SixPartsLib

/// The lunar (amanta) month and the year name the app shows through 2027, checked against a published panchangam.
///
/// References, read on 15 December 2026:
/// - Amavasya (new moon) days for 2027 in New Delhi, drikpanchang.com/calendars/hindu/amavasya-calendar.html?year=2027:
///   7 Jan, 5/6 Feb, 7/8 Mar, 6 Apr, 5/6 May, 4 Jun, 3 Jul, 1/2 Aug, 31 Aug, 29 Sep, 28/29 Oct, 27 Nov, 27 Dec
///   (no adhika month in 2027). An amanta month runs from one new moon to the next and is named for the
///   rasi the Sun enters during it, so the month that starts on 7 April 2027 is Chaitra.
/// - The Tamil year: Parabhava runs from 14 April 2026 to 13 April 2027 and Plavanga starts on 14 April 2027
///   (ishvaram.com Tamil calendar for January, April and December 2027).
///
/// Known mismatches run with a strict `XCTExpectFailure`, so CI stays green while the app is wrong and turns
/// red once it is fixed and the case is still listed; then take the case out of `knownMismatches`.
final class LunarMonthAndYear2027Tests: XCTestCase {

    private let chennai = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)
    private let ist = TimeZone(identifier: "Asia/Kolkata")!
    private var originalTimeZone: TimeZone!

    /// Noon on a day well inside each 2027 lunar month, then days just before or after a new moon.
    static let lunarMonths: [(date: String, maasa: String)] = [
        ("2027-01-20", "month_pausha"),
        ("2027-02-20", "month_magha"),
        ("2027-03-20", "month_phalguna"),
        ("2027-04-20", "month_chaitra"),
        ("2027-05-20", "month_vaishakha"),
        ("2027-06-18", "month_jyeshtha"),
        ("2027-07-18", "month_ashadha"),
        ("2027-08-15", "month_shravana"),
        ("2027-09-15", "month_bhadrapada"),
        ("2027-10-15", "month_ashvina"),
        ("2027-11-15", "month_kartika"),
        ("2027-12-15", "month_margashirsha"),
        // Margashirsha runs until the new moon of 7 January.
        ("2027-01-03", "month_margashirsha"),
        // Phalguna runs until the new moon of 6 April.
        ("2027-04-03", "month_phalguna"),
        // Pausha starts after the new moon of 27 December.
        ("2027-12-30", "month_pausha"),
    ]

    static let yearNames: [(date: String, samvatsara: String)] = [
        ("2026-12-15", "year_parabhava"),
        ("2027-01-20", "year_parabhava"),
        ("2027-04-13", "year_parabhava"),
        ("2027-04-15", "year_plavanga"),
        ("2027-12-15", "year_plavanga"),
    ]

    /// The app takes the lunar month from the Gregorian month and the year name from the Gregorian year,
    /// so these are wrong today.
    static let knownMismatches: Set<String> = [
        "lunar 2027-01-03", "lunar 2027-04-03", "lunar 2027-12-30",
        "year 2026-12-15", "year 2027-04-15", "year 2027-12-15",
    ]

    override func setUp() {
        super.setUp()
        originalTimeZone = NSTimeZone.default
        NSTimeZone.default = ist
    }

    override func tearDown() {
        NSTimeZone.default = originalTimeZone
        super.tearDown()
    }

    func testLunarMonthsIn2027() async {
        for (date, expected) in Self.lunarMonths {
            let vedic = await VedicEngine().calculateVedicDate(date: noon(date), location: chennai, calendarSystem: .lunar)
            print("LUNAR2027 \(date): app \(vedic.maasa), panchangam \(expected)")
            check("lunar \(date)", vedic.maasa == expected, "Lunar month on \(date): app shows \(vedic.maasa), panchangam has \(expected)")
        }
    }

    func testYearNameIn2026And2027() async {
        for mode in CalendarSystem.allCases {
            for (date, expected) in Self.yearNames {
                let vedic = await VedicEngine().calculateVedicDate(date: noon(date), location: chennai, calendarSystem: mode)
                print("YEAR \(date) \(mode.rawValue): app \(vedic.samvatsara), panchangam \(expected)")
                check("year \(date)", vedic.samvatsara == expected,
                      "Year name on \(date) (\(mode.rawValue) mode): app shows \(vedic.samvatsara), panchangam has \(expected)")
            }
        }
    }

    func testKnownMismatchesNameRealCases() {
        let cases = Set(Self.lunarMonths.map { "lunar \($0.date)" } + Self.yearNames.map { "year \($0.date)" })
        XCTAssertTrue(Self.knownMismatches.isSubset(of: cases), "Unknown cases: \(Self.knownMismatches.subtracting(cases))")
    }

    private func check(_ key: String, _ ok: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        if Self.knownMismatches.contains(key) {
            let options = XCTExpectedFailure.Options()
            options.isStrict = true
            XCTExpectFailure("Known mismatch: \(key). If this now passes, remove it from knownMismatches.", options: options) {
                XCTAssertTrue(ok, "[\(key)] \(message)", file: file, line: line)
            }
        } else {
            XCTAssertTrue(ok, "[\(key)] \(message)", file: file, line: line)
        }
    }

    private func noon(_ date: String) -> Date {
        let d = date.split(separator: "-").map { Int($0)! }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = ist
        return calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: 12))!
    }
}
