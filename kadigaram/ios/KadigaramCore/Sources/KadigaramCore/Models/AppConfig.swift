import Foundation
import CoreLocation
import SixPartsLib  // Import for CalendarSystem enum

public enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case english = "en"
    case sanskrit = "sa"
    case tamil = "ta"
    case telugu = "te"
    case kannada = "kn"
    case malayalam = "ml"

    /// Languages offered in this release. Telugu, Kannada and Malayalam have no translations yet,
    /// so they stay out of the picker until they do.
    public static let available: [AppLanguage] = [.english, .tamil, .sanskrit]

    /// The language saved under `rawValue`, or English if it isn't offered in this release.
    public static func availableLanguage(from rawValue: String?) -> AppLanguage {
        guard let rawValue, let language = AppLanguage(rawValue: rawValue), available.contains(language) else {
            return .english
        }
        return language
    }
}

public enum CalendarSystem: String, CaseIterable, Codable {
    case solar
    case lunar
}

public class AppConfig: ObservableObject {
    @Published public var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: "user_locale")
        }
    }
    
    @Published public var calendarSystem: CalendarSystem {
        didSet {
            UserDefaults.standard.set(calendarSystem.rawValue, forKey: "calendar_mode")
        }
    }
    
    @Published public var isManualLocation: Bool {
        didSet {
            UserDefaults.standard.set(isManualLocation, forKey: "is_manual_location")
        }
    }
    
    @Published public var manualLatitude: Double {
        didSet {
            UserDefaults.standard.set(manualLatitude, forKey: "manual_lat")
        }
    }
    
    @Published public var manualLongitude: Double {
        didSet {
            UserDefaults.standard.set(manualLongitude, forKey: "manual_long")
        }
    }
    
    @Published public var manualLocationName: String {
        didSet {
            UserDefaults.standard.set(manualLocationName, forKey: "manual_location_name")
        }
    }
    
    @Published public var manualTimeZone: String? {
        didSet {
            UserDefaults.standard.set(manualTimeZone, forKey: "manual_time_zone")
        }
    }
    
    /// The persisted manual choice as the same value type used by search and the widget.
    public var manualLocation: LocationResult {
        LocationResult(
            name: manualLocationName,
            latitude: manualLatitude,
            longitude: manualLongitude,
            timeZoneIdentifier: manualTimeZone
        )
    }

    public init() {
        self.language = AppLanguage.availableLanguage(from: UserDefaults.standard.string(forKey: "user_locale"))
        self.calendarSystem = CalendarSystem(rawValue: UserDefaults.standard.string(forKey: "calendar_mode") ?? "solar") ?? .solar
        self.isManualLocation = UserDefaults.standard.bool(forKey: "is_manual_location")
        self.manualLatitude = UserDefaults.standard.double(forKey: "manual_lat") // Default 0.0
        self.manualLongitude = UserDefaults.standard.double(forKey: "manual_long")
        self.manualLocationName = UserDefaults.standard.string(forKey: "manual_location_name") ?? "Chennai, Tamil Nadu"
        self.manualTimeZone = UserDefaults.standard.string(forKey: "manual_time_zone")
        
        // Default to Chennai if 0.0 (fresh install)
        if self.manualLatitude == 0.0 && self.manualLongitude == 0.0 {
            self.manualLatitude = 13.0827
            self.manualLongitude = 80.2707
            self.manualLocationName = "Chennai, Tamil Nadu"
        }
    }
}
