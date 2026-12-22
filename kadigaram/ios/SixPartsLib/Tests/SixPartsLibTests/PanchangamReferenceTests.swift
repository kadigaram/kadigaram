import XCTest
import CoreLocation
@testable import SixPartsLib

/// Compares the app's sunrise, tithi, nakshatra and Tamil date with a published panchangam,
/// so a change that makes Kadigaram disagree with a family panchangam shows up in CI.
///
/// The reference values, their sources and conventions are in `fixtures/panchangam/reference-days.json`
/// at the top of the repository. The web version's tests (web/test) read the same file, so both are held
/// to the same published values. Add or correct a day there, not here.
///
/// Conventions:
/// - Tithi and nakshatra are compared at the published sunrise, the traditional convention for a day's panchangam.
///   Cases where a change falls within a few minutes of sunrise are left out, since they can't be decided reliably.
/// - Sunrise is compared with the file's tolerance (2 minutes), because the published value is rounded to the minute
///   and the sunrise algorithm differs slightly from Drik Panchang's.
/// - The Tamil date is checked at 07:00 and 21:00 local time with the device time zone set to the place's zone,
///   since the Tamil date of a civil day should not change during the day.
///
/// Known mismatches: a case that doesn't match the reference yet can be listed in `knownMismatches`, and it then runs
/// with `XCTExpectFailure`, so CI stays green while it still fails. The expectation is strict: when a fix makes a case
/// match, the test fails until that case is removed from the list. The list is empty today.
final class PanchangamReferenceTests: XCTestCase {

    // MARK: - Reference values

    struct Place {
        let name: String
        let coordinate: CLLocationCoordinate2D
        let timeZone: TimeZone
    }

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
    }

    /// The layout of fixtures/panchangam/reference-days.json.
    private struct Fixture: Decodable {
        struct FixturePlace: Decodable {
            let latitude: Double
            let longitude: Double
            let timeZone: String
        }
        struct Day: Decodable {
            struct Tamil: Decodable {
                let month: String
                let day: Int
            }
            let place: String
            let date: String
            let sunrise: String
            let tithi: Int
            let nakshatra: Int
            let tamil: Tamil?
            let note: String
        }
        let sunriseToleranceSeconds: Double
        let places: [String: FixturePlace]
        let days: [Day]
    }

    /// The shared fixture, found from this file's own path, so it works on the simulator as well as the Mac.
    static let fixtureURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // SixPartsLibTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // SixPartsLib
        .deletingLastPathComponent()  // ios
        .deletingLastPathComponent()  // kadigaram
        .deletingLastPathComponent()  // repository root
        .appendingPathComponent("fixtures/panchangam/reference-days.json")

    private static let loaded: Result<(references: [DayReference], tolerance: TimeInterval), Error> = Result {
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: PanchangamReferenceTests.fixtureURL))
        let references = try fixture.days.map { day -> DayReference in
            guard let p = fixture.places[day.place], let zone = TimeZone(identifier: p.timeZone) else {
                throw NSError(domain: "PanchangamReferenceTests", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "Unknown place or time zone for \(day.place) \(day.date)"])
            }
            let place = Place(name: day.place, coordinate: CLLocationCoordinate2D(latitude: p.latitude, longitude: p.longitude),
                              timeZone: zone)
            return DayReference(place: place, date: day.date, sunrise: day.sunrise, tithi: day.tithi, nakshatra: day.nakshatra,
                                tamilMonth: day.tamil?.month, tamilDay: day.tamil?.day, note: day.note)
        }
        return (references, fixture.sunriseToleranceSeconds)
    }

    /// Every reference day. Throws (failing the test) when the fixture can't be read.
    static func references() throws -> [DayReference] {
        let refs = try loaded.get().references
        XCTAssertGreaterThan(refs.count, 30, "Expected the full list of reference days in \(fixtureURL.path)")
        return refs
    }

    /// Cases that don't match the reference today. Keys are "<place> <date> <check>".
    /// Remove a key once a fix makes that case match.
    static let knownMismatches: Set<String> = []

    // MARK: - Tests

    func testSunriseMatchesPanchangam() throws {
        let tolerance = try Self.loaded.get().tolerance
        for ref in try Self.references() {
            let noon = localDate(ref.date, "12:00", in: ref.place)
            let expected = localDate(ref.date, ref.sunrise, in: ref.place)
            let vedicTime = SixPartsLib.calculateVedicTime(for: noon, location: ref.place.coordinate, timeZone: ref.place.timeZone)
            let difference = vedicTime.sunrise.timeIntervalSince(expected)
            let actual = timeString(vedicTime.sunrise, in: ref.place)
            report("sunrise", ref, expected: ref.sunrise, actual: "\(actual) (\(Int(difference.rounded()))s)")
            check(key(ref, "sunrise"), abs(difference) <= tolerance,
                  "\(ref.place.name) \(ref.date): sunrise \(actual), panchangam \(ref.sunrise) (off by \(Int(difference.rounded()))s)")
        }
    }

    func testTithiAtSunriseMatchesPanchangam() throws {
        let calculator = AstronomicalCalculator()
        for ref in try Self.references() {
            let sunrise = localDate(ref.date, ref.sunrise, in: ref.place)
            let actual = calculator.calculateTithi(date: sunrise, location: ref.place.coordinate).number
            report("tithi", ref, expected: "\(ref.tithi)", actual: "\(actual)")
            check(key(ref, "tithi"), actual == ref.tithi,
                  "\(ref.place.name) \(ref.date): tithi at sunrise \(actual), panchangam \(ref.tithi) (\(ref.note))")
        }
    }

    func testNakshatraAtSunriseMatchesPanchangam() throws {
        let calculator = AstronomicalCalculator()
        for ref in try Self.references() {
            let sunrise = localDate(ref.date, ref.sunrise, in: ref.place)
            let actual = calculator.calculateNakshatra(date: sunrise, location: ref.place.coordinate).number
            report("nakshatra", ref, expected: "\(ref.nakshatra)", actual: "\(actual)")
            check(key(ref, "nakshatra"), actual == ref.nakshatra,
                  "\(ref.place.name) \(ref.date): nakshatra at sunrise \(actual), panchangam \(ref.nakshatra) (\(ref.note))")
        }
    }

    func testTamilDateMatchesPanchangam() throws {
        let originalTimeZone = NSTimeZone.default
        defer { NSTimeZone.default = originalTimeZone }

        for ref in try Self.references() {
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
    func testKnownMismatchesNameRealCases() throws {
        var keys = Set<String>()
        for ref in try Self.references() {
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

    private func timeString(_ date: Date, in place: Place) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = place.timeZone
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
