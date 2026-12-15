import XCTest
import CoreLocation
@testable import SixPartsLib

/// Places and days where sunrise is unusual: the polar day and night of Tromsø, Auckland far east of UTC,
/// and the two clock-change days in Toronto. These check that the app keeps giving a sensible Nazhigai,
/// Tamil date and alarm time there, rather than crashing or jumping.
///
/// Reference: Auckland's sunrise on 17 January 2027 is 05:20 NZST (06:20 NZDT) in Land Information New Zealand's
/// 2026-27 sunrise and sunset almanac, https://www.linz.govt.nz/sites/default/files/2026-06/hydro_202627-almanac_sunrise-sunset-auckland-bluff-dunedin-eastcape-gisborne-lyttelton_pdf.pdf
/// The other checks need no reference: they compare the app with itself across sunrise.
///
/// Known issues: a case that doesn't behave yet can be listed in `knownIssues`, and it then runs with a strict
/// `XCTExpectFailure`, so CI stays green while it still fails and turns red once it is fixed and still listed.
final class UnusualPlacesTests: XCTestCase {

    struct Place {
        let name: String
        let coordinate: CLLocationCoordinate2D
        let timeZone: TimeZone
    }

    static let tromso = Place(name: "Tromsø", coordinate: .init(latitude: 69.6492, longitude: 18.9553),
                              timeZone: TimeZone(identifier: "Europe/Oslo")!)
    static let auckland = Place(name: "Auckland", coordinate: .init(latitude: -36.8485, longitude: 174.7633),
                                timeZone: TimeZone(identifier: "Pacific/Auckland")!)
    static let toronto = Place(name: "Toronto", coordinate: .init(latitude: 43.6532, longitude: -79.3832),
                               timeZone: TimeZone(identifier: "America/Toronto")!)
    static let india = TimeZone(identifier: "Asia/Kolkata")!

    static let tamilMonths: Set<String> = [
        "month_chithirai", "month_vaigasi", "month_aani", "month_aadi", "month_aavani", "month_purattasi",
        "month_aippasi", "month_karthigai", "month_margazhi", "month_thai", "month_masi", "month_panguni",
    ]

    /// Cases that don't behave yet. Keys are printed in each failure message.
    ///
    /// - Auckland before about 13:00 local time: Solar works out sunrise for the UTC calendar day, which there is
    ///   still the previous day, so the app counts from the previous day's sunrise (found 15 December 2026:
    ///   06:18 NZDT on the 16th instead of 06:20 on the 17th). The `% 60` on the count mostly hides this on the
    ///   dial, but the count then drifts by the daily change in sunrise (2:32 instead of 2:30 an hour after sunrise).
    /// - Toronto on 7 November 2027: the day from sunrise to sunrise is longer than 24 hours once the clocks go
    ///   back, so the count passes 60 and shows 0:0 a minute before sunrise.
    static let knownIssues: Set<String> = [
        "Auckland device in NZ morning sunrise", "Auckland device in NZ noon sunrise",
        "Auckland device in India morning sunrise", "Auckland device in India noon sunrise",
        "Auckland device in NZ one hour", "Auckland device in India one hour",
        "Toronto 2027-11-07 last minute",
    ]

    private var originalTimeZone: TimeZone!

    override func setUp() {
        super.setUp()
        originalTimeZone = NSTimeZone.default
    }

    override func tearDown() {
        NSTimeZone.default = originalTimeZone
        super.tearDown()
    }

    // MARK: - Polar day and night

    /// Midsummer (the sun never sets) and mid-December (it never rises) in Tromsø.
    static let polarDays = ["2027-06-21", "2027-12-15"]

    func testPolarDayAndNightGiveAValidNazhigai() {
        NSTimeZone.default = Self.tromso.timeZone
        for day in Self.polarDays {
            for hour in [0, 3, 6, 9, 12, 15, 18, 21, 23] {
                let moment = localDate(day, hour, 0, in: Self.tromso)
                let time = SixPartsLib.calculateVedicTime(for: moment, location: Self.tromso.coordinate, timeZone: Self.tromso.timeZone)
                let valid = (0..<60).contains(time.nazhigai) && (0..<60).contains(time.vinazhigai)
                    && time.percentElapsed >= 0 && time.percentElapsed < 1
                check("Tromsø \(day) \(hour):00 nazhigai", valid,
                      "Tromsø \(day) \(hour):00: nazhigai \(time.nazhigai), vinazhigai \(time.vinazhigai), elapsed \(time.percentElapsed)")
            }
        }
    }

    /// With no sunrise, the count should still move steadily through the day: 2.5 Nazhigai (150 Vinazhigai) an hour,
    /// starting again at most once.
    func testPolarNazhigaiMovesSteadily() {
        NSTimeZone.default = Self.tromso.timeZone
        for day in Self.polarDays {
            var counts: [Int] = []
            for hour in 0..<24 {
                let moment = localDate(day, hour, 30, in: Self.tromso)
                let time = SixPartsLib.calculateVedicTime(for: moment, location: Self.tromso.coordinate, timeZone: Self.tromso.timeZone)
                counts.append(time.nazhigai * 60 + time.vinazhigai)
            }
            let steps = zip(counts, counts.dropFirst()).map { $1 - $0 }
            let restarts = steps.filter { $0 < 0 }.count
            let uneven = steps.filter { $0 >= 0 && abs($0 - 150) > 1 }
            check("Tromsø \(day) steady", restarts <= 1 && uneven.isEmpty,
                  "Tromsø \(day): hourly counts \(counts), \(restarts) restarts, uneven steps \(uneven)")
        }
    }

    func testPolarTamilDateIsValid() {
        NSTimeZone.default = Self.tromso.timeZone
        for day in Self.polarDays {
            let tamil = SixPartsLib.calculateTamilDate(for: localDate(day, 12, 0, in: Self.tromso),
                                                       location: Self.tromso.coordinate, timeZone: Self.tromso.timeZone)
            check("Tromsø \(day) tamil", Self.tamilMonths.contains(tamil.monthName) && (1...32).contains(tamil.dayNumber),
                  "Tromsø \(day): Tamil date \(tamil.monthName) \(tamil.dayNumber)")
        }
    }

    /// An alarm set in the polar night or day must not crash, and any time it gives must be in the future.
    func testPolarAlarmTimeIsInTheFutureOrNone() {
        NSTimeZone.default = Self.tromso.timeZone
        for day in Self.polarDays {
            let now = localDate(day, 12, 0, in: Self.tromso)
            let next = SixPartsLib.calculateNextOccurrence(nazhigai: 10, vinazhigai: 0, from: now,
                                                           location: Self.tromso.coordinate, timeZone: Self.tromso.timeZone)
            print("UNUSUAL Tromsø \(day): next 10:00 alarm \(next.map { "\($0)" } ?? "none")")
            check("Tromsø \(day) alarm", next == nil || next! > now,
                  "Tromsø \(day): next alarm \(String(describing: next)) is not after \(now)")
        }
    }

    // MARK: - Auckland, far east of UTC

    /// Auckland's sunrise for a day in summer, both for a phone in New Zealand and for a phone in India
    /// that has Auckland set as its manual location.
    func testAucklandSunriseMatchesAlmanac() {
        let expected = localDate("2027-01-17", 6, 20, in: Self.auckland)
        for (deviceName, deviceZone) in [("device in NZ", Self.auckland.timeZone), ("device in India", Self.india)] {
            NSTimeZone.default = deviceZone
            for (label, hour) in [("morning", 9), ("noon", 12), ("evening", 18)] {
                let moment = localDate("2027-01-17", hour, 0, in: Self.auckland)
                let time = SixPartsLib.calculateVedicTime(for: moment, location: Self.auckland.coordinate, timeZone: Self.auckland.timeZone)
                let difference = time.sunrise.timeIntervalSince(expected)
                print("UNUSUAL Auckland 2027-01-17 \(label), \(deviceName): sunrise \(time.sunrise), off by \(Int(difference))s")
                check("Auckland \(deviceName) \(label) sunrise", abs(difference) <= 180,
                      "Auckland 17 Jan 2027 \(label), \(deviceName): sunrise \(time.sunrise), almanac 06:20 NZDT (off by \(Int(difference))s)")
            }
        }
    }

    func testAucklandNazhigaiAfterSunrise() {
        for (deviceName, deviceZone) in [("device in NZ", Self.auckland.timeZone), ("device in India", Self.india)] {
            NSTimeZone.default = deviceZone
            let sunrise = SixPartsLib.calculateVedicTime(for: localDate("2027-01-17", 12, 0, in: Self.auckland),
                                                         location: Self.auckland.coordinate, timeZone: Self.auckland.timeZone).sunrise
            let time = SixPartsLib.calculateVedicTime(for: sunrise.addingTimeInterval(3600 + 1),
                                                      location: Self.auckland.coordinate, timeZone: Self.auckland.timeZone)
            check("Auckland \(deviceName) one hour", time.nazhigai == 2 && time.vinazhigai == 30 && time.sunrise == sunrise,
                  "Auckland, \(deviceName): an hour after sunrise shows \(time.nazhigai):\(time.vinazhigai), expected 2:30")
        }
    }

    // MARK: - Clock-change days

    /// Toronto moves its clocks forward on 14 March 2027 and back on 7 November 2027, both at 02:00, before sunrise.
    static let clockChangeDays = ["2027-03-14", "2027-11-07"]

    func testClockChangeDaysCountFromSunrise() {
        NSTimeZone.default = Self.toronto.timeZone
        for day in Self.clockChangeDays {
            let sunrise = vedicTime(localDate(day, 12, 0, in: Self.toronto), Self.toronto).sunrise
            let hour = Calendar.current.component(.hour, from: sunrise)
            check("Toronto \(day) sunrise hour", (6...8).contains(hour), "Toronto \(day): sunrise \(sunrise) is at local hour \(hour)")

            let atSunrise = vedicTime(sunrise.addingTimeInterval(1), Self.toronto)
            check("Toronto \(day) at sunrise", atSunrise.nazhigai == 0 && atSunrise.vinazhigai == 0 && atSunrise.sunrise == sunrise,
                  "Toronto \(day): one second after sunrise shows \(atSunrise.nazhigai):\(atSunrise.vinazhigai)")

            let afterThreeHours = vedicTime(sunrise.addingTimeInterval(3 * 3600 + 1), Self.toronto)
            check("Toronto \(day) three hours", afterThreeHours.nazhigai == 7 && afterThreeHours.vinazhigai == 30,
                  "Toronto \(day): three hours after sunrise shows \(afterThreeHours.nazhigai):\(afterThreeHours.vinazhigai), expected 7:30")
        }
    }

    /// The night the clocks change, the count should still belong to the previous sunrise and be near its end.
    func testClockChangeNightBelongsToPreviousSunrise() {
        NSTimeZone.default = Self.toronto.timeZone
        for day in Self.clockChangeDays {
            let sunrise = vedicTime(localDate(day, 12, 0, in: Self.toronto), Self.toronto).sunrise
            let previousSunrise = vedicTime(localDate(day, 12, 0, in: Self.toronto).addingTimeInterval(-86400), Self.toronto).sunrise

            // 03:30 local: after the change on both days.
            let night = vedicTime(localDate(day, 3, 30, in: Self.toronto), Self.toronto)
            let expected = Int(localDate(day, 3, 30, in: Self.toronto).timeIntervalSince(previousSunrise) / 1440)
            check("Toronto \(day) night", night.sunrise == previousSunrise && night.nazhigai == expected,
                  "Toronto \(day) 03:30: counts from \(night.sunrise) with nazhigai \(night.nazhigai); expected \(previousSunrise) and \(expected)")

            // One minute before sunrise the day is almost over, so the count should be 59.
            let lastMinute = vedicTime(sunrise.addingTimeInterval(-60), Self.toronto)
            check("Toronto \(day) last minute", lastMinute.sunrise == previousSunrise && lastMinute.nazhigai == 59,
                  "Toronto \(day): a minute before sunrise shows \(lastMinute.nazhigai):\(lastMinute.vinazhigai) from \(lastMinute.sunrise)")
        }
    }

    func testClockChangeDaysKeepOneTamilDate() {
        NSTimeZone.default = Self.toronto.timeZone
        for day in Self.clockChangeDays {
            let morning = SixPartsLib.calculateTamilDate(for: localDate(day, 7, 0, in: Self.toronto),
                                                         location: Self.toronto.coordinate, timeZone: Self.toronto.timeZone)
            let night = SixPartsLib.calculateTamilDate(for: localDate(day, 23, 0, in: Self.toronto),
                                                       location: Self.toronto.coordinate, timeZone: Self.toronto.timeZone)
            check("Toronto \(day) tamil", morning.monthName == night.monthName && morning.dayNumber == night.dayNumber,
                  "Toronto \(day): Tamil date \(morning.monthName) \(morning.dayNumber) at 07:00 but \(night.monthName) \(night.dayNumber) at 23:00")
        }
    }

    // MARK: - Helpers

    private func vedicTime(_ date: Date, _ place: Place) -> VedicTime {
        SixPartsLib.calculateVedicTime(for: date, location: place.coordinate, timeZone: place.timeZone)
    }

    private func check(_ key: String, _ ok: Bool, _ message: String,
                       file: StaticString = #filePath, line: UInt = #line) {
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

    private func localDate(_ date: String, _ hour: Int, _ minute: Int, in place: Place) -> Date {
        let d = date.split(separator: "-").map { Int($0)! }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = place.timeZone
        return calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: hour, minute: minute))!
    }
}
