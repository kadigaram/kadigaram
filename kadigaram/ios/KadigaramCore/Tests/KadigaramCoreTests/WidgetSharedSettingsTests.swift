import XCTest
@testable import KadigaramCore

/// The widget runs in its own process and can only read what the app writes to the shared App Group
/// ("group.com.kadigaram.app"). These check that each setting the widget needs is written there.
///
/// Today the location is shared, but the language and the calendar mode are only saved to the app's own
/// UserDefaults.standard, which the widget can't see, so the widget always shows English and the solar
/// calendar. Those two run as known issues with a strict `XCTExpectFailure`: CI stays green while they fail and
/// turns red once they are fixed, as a reminder to take them out of `knownIssues`.
@MainActor
final class WidgetSharedSettingsTests: XCTestCase {

    static let appGroup = "group.com.kadigaram.app"
    static let sharedKeys = ["widgetLocationName", "widgetLatitude", "widgetLongitude", "widgetTimeZone",
                             "user_locale", "calendar_mode"]
    static let appKeys = ["user_locale", "calendar_mode"]
    static let knownIssues: Set<String> = ["language", "calendar mode"]

    private var shared: UserDefaults!
    private var savedShared: [String: Any] = [:]
    private var savedApp: [String: Any] = [:]

    override func setUp() async throws {
        try await super.setUp()
        shared = try XCTUnwrap(UserDefaults(suiteName: Self.appGroup), "The App Group defaults can't be opened")
        for key in Self.sharedKeys { savedShared[key] = shared.object(forKey: key) }
        for key in Self.appKeys { savedApp[key] = UserDefaults.standard.object(forKey: key) }
    }

    override func tearDown() async throws {
        for key in Self.sharedKeys { shared.set(savedShared[key], forKey: key) }
        for key in Self.appKeys { UserDefaults.standard.set(savedApp[key], forKey: key) }
        try await super.tearDown()
    }

    func testLocationReachesTheWidget() {
        let auckland = LocationResult(name: "Auckland", latitude: -36.8485, longitude: 174.7633,
                                      timeZoneIdentifier: "Pacific/Auckland")
        WidgetDataCache.shared.saveLocation(auckland)

        // A fresh cache reads the App Group itself, as the widget process does.
        let read = WidgetDataCache().retrieveLocation()
        XCTAssertEqual(read?.name, "Auckland")
        XCTAssertEqual(read?.latitude ?? 0, -36.8485, accuracy: 0.0001)
        XCTAssertEqual(read?.longitude ?? 0, 174.7633, accuracy: 0.0001)
        XCTAssertEqual(read?.timeZoneIdentifier, "Pacific/Auckland")
    }

    func testLanguageReachesTheWidget() {
        shared.removeObject(forKey: "user_locale")
        for language in AppLanguage.available {
            // The language picker sets it through BhashaEngine; Settings through AppConfig.
            BhashaEngine().setLanguage(language)
            check("language", shared.string(forKey: "user_locale") == language.rawValue,
                  "After choosing \(language.rawValue) with BhashaEngine, the App Group has \(String(describing: shared.string(forKey: "user_locale")))")

            shared.removeObject(forKey: "user_locale")
            AppConfig().language = language
            check("language", shared.string(forKey: "user_locale") == language.rawValue,
                  "After choosing \(language.rawValue) with AppConfig, the App Group has \(String(describing: shared.string(forKey: "user_locale")))")
        }
    }

    func testCalendarModeReachesTheWidget() {
        for mode in CalendarSystem.allCases {
            shared.removeObject(forKey: "calendar_mode")
            AppConfig().calendarSystem = mode
            check("calendar mode", shared.string(forKey: "calendar_mode") == mode.rawValue,
                  "After choosing the \(mode.rawValue) calendar, the App Group has \(String(describing: shared.string(forKey: "calendar_mode")))")
        }
    }

    private func check(_ key: String, _ ok: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        if Self.knownIssues.contains(key) {
            let options = XCTExpectedFailure.Options()
            options.isStrict = true
            XCTExpectFailure("Known issue: the widget can't see the \(key). If this now passes, remove it from knownIssues.", options: options) {
                XCTAssertTrue(ok, "[\(key)] \(message)", file: file, line: line)
            }
        } else {
            XCTAssertTrue(ok, "[\(key)] \(message)", file: file, line: line)
        }
    }
}
