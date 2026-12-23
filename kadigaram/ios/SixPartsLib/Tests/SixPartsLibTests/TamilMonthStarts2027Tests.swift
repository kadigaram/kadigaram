import XCTest
import CoreLocation
@testable import SixPartsLib

/// Checks the first day of all twelve Tamil months of 2027 in Chennai against a published Tamil calendar.
///
/// The month starts and their sources (Drik Panchang's 2027 Sankranti list and ishvaram.com's Tamil calendar for
/// Chennai) are in `fixtures/panchangam/tamil-month-starts-2027.json` at the top of the repository, which the web
/// version's tests read too. A Sankranti before Chennai's sunset makes that day day 1, after sunset the next day.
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

    /// The layout of fixtures/panchangam/tamil-month-starts-2027.json.
    private struct Fixture: Decodable {
        struct Start: Decodable {
            let dayOne: String
            let month: String
            let previousMonth: String
            let previousLastDay: Int
            let note: String
        }
        let monthStarts: [Start]
    }

    /// The shared fixture, found from this file's own path, so it works on the simulator as well as the Mac.
    static let fixtureURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // SixPartsLibTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // SixPartsLib
        .deletingLastPathComponent()  // ios
        .deletingLastPathComponent()  // kadigaram
        .deletingLastPathComponent()  // repository root
        .appendingPathComponent("fixtures/panchangam/tamil-month-starts-2027.json")

    private static let loaded: Result<[MonthStart], Error> = Result {
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: TamilMonthStarts2027Tests.fixtureURL))
        return fixture.monthStarts.map {
            MonthStart(dayOne: $0.dayOne, month: $0.month, previousMonth: $0.previousMonth,
                       previousLastDay: $0.previousLastDay, note: $0.note)
        }
    }

    /// Every month start. Throws (failing the test) when the fixture can't be read.
    static func starts() throws -> [MonthStart] {
        try loaded.get()
    }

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

    func testAllTwelveMonthStartsIn2027() throws {
        let starts = try Self.starts()
        XCTAssertEqual(starts.count, 12, "Every Tamil month should be listed once")
        XCTAssertEqual(Set(starts.map(\.month)).count, 12, "Every Tamil month should be listed once")
        for start in starts {
            for time in ["07:00", "21:00"] {
                let tamil = tamilDate(start.dayOne, time)
                let key = "\(start.dayOne) \(time)"
                print("TAMIL2027 \(key): reference \(start.month) 1, app \(tamil.monthName) \(tamil.dayNumber)")
                check(key, tamil.monthName == start.month && tamil.dayNumber == 1,
                      "\(start.dayOne) \(time): app says \(tamil.monthName) \(tamil.dayNumber), calendar says \(start.month) 1 (\(start.note))")
            }
        }
    }

    func testDayBeforeEachMonthStartIsLastDayOfPreviousMonth() throws {
        for start in try Self.starts() {
            let dayBefore = shift(start.dayOne, days: -1)
            let tamil = tamilDate(dayBefore, "12:00")
            let key = "\(dayBefore) 12:00"
            print("TAMIL2027 \(key): reference \(start.previousMonth) \(start.previousLastDay), app \(tamil.monthName) \(tamil.dayNumber)")
            check(key, tamil.monthName == start.previousMonth && tamil.dayNumber == start.previousLastDay,
                  "\(dayBefore): app says \(tamil.monthName) \(tamil.dayNumber), calendar says \(start.previousMonth) \(start.previousLastDay)")
        }
    }

    func testKnownMismatchesNameRealCases() throws {
        var keys = Set<String>()
        for start in try Self.starts() {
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
