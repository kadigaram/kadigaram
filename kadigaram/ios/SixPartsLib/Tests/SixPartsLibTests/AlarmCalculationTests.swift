import XCTest
import CoreLocation
import Solar
@testable import SixPartsLib

/// Tests for `SixPartsLib.calculateNextOccurrence`, built on each day's real sunrise.
///
/// Rather than hard-coding clock times like "18:35", every scenario is placed
/// relative to the sunrise that the Solar package computes for that place and
/// day, and the expected alarm is that cycle's sunrise plus the Nazhigai offset.
/// Each place carries its own time zone, so the results don't depend on the
/// time zone of the machine running the tests.
final class AlarmCalculationTests: XCTestCase {

    // MARK: - Places and days

    struct Place {
        let name: String
        let coordinate: CLLocationCoordinate2D
        let timeZone: TimeZone
    }

    static let places: [Place] = [
        Place(name: "Chennai",
              coordinate: CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707),
              timeZone: TimeZone(identifier: "Asia/Kolkata")!),
        Place(name: "Cambridge, ON",
              coordinate: CLLocationCoordinate2D(latitude: 43.3616, longitude: -80.3144),
              timeZone: TimeZone(identifier: "America/Toronto")!),
        Place(name: "London",
              coordinate: CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278),
              timeZone: TimeZone(identifier: "Europe/London")!),
    ]

    /// (month, day) in 2026: the original Feb 1 case, both solstices, an equinox,
    /// and the days clocks change in North America (Mar 8, Nov 1) and the UK (Mar 29, Oct 25).
    static let days: [(month: Int, day: Int)] = [
        (2, 1), (3, 8), (3, 20), (3, 29), (6, 21), (10, 25), (11, 1), (12, 21),
    ]

    static let nazhigais = [15, 30, 45, 59]

    // MARK: - Scenarios

    /// Which Vedic day an alarm should land in, counted from the sunrise that
    /// starts the scenario's day.
    enum Cycle {
        case current   // the cycle that began at this day's sunrise
        case next      // the cycle that begins at the next sunrise
    }

    struct Scenario {
        let name: String
        /// Time after this day's sunrise.
        let afterSunrise: TimeInterval
        let expectations: [Int: Cycle]
    }

    static let minute: TimeInterval = 60
    static let hour: TimeInterval = 3600
    static let nazhigai: TimeInterval = 24 * 60

    /// Each "now" sits at least 5 minutes away from every Nazhigai boundary it tests,
    /// so the expectations hold wherever and whenever the sunrise falls.
    static let scenarios: [Scenario] = [
        Scenario(name: "5 minutes after sunrise",
                 afterSunrise: 5 * minute,
                 expectations: [15: .current, 30: .current, 45: .current, 59: .current]),
        Scenario(name: "Late morning, before the 15th Nazhigai",
                 afterSunrise: 15 * nazhigai - 30 * minute,
                 expectations: [15: .current, 30: .current, 45: .current, 59: .current]),
        Scenario(name: "Afternoon, after the 15th Nazhigai",
                 afterSunrise: 15 * nazhigai + 2 * hour,
                 expectations: [15: .next, 30: .current, 45: .current, 59: .current]),
        Scenario(name: "10 minutes after the 30th Nazhigai",
                 afterSunrise: 30 * nazhigai + 10 * minute,
                 expectations: [15: .next, 30: .next, 45: .current, 59: .current]),
        Scenario(name: "30 minutes before the 45th Nazhigai",
                 afterSunrise: 45 * nazhigai - 30 * minute,
                 expectations: [15: .next, 30: .next, 45: .current, 59: .current]),
        Scenario(name: "1 hour after the 45th Nazhigai",
                 afterSunrise: 45 * nazhigai + hour,
                 expectations: [15: .next, 30: .next, 45: .next, 59: .current]),
        Scenario(name: "5 minutes after the 59th Nazhigai, before the next sunrise",
                 afterSunrise: 59 * nazhigai + 5 * minute,
                 expectations: [15: .next, 30: .next, 45: .next, 59: .next]),
    ]

    // MARK: - Tests

    func testNextOccurrenceFollowsRealSunrise() throws {
        var checked = 0
        for place in Self.places {
            for (month, day) in Self.days {
                let thisSunrise = try sunrise(year: 2026, month: month, day: day, at: place)
                let nextSunrise = try sunrise(year: 2026, month: month, day: day + 1, at: place)

                // Sanity check: a Vedic day is close to 24 hours long.
                XCTAssertEqual(nextSunrise.timeIntervalSince(thisSunrise), 24 * Self.hour,
                               accuracy: 10 * Self.minute,
                               "\(place.name) \(month)/\(day): sunrises should be about a day apart")

                for scenario in Self.scenarios {
                    let now = thisSunrise.addingTimeInterval(scenario.afterSunrise)
                    XCTAssertLessThan(now, nextSunrise,
                                      "\(place.name) \(month)/\(day) \(scenario.name): scenario should fall before the next sunrise")

                    for n in Self.nazhigais {
                        guard let cycle = scenario.expectations[n] else { continue }
                        let cycleStart = (cycle == .current) ? thisSunrise : nextSunrise
                        let expected = cycleStart.addingTimeInterval(Double(n) * Self.nazhigai)

                        let result = SixPartsLib.calculateNextOccurrence(
                            nazhigai: n,
                            vinazhigai: 0,
                            from: now,
                            location: place.coordinate,
                            timeZone: place.timeZone
                        )

                        let label = "\(place.name) \(month)/\(day) \(scenario.name) [now \(local(now, place))]: Nazhigai \(n)"
                        guard let result else {
                            XCTFail("\(label): no result")
                            continue
                        }
                        XCTAssertGreaterThan(result, now, "\(label): alarm should be in the future")
                        XCTAssertEqual(result.timeIntervalSince(expected), 0, accuracy: 2,
                                       "\(label): expected \(local(expected, place)) (\(cycle) cycle), got \(local(result, place))")
                        checked += 1
                    }
                }
            }
        }
        XCTAssertEqual(checked, Self.places.count * Self.days.count * Self.scenarios.count * Self.nazhigais.count)
    }

    // MARK: - Helpers

    /// Sunrise on a calendar day at a place, from the Solar package.
    /// Uses local noon as the reference, the same way the library does.
    private func sunrise(year: Int, month: Int, day: Int, at place: Place) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = place.timeZone
        let noon = try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
        let solar = try XCTUnwrap(Solar(for: noon, coordinate: place.coordinate),
                                  "Solar couldn't run for \(place.name) on \(month)/\(day)")
        return try XCTUnwrap(solar.sunrise, "No sunrise for \(place.name) on \(month)/\(day)")
    }

    private func local(_ date: Date, _ place: Place) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = place.timeZone
        formatter.dateFormat = "MMM d HH:mm:ss zzz"
        return formatter.string(from: date)
    }
}
