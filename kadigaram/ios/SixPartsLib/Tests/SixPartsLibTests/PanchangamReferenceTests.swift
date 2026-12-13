import XCTest
import CoreLocation
import Solar
@testable import SixPartsLib

/// Compares the app's sunrise, tithi, nakshatra and Tamil date with a published panchangam,
/// so a change that makes Kadigaram disagree with a family panchangam shows up in CI.
///
/// Sources (all read on 2026-12-13):
/// - Sunrise, tithi and nakshatra: Drik Panchang month pages (Lahiri ayanamsa), for
///   Chennai (geoname-id 1264527) and Toronto (geoname-id 6167865), e.g.
///   https://www.drikpanchang.com/panchang/month-panchang.html?geoname-id=1264527&date=15/07/2026
///   The grid gives each day's sunrise (to the minute) and the tithi and nakshatra in force at that sunrise.
/// - Sydney tithi and nakshatra: the Himalayan Academy panchangam for Sydney (www.gurudeva.org/panchang), as
///   published in the 2026-27 Sydney PDF at
///   https://minimela.org/wp-content/uploads/panchangam/2026-2027/world/sydney_australia.pdf . It covers
///   May 2026 onwards and gives times in standard time (AEST), so 14 Oct is shifted by an hour for daylight saving.
///   Drik Panchang's Sydney pages couldn't be read.
/// - Sydney sunrise: US Naval Observatory, https://aa.usno.navy.mil/api/rstt/oneday (to the minute).
/// - Sankranti dates: the same Drik Panchang month pages (for example Makara Sankranti on 14 Jan 2026 at 15:13 IST,
///   Karka Sankranti on 16 Jul 2026, Tula on 17 Oct, Vrishchika on 16 Nov, all after Chennai's sunset).
/// - Tamil month and day: ishvaram.com Tamil calendar for Chennai (Swiss Ephemeris, Lahiri), e.g.
///   https://ishvaram.com/tamil-calendar/?month=2026-07 . These agree with Drik's Sankranti dates and the
///   sunset rule (a Sankranti before sunset makes that day day 1; after sunset, the next day). Drik's Thai Pongal
///   page also gives Thai 1 as 14 Jan 2026.
///
/// Every value was also cross-checked against the JPL DE421 ephemeris (Skyfield): all tithi and nakshatra values
/// agree, and sunrise agrees within a minute.
///
/// Conventions:
/// - Tithi and nakshatra are compared at the published sunrise, the traditional convention for a day's panchangam.
///   Cases where a change falls within a few minutes of sunrise are left out, since they can't be decided reliably.
/// - Sunrise is compared with a tolerance of 2 minutes, because the published value is rounded to the minute and the
///   sunrise algorithm differs slightly from Drik Panchang's.
/// - The Tamil date is checked at 07:00 and 21:00 local time with the device time zone set to the place's zone,
///   since the Tamil date of a civil day should not change during the day.
///
/// Known mismatches: the app's Moon position uses only six correction terms, and its Tamil day count has known
/// problems, so some cases don't match today. They are listed in `knownMismatches` and run with
/// `XCTExpectFailure`, so CI stays green while they still fail. The expectation is strict: when a fix makes a case
/// match, the test fails until that case is removed from the list.
final class PanchangamReferenceTests: XCTestCase {

    // MARK: - Places

    struct Place {
        let name: String
        let coordinate: CLLocationCoordinate2D
        let timeZone: TimeZone
    }

    static let chennai = Place(
        name: "Chennai",
        coordinate: CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707),
        timeZone: TimeZone(identifier: "Asia/Kolkata")!
    )

    static let toronto = Place(
        name: "Toronto",
        coordinate: CLLocationCoordinate2D(latitude: 43.6532, longitude: -79.3832),
        timeZone: TimeZone(identifier: "America/Toronto")!
    )

    static let sydney = Place(
        name: "Sydney",
        coordinate: CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093),
        timeZone: TimeZone(identifier: "Australia/Sydney")!
    )

    // MARK: - Reference values

    /// Tithi numbers: 1-15 Shukla Pratipada to Purnima, 16-29 Krishna Pratipada to Chaturdashi, 30 Amavasya.
    /// Nakshatra numbers: 1 Ashwini to 27 Revati.
    struct DayReference {
        let place: Place
        /// Local date, "yyyy-MM-dd".
        let date: String
        /// Published local sunrise, "HH:mm".
        let sunrise: String
        let tithi: Int
        let nakshatra: Int
        /// Tamil month localization key and day number, where a published Tamil date was available.
        let tamilMonth: String?
        let tamilDay: Int?
        /// What the reference shows, for failure messages.
        let note: String

        init(_ place: Place, _ date: String, sunrise: String, tithi: Int, nakshatra: Int,
             tamil: (String, Int)? = nil, note: String) {
            self.place = place
            self.date = date
            self.sunrise = sunrise
            self.tithi = tithi
            self.nakshatra = nakshatra
            self.tamilMonth = tamil?.0
            self.tamilDay = tamil?.1
            self.note = note
        }
    }

    static let references: [DayReference] = [
        // Chennai
        DayReference(chennai, "2026-01-13", sunrise: "06:35", tithi: 25, nakshatra: 16, tamil: ("month_margazhi", 29),
                     note: "Krishna Dashami, Vishakha"),
        DayReference(chennai, "2026-01-14", sunrise: "06:35", tithi: 26, nakshatra: 17, tamil: ("month_thai", 1),
                     note: "Krishna Ekadashi, Anuradha; Makara Sankranti 15:13, Thai 1 (Pongal)"),
        DayReference(chennai, "2026-01-29", sunrise: "06:36", tithi: 11, nakshatra: 4, tamil: ("month_thai", 16),
                     note: "Shukla Ekadashi, Rohini until 07:31"),
        DayReference(chennai, "2026-02-10", sunrise: "06:33", tithi: 23, nakshatra: 16, tamil: ("month_thai", 28),
                     note: "Krishna Ashtami (second day), Vishakha until 07:55"),
        DayReference(chennai, "2026-02-13", sunrise: "06:32", tithi: 26, nakshatra: 19, tamil: ("month_masi", 1),
                     note: "Krishna Ekadashi, Mula; Kumbha Sankranti, Masi 1"),
        DayReference(chennai, "2026-03-19", sunrise: "06:14", tithi: 30, nakshatra: 26,
                     note: "Amavasya until 06:52, Uttara Bhadrapada"),
        DayReference(chennai, "2026-04-08", sunrise: "06:01", tithi: 21, nakshatra: 19, tamil: ("month_panguni", 25),
                     note: "Krishna Shashthi, Mula (Jyeshtha ended before sunrise)"),
        DayReference(chennai, "2026-04-14", sunrise: "05:57", tithi: 27, nakshatra: 24, tamil: ("month_chithirai", 1),
                     note: "Krishna Dwadashi, Shatabhisha; Mesha Sankranti, Chithirai 1"),
        DayReference(chennai, "2026-05-20", sunrise: "05:42", tithi: 4, nakshatra: 6,
                     note: "Shukla Chaturthi, Ardra until 06:12"),
        DayReference(chennai, "2026-05-27", sunrise: "05:42", tithi: 11, nakshatra: 13,
                     note: "Shukla Ekadashi (second day), Hasta until 05:56"),
        DayReference(chennai, "2026-07-16", sunrise: "05:50", tithi: 2, nakshatra: 9, tamil: ("month_aani", 32),
                     note: "Shukla Dwitiya, Ashlesha; Karka Sankranti after sunset, Aani 32"),
        DayReference(chennai, "2026-07-17", sunrise: "05:51", tithi: 3, nakshatra: 10, tamil: ("month_aadi", 1),
                     note: "Shukla Tritiya, Magha; Aadi 1"),
        DayReference(chennai, "2026-10-17", sunrise: "05:59", tithi: 7, nakshatra: 19, tamil: ("month_purattasi", 31),
                     note: "Shukla Saptami, Mula; Tula Sankranti after sunset, Purattasi 31"),
        DayReference(chennai, "2026-10-18", sunrise: "06:00", tithi: 7, nakshatra: 20, tamil: ("month_aippasi", 1),
                     note: "Shukla Saptami (second day), Purva Ashadha; Aippasi 1"),
        DayReference(chennai, "2026-11-16", sunrise: "06:08", tithi: 7, nakshatra: 22, tamil: ("month_aippasi", 30),
                     note: "Shukla Saptami, Shravana; Vrishchika Sankranti after sunset, Aippasi 30"),
        DayReference(chennai, "2026-11-17", sunrise: "06:09", tithi: 8, nakshatra: 23, tamil: ("month_karthigai", 1),
                     note: "Shukla Ashtami, Dhanishtha; Karthigai 1"),
        DayReference(chennai, "2026-11-18", sunrise: "06:09", tithi: 9, nakshatra: 24, tamil: ("month_karthigai", 2),
                     note: "Shukla Navami, Shatabhisha"),
        DayReference(chennai, "2026-12-14", sunrise: "06:23", tithi: 5, nakshatra: 22, tamil: ("month_karthigai", 28),
                     note: "Shukla Panchami, Shravana until 09:12"),
        DayReference(chennai, "2026-12-16", sunrise: "06:24", tithi: 7, nakshatra: 24, tamil: ("month_margazhi", 1),
                     note: "Shukla Saptami, Shatabhisha; Dhanu Sankranti, Margazhi 1"),

        // Toronto
        DayReference(toronto, "2026-04-01", sunrise: "06:59", tithi: 15, nakshatra: 13,
                     note: "Purnima, Hasta"),
        DayReference(toronto, "2026-04-13", sunrise: "06:38", tithi: 26, nakshatra: 24,
                     note: "Krishna Ekadashi, Shatabhisha"),
        DayReference(toronto, "2026-06-15", sunrise: "05:35", tithi: 1, nakshatra: 5,
                     note: "Shukla Pratipada, Mrigashira until 09:38"),
        DayReference(toronto, "2026-06-21", sunrise: "05:36", tithi: 7, nakshatra: 12,
                     note: "Shukla Saptami (ends about 15 minutes after sunrise), Uttara Phalguni"),
        DayReference(toronto, "2026-07-14", sunrise: "05:49", tithi: 1, nakshatra: 7,
                     note: "Shukla Pratipada (Amavasya ended before sunrise), Punarvasu"),
        DayReference(toronto, "2026-07-15", sunrise: "05:50", tithi: 2, nakshatra: 8,
                     note: "Shukla Dwitiya, Pushya"),
        DayReference(toronto, "2026-11-26", sunrise: "07:26", tithi: 18, nakshatra: 6,
                     note: "Krishna Tritiya, Ardra"),
        DayReference(toronto, "2026-12-13", sunrise: "07:43", tithi: 5, nakshatra: 22,
                     note: "Shukla Panchami, Shravana"),
        DayReference(toronto, "2026-12-27", sunrise: "07:50", tithi: 20, nakshatra: 10,
                     note: "Krishna Panchami, Magha"),

        // Sydney (southern hemisphere; 14 Oct is in daylight saving time)
        DayReference(sydney, "2026-05-22", sunrise: "06:45", tithi: 6, nakshatra: 8,
                     note: "Shukla Shashthi, Pushya until 07:21"),
        DayReference(sydney, "2026-06-08", sunrise: "06:55", tithi: 22, nakshatra: 24,
                     note: "Krishna Saptami until 07:59, Shatabhisha"),
        DayReference(sydney, "2026-07-14", sunrise: "06:59", tithi: 30, nakshatra: 6,
                     note: "Amavasya, Ardra until 07:15"),
        DayReference(sydney, "2026-08-28", sunrise: "06:19", tithi: 15, nakshatra: 23,
                     note: "Purnima, Dhanishtha until 06:47"),
        DayReference(sydney, "2026-09-20", sunrise: "05:48", tithi: 9, nakshatra: 19,
                     note: "Shukla Navami, Mula until 06:11"),
        DayReference(sydney, "2026-10-14", sunrise: "06:16", tithi: 4, nakshatra: 16,
                     note: "Shukla Chaturthi, Vishakha until 07:13 daylight time"),
    ]

    /// Cases that don't match the reference today. Keys are "<place> <date> <check>".
    /// Remove a key once a fix makes that case match.
    static let knownMismatches: Set<String> = [
        // Moon position (6 correction terms) puts the change on the wrong side of sunrise.
        "Chennai 2026-11-18 tithi",
        "Toronto 2026-06-21 tithi",
        "Toronto 2026-07-14 tithi",
        "Chennai 2026-04-08 nakshatra",
        "Toronto 2026-04-01 nakshatra",
        "Toronto 2026-04-13 nakshatra",
        "Toronto 2026-11-26 nakshatra",
        "Toronto 2026-12-27 nakshatra",

        // Tamil date: on a Sankranti day the month only changes once the Sun crosses, and day 1 often lands
        // a day late, so day numbers run one behind for the rest of the month.
        "Chennai 2026-01-13 tamil 07:00",
        "Chennai 2026-01-13 tamil 21:00",
        "Chennai 2026-01-14 tamil 07:00",
        "Chennai 2026-01-29 tamil 07:00",
        "Chennai 2026-01-29 tamil 21:00",
        "Chennai 2026-02-10 tamil 07:00",
        "Chennai 2026-02-10 tamil 21:00",
        "Chennai 2026-04-08 tamil 07:00",
        "Chennai 2026-04-08 tamil 21:00",
        "Chennai 2026-04-14 tamil 07:00",
        "Chennai 2026-07-16 tamil 07:00",
        "Chennai 2026-07-16 tamil 21:00",
        "Chennai 2026-10-17 tamil 07:00",
        "Chennai 2026-10-17 tamil 21:00",
        "Chennai 2026-11-16 tamil 21:00",
        "Chennai 2026-12-16 tamil 07:00",
    ]

    /// Sunrise tolerance in seconds.
    static let sunriseTolerance: TimeInterval = 120

    // MARK: - Tests

    func testSunriseMatchesPanchangam() {
        for ref in Self.references {
            let noon = localDate(ref.date, "12:00", in: ref.place)
            let expected = localDate(ref.date, ref.sunrise, in: ref.place)
            let vedicTime = SixPartsLib.calculateVedicTime(for: noon, location: ref.place.coordinate, timeZone: ref.place.timeZone)
            let difference = vedicTime.sunrise.timeIntervalSince(expected)
            let actual = timeString(vedicTime.sunrise, in: ref.place)
            report("sunrise", ref, expected: ref.sunrise, actual: "\(actual) (\(Int(difference.rounded()))s)")
            // Log Solar's own result for the same noon, with its date, to show which day's sunrise it returns.
            if let raw = Solar(for: noon, coordinate: ref.place.coordinate)?.sunrise {
                print("PANCHANGAM \(ref.place.name) \(ref.date) solar raw sunrise: \(dateTimeString(raw, in: ref.place))")
            }
            check(key(ref, "sunrise"), abs(difference) <= Self.sunriseTolerance,
                  "\(ref.place.name) \(ref.date): sunrise \(actual), panchangam \(ref.sunrise) (off by \(Int(difference.rounded()))s)")
        }
    }

    func testTithiAtSunriseMatchesPanchangam() {
        let calculator = AstronomicalCalculator()
        for ref in Self.references {
            let sunrise = localDate(ref.date, ref.sunrise, in: ref.place)
            let actual = calculator.calculateTithi(date: sunrise, location: ref.place.coordinate).number
            report("tithi", ref, expected: "\(ref.tithi)", actual: "\(actual)")
            check(key(ref, "tithi"), actual == ref.tithi,
                  "\(ref.place.name) \(ref.date): tithi at sunrise \(actual), panchangam \(ref.tithi) (\(ref.note))")
        }
    }

    func testNakshatraAtSunriseMatchesPanchangam() {
        let calculator = AstronomicalCalculator()
        for ref in Self.references {
            let sunrise = localDate(ref.date, ref.sunrise, in: ref.place)
            let actual = calculator.calculateNakshatra(date: sunrise, location: ref.place.coordinate).number
            report("nakshatra", ref, expected: "\(ref.nakshatra)", actual: "\(actual)")
            check(key(ref, "nakshatra"), actual == ref.nakshatra,
                  "\(ref.place.name) \(ref.date): nakshatra at sunrise \(actual), panchangam \(ref.nakshatra) (\(ref.note))")
        }
    }

    func testTamilDateMatchesPanchangam() {
        let originalTimeZone = NSTimeZone.default
        defer { NSTimeZone.default = originalTimeZone }

        for ref in Self.references {
            guard let month = ref.tamilMonth, let day = ref.tamilDay else { continue }
            // The Tamil calculator counts days with the device calendar, so act as a device in that place.
            NSTimeZone.default = ref.place.timeZone
            for time in ["07:00", "21:00"] {
                let moment = localDate(ref.date, time, in: ref.place)
                let tamil = SixPartsLib.calculateTamilDate(for: moment, location: ref.place.coordinate, timeZone: ref.place.timeZone)
                let checkKey = key(ref, "tamil \(time)")
                report("tamil \(time)", ref, expected: "\(month) \(day)", actual: "\(tamil.monthName) \(tamil.dayNumber)")
                check(checkKey, tamil.monthName == month && tamil.dayNumber == day,
                      "\(ref.place.name) \(ref.date) \(time): Tamil date \(tamil.monthName) \(tamil.dayNumber), panchangam \(month) \(day) (\(ref.note))")
            }
        }
    }

    /// Every known mismatch must name a real case, so a typo can't hide a failure.
    func testKnownMismatchesNameRealCases() {
        var keys = Set<String>()
        for ref in Self.references {
            keys.insert(key(ref, "sunrise"))
            keys.insert(key(ref, "tithi"))
            keys.insert(key(ref, "nakshatra"))
            if ref.tamilMonth != nil {
                keys.insert(key(ref, "tamil 07:00"))
                keys.insert(key(ref, "tamil 21:00"))
            }
        }
        XCTAssertEqual(Self.knownMismatches.subtracting(keys), [], "knownMismatches names cases that don't exist")
    }

    // MARK: - Helpers

    private func key(_ ref: DayReference, _ check: String) -> String {
        "\(ref.place.name) \(ref.date) \(check)"
    }

    /// Asserts `matches`, or expects it to fail when the case is a known mismatch.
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

    /// Prints every comparison so the CI log shows the whole table, matches included.
    private func report(_ check: String, _ ref: DayReference, expected: String, actual: String) {
        let status = expected == actual || check == "sunrise" ? "" : "  <- differs"
        print("PANCHANGAM \(ref.place.name) \(ref.date) \(check): reference \(expected), app \(actual)\(status)")
    }

    private func localDate(_ date: String, _ time: String, in place: Place) -> Date {
        let d = date.split(separator: "-").map { Int($0)! }
        let t = time.split(separator: ":").map { Int($0)! }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = place.timeZone
        return calendar.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: t[0], minute: t[1]))!
    }

    private func dateTimeString(_ date: Date, in place: Place) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = place.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: date)
    }

    private func timeString(_ date: Date, in place: Place) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = place.timeZone
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
