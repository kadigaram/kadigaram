import XCTest
import CoreLocation
@testable import SixPartsLib

/// Checks the first day of all twelve Tamil months of 2027 in Chennai against a published Tamil calendar.
///
/// Sources (read on 2026-12-15):
/// - Sankranti moments: Drik Panchang's 2027 Sankranti list, https://www.drikpanchang.com/sankranti/sankranti.html?year=2027
///   (times in IST, which is the same instant everywhere in India).
/// - Tamil dates: ishvaram.com's Tamil calendar for Chennai, for example https://ishvaram.com/tamil-calendar/?month=2027-06 .
///   Its month pages give Thai 1 on 15 Jan, Chithirai 1 on 14 Apr, Aani 1 on 16 Jun, Aadi 1 on 17 Jul, Aavani 1 on 17 Aug and
///   Margazhi 1 on 16 Dec, and the last days Margazhi 30, Panguni 30, Vaikasi 32, Aani 31, Aadi 31 and Karthigai 29.
///   The other months follow from Drik's Sankranti times and the sunset rule, which those pages state: a Sankranti before
///   Chennai's sunset makes that day day 1, after sunset the next day.
///
/// The closest case to the sunset rule is Aani: Mithuna Sankranti is at 19:00 IST on 15 June, about 25 minutes after
/// Chennai's sunset, so Aani 1 is 16 June.
///
/// Each month start is checked at 07:00 and 21:00 on day 1, and the day before is checked to be the last day of the
/// previous month, with the device time zone set to India.
final class TamilMonthStarts2027Tests: XCTestCase {

    static let chennai = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)
    static let ist = TimeZone(identifier: "Asia/Kolkata")!

    struct MonthStart {
        /// Gregorian date of day 1, "yyyy-MM-dd".
        let dayOne: String
        let month: String
        /// The month that ends the day before, and its last day.
        let previousMonth: String
        let previousLastDay: Int
        let note: String
    }

    static let starts: [MonthStart] = [
        MonthStart(dayOne: "2027-01-15", month: "month_thai", previousMonth: "month_margazhi", previousLastDay: 30,
                   note: "Makara Sankranti 14 Jan 21:14, after sunset"),
        MonthStart(dayOne: "2027-02-13", month: "month_masi", previousMonth: "month_thai", previousLastDay: 29,
                   note: "Kumbha Sankranti 13 Feb 10:13"),
        MonthStart(dayOne: "2027-03-15", month: "month_panguni", previousMonth: "month_masi", previousLastDay: 30,
                   note: "Meena Sankranti 15 Mar 07:04"),
        MonthStart(dayOne: "2027-04-14", month: "month_chithirai", previousMonth: "month_panguni", previousLastDay: 30,
                   note: "Mesha Sankranti 14 Apr 15:33, Tamil New Year"),
        MonthStart(dayOne: "2027-05-15", month: "month_vaigasi", previousMonth: "month_chithirai", previousLastDay: 31,
                   note: "Vrishabha Sankranti 15 May 12:24"),
        MonthStart(dayOne: "2027-06-16", month: "month_aani", previousMonth: "month_vaigasi", previousLastDay: 32,
                   note: "Mithuna Sankranti 15 Jun 19:00, after sunset"),
        MonthStart(dayOne: "2027-07-17", month: "month_aadi", previousMonth: "month_aani", previousLastDay: 31,
                   note: "Karka Sankranti 17 Jul 05:52"),
        MonthStart(dayOne: "2027-08-17", month: "month_aavani", previousMonth: "month_aadi", previousLastDay: 31,
                   note: "Simha Sankranti 17 Aug 14:16"),
        MonthStart(dayOne: "2027-09-17", month: "month_purattasi", previousMonth: "month_aavani", previousLastDay: 31,
                   note: "Kanya Sankranti 17 Sep 14:14"),
        MonthStart(dayOne: "2027-10-18", month: "month_aippasi", previousMonth: "month_purattasi", previousLastDay: 31,
                   note: "Tula Sankranti 18 Oct 02:12"),
        MonthStart(dayOne: "2027-11-17", month: "month_karthigai", previousMonth: "month_aippasi", previousLastDay: 30,
                   note: "Vrishchika Sankranti 17 Nov 02:02"),
        MonthStart(dayOne: "2027-12-16", month: "month_margazhi", previousMonth: "month_karthigai", previousLastDay: 29,
                   note: "Dhanu Sankranti 16 Dec 16:42"),
    ]

    /// Cases that don't match the reference today, as "<date> <time>". Remove one once a fix makes it match.
    static let knownMismatches: Set<String> = []

    private var originalTimeZone: TimeZone!

    override func setUp() {
        super.setUp()
        originalTimeZone = NSTimeZone.default
        // The Tamil calculator counts days with the device calendar, so act as a device in India.
        NSTimeZone.default = Self.ist
    }

    override func tearDown() {
        NSTimeZone.default = originalTimeZone
        super.tearDown()
    }

    func testAllTwelveMonthStartsIn2027() {
        XCTAssertEqual(Set(Self.starts.map(\.month)).count, 12, "Every Tamil month should be listed once")
        for start in Self.starts {
            for time in ["07:00", "21:00"] {
                let tamil = tamilDate(start.dayOne, time)
                let key = "\(start.dayOne) \(time)"
                print("TAMIL2027 \(key): reference \(start.month) 1, app \(tamil.monthName) \(tamil.dayNumber)")
                check(key, tamil.monthName == start.month && tamil.dayNumber == 1,
                      "\(start.dayOne) \(time): app says \(tamil.monthName) \(tamil.dayNumber), calendar says \(start.month) 1 (\(start.note))")
            }
        }
    }

    func testDayBeforeEachMonthStartIsLastDayOfPreviousMonth() {
        for start in Self.starts {
            let dayBefore = shift(start.dayOne, days: -1)
            let tamil = tamilDate(dayBefore, "12:00")
            let key = "\(dayBefore) 12:00"
            print("TAMIL2027 \(key): reference \(start.previousMonth) \(start.previousLastDay), app \(tamil.monthName) \(tamil.dayNumber)")
            check(key, tamil.monthName == start.previousMonth && tamil.dayNumber == start.previousLastDay,
                  "\(dayBefore): app says \(tamil.monthName) \(tamil.dayNumber), calendar says \(start.previousMonth) \(start.previousLastDay)")
        }
    }

    func testKnownMismatchesNameRealCases() {
        var keys = Set<String>()
        for start in Self.starts {
            keys.insert("\(start.dayOne) 07:00")
            keys.insert("\(start.dayOne) 21:00")
            keys.insert("\(shift(start.dayOne, days: -1)) 12:00")
        }
        XCTAssertEqual(Self.knownMismatches.subtracting(keys), [], "knownMismatches names cases that don't exist")
    }

    // MARK: - Helpers

    private func tamilDate(_ date: String, _ time: String) -> TamilDate {
        SixPartsLib.calculateTamilDate(for: localDate(date, time), location: Self.chennai, timeZone: Self.ist)
    }

    private func check(_ key: String, _ matches: Bool, _ message: String,
                       file: StaticString = #filePath, line: UInt = #line) {
        if Self.knownMismatches.contains(key) {
            let options = XCTExpectedFailure.Options()
            options.isStrict = true
            XCTExpectFailure("Known mismatch: \(key). If this now matches, remove it from knownMismatches.", options: options) {
                XCTAssertTrue(matches, message, file: file, line: line)
            }
        } else {
            XCTAssertTrue(matches, message, file: file, line: line)
        }
    }

    private func localDate(_ date: String, _ time: String) -> Date {
        let d = date.split(separator: "-").map { Int($0)! }
        let t = time.split(separator: ":").map { Int($0)! }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.ist
        return calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: t[0], minute: t[1]))!
    }

    private func shift(_ date: String, days: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.ist
        let shifted = calendar.date(byAdding: .day, value: days, to: localDate(date, "12:00"))!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = Self.ist
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: shifted)
    }
}
