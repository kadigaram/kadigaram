import XCTest
import CoreLocation
@testable import KadigaramCore
import SixPartsLib

/// Every name the app puts on screen comes from a localization key that the engines build at run time
/// (a Tamil month, a tithi, a nakshatra, a year name). This works out every key the engines can give over
/// more than a year, plus all sixty year names, and checks that the app's own strings turn each one into
/// real text in English, Tamil and Sanskrit, instead of showing the raw key.
///
/// It runs inside the app (KadigaramTests is hosted by the app), so Bundle.main holds the app's
/// .lproj folders, as it does for a real user.
final class TranslationCoverageTests: XCTestCase {

    private let chennai = CLLocationCoordinate2D(latitude: 13.0827, longitude: 80.2707)
    private let ist = TimeZone(identifier: "Asia/Kolkata")!
    private var originalTimeZone: TimeZone!
    private var originalLanguage: String?

    override func setUp() {
        super.setUp()
        originalTimeZone = NSTimeZone.default
        NSTimeZone.default = ist
        originalLanguage = UserDefaults.standard.string(forKey: "user_locale")
    }

    override func tearDown() {
        NSTimeZone.default = originalTimeZone
        UserDefaults.standard.set(originalLanguage, forKey: "user_locale")
        super.tearDown()
    }

    /// Keys the engines give for noon in Chennai on each day from 1 January 2027 for 400 days,
    /// in both calendar modes, plus the sixty year names.
    private func keysTheAppCanShow() async -> [String: String] {
        var keys: [String: String] = [:]  // key -> where it came from
        let engine = VedicEngine()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = ist
        let start = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 12))!
        for offset in 0..<400 {
            let day = calendar.date(byAdding: .day, value: offset, to: start)!
            let label = ISO8601DateFormatter.string(from: day, timeZone: ist, formatOptions: [.withFullDate])
            for mode in CalendarSystem.allCases {
                let vedic = await engine.calculateVedicDate(date: day, location: chennai, calendarSystem: mode)
                keys[vedic.samvatsara] = keys[vedic.samvatsara] ?? "year name on \(label)"
                keys[vedic.maasa] = keys[vedic.maasa] ?? "\(mode.rawValue) month on \(label)"
                keys[vedic.tithi] = keys[vedic.tithi] ?? "tithi on \(label)"
                keys[vedic.nakshatra] = keys[vedic.nakshatra] ?? "nakshatra on \(label)"
            }
            let tamil = SixPartsLib.calculateTamilDate(for: day, location: chennai, timeZone: ist)
            keys[tamil.monthName] = keys[tamil.monthName] ?? "Tamil month on \(label)"
        }
        for year in 1988..<2048 {
            let key = SamvatsaraTable.name(for: year)
            keys[key] = keys[key] ?? "year name for \(year)"
        }
        keys["paksha_letter_shukla"] = "letter after a Shukla paksha tithi"
        keys["paksha_letter_krishna"] = "letter after a Krishna paksha tithi"
        return keys
    }

    func testEnginesCoverEveryKindOfName() async {
        let keys = await keysTheAppCanShow()
        let count = { (prefix: String) in keys.keys.filter { $0.hasPrefix(prefix) }.count }
        // A year has 12 Tamil months and 12 lunar months, 30 tithis (15 names each side), 27 nakshatras, 60 year names.
        XCTAssertGreaterThanOrEqual(count("tithi_"), 15, "tithi keys: \(keys.keys.filter { $0.hasPrefix("tithi_") }.sorted())")
        XCTAssertEqual(count("nakshatra_"), 27, "nakshatra keys: \(keys.keys.filter { $0.hasPrefix("nakshatra_") }.sorted())")
        XCTAssertEqual(count("year_"), 60)
        XCTAssertGreaterThanOrEqual(count("month_"), 24)
    }

    func testEveryNameIsTranslatedInEveryLanguage() async {
        let keys = await keysTheAppCanShow()
        var untranslated: [AppLanguage: [String]] = [:]
        for language in AppLanguage.available {
            let bhasha = BhashaEngine()
            bhasha.setLanguage(language)
            for key in keys.keys.sorted() {
                let text = bhasha.localizedString(key)
                if text.isEmpty || text == key {
                    untranslated[language, default: []].append("\(language.rawValue): \(key) (\(keys[key]!))")
                }
            }
        }
        print("TRANSLATIONS checked \(keys.count) keys in \(AppLanguage.available.map(\.rawValue)); "
              + "untranslated: \(AppLanguage.available.map { "\($0.rawValue) \(untranslated[$0, default: []].count)" })")
        for language in AppLanguage.available {
            let missing = untranslated[language, default: []]
            XCTAssertTrue(missing.isEmpty, "\(language.rawValue) shown as a raw key:\n" + missing.joined(separator: "\n"))
        }
    }

    /// The tithi carries the letter of its half of the moon, except Pournami and Amavasai.
    func testTithiShowsItsHalfOfTheMoon() {
        let expected: [(language: AppLanguage, shukla: String, krishna: String, pournami: String, amavasai: String)] = [
            (.english, "Sapthami\u{00A0}(S)", "Sapthami\u{00A0}(K)", "Pournami", "Amavasai"),
            (.tamil, "சப்தமி\u{00A0}(சு)", "சப்தமி\u{00A0}(கி)", "பௌர்ணமி", "அமாவாசை"),
            (.sanskrit, "सप्तमी\u{00A0}(शु)", "सप्तमी\u{00A0}(कृ)", "पूर्णिमा", "अमावास्या"),
        ]
        for names in expected {
            let bhasha = BhashaEngine()
            bhasha.setLanguage(names.language)
            XCTAssertEqual(bhasha.tithiWithPaksha("tithi_sapthami", .shukla), names.shukla)
            XCTAssertEqual(bhasha.tithiWithPaksha("tithi_sapthami", .krishna), names.krishna)
            XCTAssertEqual(bhasha.tithiWithPaksha("tithi_pournami", .shukla), names.pournami)
            XCTAssertEqual(bhasha.tithiWithPaksha("tithi_amavasai", .krishna), names.amavasai)
        }
    }

    /// Tamil text should be in Tamil script and Sanskrit in Devanagari, so a copy-paste of English into the
    /// wrong file is caught too.
    func testTranslationsAreInTheirOwnScript() async {
        let keys = await keysTheAppCanShow()
        let scripts: [AppLanguage: ClosedRange<UInt32>] = [.tamil: 0x0B80...0x0BFF, .sanskrit: 0x0900...0x097F]
        var wrongScript: [String] = []
        for (language, range) in scripts {
            let bhasha = BhashaEngine()
            bhasha.setLanguage(language)
            for key in keys.keys.sorted() {
                let text = bhasha.localizedString(key)
                guard !text.isEmpty, text != key else { continue }  // reported by the test above
                let inScript = text.unicodeScalars.contains { range.contains($0.value) }
                if !inScript { wrongScript.append("\(language.rawValue): \(key) = \"\(text)\"") }
            }
        }
        XCTAssertTrue(wrongScript.isEmpty, "Not in the language's script:\n" + wrongScript.joined(separator: "\n"))
    }
}
