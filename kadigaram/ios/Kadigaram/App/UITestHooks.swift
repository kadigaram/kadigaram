import Foundation
import KadigaramCore

/// Hooks the screen tests (KadigaramUITests) use to put the app in a known state. They only work in Debug
/// builds and only when the test passes `-UITestMode` at launch, so a release build ignores them.
///
/// Launch arguments:
/// - `-UITestMode`: turns the hooks on.
/// - `-UITestReset`: clears the app's saved settings and alarms before it starts.
/// - `-UITestFixedDate 2027-01-15T09:00:00+05:30`: the dashboard shows this moment instead of the real time,
///   so screenshots and values are the same on every run.
/// - Location search returns a fixed list (Chennai, Auckland, Tromsø) without the network.
///
/// Settings such as the language can also be passed as `-user_locale ta`; UserDefaults reads launch
/// arguments before saved values.
enum UITestHooks {
    #if DEBUG
    static let isActive = ProcessInfo.processInfo.arguments.contains("-UITestMode")
    #else
    static let isActive = false
    #endif

    /// Call once at launch, before anything reads the saved settings.
    static func prepare() {
        guard isActive, ProcessInfo.processInfo.arguments.contains("-UITestReset"),
              let bundleID = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: bundleID)
    }

    /// The moment the dashboard should show.
    static var now: Date {
        fixedDate ?? Date()
    }

    static let fixedDate: Date? = {
        guard isActive else { return nil }
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-UITestFixedDate"), index + 1 < arguments.count else { return nil }
        return ISO8601DateFormatter().date(from: arguments[index + 1])
    }()

    /// Places the location search offers in test mode, filtered by what was typed.
    static func searchResults(for query: String) -> [LocationResult]? {
        guard isActive else { return nil }
        let places = [
            LocationResult(name: "Chennai, Tamil Nadu, India", latitude: 13.0827, longitude: 80.2707,
                           timeZoneIdentifier: "Asia/Kolkata"),
            LocationResult(name: "Auckland, Auckland, New Zealand", latitude: -36.8485, longitude: 174.7633,
                           timeZoneIdentifier: "Pacific/Auckland"),
            LocationResult(name: "Tromsø, Troms, Norway", latitude: 69.6492, longitude: 18.9553,
                           timeZoneIdentifier: "Europe/Oslo"),
        ]
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return places.filter { typed.isEmpty || $0.name.lowercased().hasPrefix(typed) }
    }
}
