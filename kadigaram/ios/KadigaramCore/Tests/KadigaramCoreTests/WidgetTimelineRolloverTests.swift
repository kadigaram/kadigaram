import XCTest
import CoreLocation
@testable import KadigaramCore
import SixPartsLib

/// The widget builds a timeline of entries 24 seconds (one vinazhigai) apart, each from VedicEngine.
/// These walk that timeline across sunrise in Chennai and check what the widget would show:
/// the count goes up by one vinazhigai per entry, starts again at 0:00 exactly once, at sunrise, and the
/// sunrise it counts from switches to the new one at that moment. A finer one-second walk over the last
/// minutes before sunrise checks that the count never shows 0 early.
///
/// The count is worked out from the previous sunrise, so on days when sunrise comes later than the day before
/// (a sunrise-to-sunrise day longer than 24 hours, such as January in Chennai) it can pass 60 Nazhigai and
/// wrap to 0 shortly before the real sunrise. Days where that happens are listed in `knownIssues` with a strict
/// `XCTExpectFailure`.
final class WidgetTimelineRolloverTests: XCTestCase {

    private let chennai = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)
    private let ist = TimeZone(identifier: "Asia/Kolkata")!
    private var originalTimeZone: TimeZone!

    /// Mid-January, when sunrise gets later each day, and mid-May, when it gets earlier.
    static let days = ["2027-01-15", "2027-05-15"]
    static let knownIssues: Set<String> = ["early wrap 2027-01-15"]

    override func setUp() {
        super.setUp()
        originalTimeZone = NSTimeZone.default
        NSTimeZone.default = ist
    }

    override func tearDown() {
        NSTimeZone.default = originalTimeZone
        super.tearDown()
    }

    func testTimelineRollsOverAtSunrise() {
        for day in Self.days {
            let sunrise = vedicTime(noon(day)).sunrise
            // 30 entries before sunrise and 30 after, offset by 7 seconds so no entry lands exactly on a boundary.
            let entries = (-30..<30).map { sunrise.addingTimeInterval(Double($0) * 24 + 7) }
            let times = entries.map(vedicTime)
            var restarts: [Date] = []
            for i in 1..<times.count {
                let before = times[i - 1], now = times[i]
                if now.sunrise != before.sunrise {
                    restarts.append(entries[i])
                    XCTAssertGreaterThanOrEqual(entries[i], sunrise, "\(day): switched sunrise before the real sunrise")
                    XCTAssertEqual(now.sunrise, sunrise, "\(day): switched to \(now.sunrise), not the day's sunrise \(sunrise)")
                    XCTAssertEqual(now.nazhigai, 0, "\(day): first entry after sunrise shows \(now.nazhigai):\(now.vinazhigai)")
                    XCTAssertEqual(now.vinazhigai, 0, "\(day): first entry after sunrise shows \(now.nazhigai):\(now.vinazhigai)")
                } else if count(now) < count(before) {
                    // Wrapped to 0 while still counting from the previous sunrise: the early wrap described above.
                    check("early wrap \(day)", false,
                          "\(day): entry at \(entries[i]), before sunrise at \(sunrise), went from \(before.nazhigai):\(before.vinazhigai) to \(now.nazhigai):\(now.vinazhigai)")
                } else {
                    XCTAssertEqual(count(now) - count(before), 1,
                                   "\(day): entry at \(entries[i]) went from \(before.nazhigai):\(before.vinazhigai) to \(now.nazhigai):\(now.vinazhigai)")
                }
            }
            XCTAssertEqual(restarts.count, 1, "\(day): the sunrise it counts from changed at \(restarts)")
        }
    }

    func testCountDoesNotWrapBeforeSunrise() {
        for day in Self.days {
            let sunrise = vedicTime(noon(day)).sunrise
            var early: [String] = []
            for second in stride(from: -180, to: 0, by: 1) {
                let time = vedicTime(sunrise.addingTimeInterval(Double(second)))
                if time.nazhigai != 59 { early.append("\(second)s: \(time.nazhigai):\(time.vinazhigai)") }
            }
            print("ROLLOVER \(day): sunrise \(sunrise), \(early.count) of the last 180 seconds don't show 59")
            check("early wrap \(day)", early.isEmpty,
                  "\(day): before sunrise at \(sunrise) the count shows " + early.prefix(5).joined(separator: ", "))
        }
    }

    private func count(_ time: VedicTime) -> Int { time.nazhigai * 60 + time.vinazhigai }

    private func vedicTime(_ date: Date) -> VedicTime {
        VedicEngine().calculateVedicTime(date: date, location: chennai, astronomicalEngine: SolarAstronomicalEngine(), timeZone: ist)
    }

    private func check(_ key: String, _ ok: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        if Self.knownIssues.contains(key) {
            let options = XCTExpectedFailure.Options()
            options.isStrict = true
            XCTExpectFailure("Known issue: \(key). If this now passes, remove it from knownIssues.", options: options) {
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
