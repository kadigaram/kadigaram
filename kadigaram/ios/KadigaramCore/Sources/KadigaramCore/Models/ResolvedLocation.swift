import CoreLocation
import Foundation

/// Where the currently displayed coordinates came from.
public enum LocationSource: String, Equatable, Sendable {
    case manual
    case gps
    case fallback
}

/// The single location snapshot used for calculations, display and the widget.
///
/// `timeZone` is kept separately because a searched place may not supply one. The result's
/// identifier is not used for equality: reading the same persisted settings may create new IDs.
public struct ResolvedLocation: Equatable, Sendable {
    public let result: LocationResult
    public let source: LocationSource
    public let timeZone: TimeZone

    public var name: String { result.name }
    public var coordinate: CLLocationCoordinate2D { result.coordinate }

    public init(result: LocationResult, source: LocationSource, timeZone: TimeZone) {
        self.result = result
        self.source = source
        self.timeZone = timeZone
    }

    public static func == (lhs: ResolvedLocation, rhs: ResolvedLocation) -> Bool {
        lhs.source == rhs.source
            && lhs.name == rhs.name
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
            && lhs.timeZone.identifier == rhs.timeZone.identifier
    }
}

/// Deterministic location selection shared by the dashboard, alarms and widget cache.
public enum LocationResolver {
    /// The existing Chennai fallback, now carrying the time zone of the place actually used.
    public static let fallback = ResolvedLocation(
        result: LocationResult(
            id: UUID(uuidString: "4F7F0B9B-8A2E-4C8D-A1B5-80E7D6A8F001")!,
            name: "Chennai, Tamil Nadu",
            latitude: 13.0827,
            longitude: 80.2707,
            timeZoneIdentifier: "Asia/Kolkata"
        ),
        source: .fallback,
        timeZone: TimeZone(identifier: "Asia/Kolkata")!
    )

    /// Resolve without reading global state, so every branch can be verified with fixed inputs.
    public static func resolve(
        isManualLocation: Bool,
        manualLocation: LocationResult,
        gpsLocation: LocationResult?,
        deviceTimeZone: TimeZone
    ) -> ResolvedLocation {
        if isManualLocation, isValid(manualLocation) {
            return ResolvedLocation(
                result: normalized(manualLocation),
                source: .manual,
                timeZone: manualLocation.timeZone ?? deviceTimeZone
            )
        }

        guard let gpsLocation, isValid(gpsLocation) else { return fallback }
        return ResolvedLocation(
            result: normalized(gpsLocation),
            source: .gps,
            timeZone: deviceTimeZone
        )
    }

    /// Resolve the app's persisted settings and current GPS state.
    @MainActor
    public static func resolve(
        appConfig: AppConfig,
        locationManager: LocationManager,
        deviceTimeZone: TimeZone = .current
    ) -> ResolvedLocation {
        resolve(
            isManualLocation: appConfig.isManualLocation,
            manualLocation: appConfig.manualLocation,
            gpsLocation: locationManager.gpsLocation,
            deviceTimeZone: deviceTimeZone
        )
    }

    /// A locale-independent, readable fallback when reverse geocoding is unavailable.
    public static func coordinateName(for coordinate: CLLocationCoordinate2D) -> String {
        String(
            format: "%.4f, %.4f",
            locale: Locale(identifier: "en_US_POSIX"),
            coordinate.latitude,
            coordinate.longitude
        )
    }

    private static func isValid(_ location: LocationResult) -> Bool {
        CLLocationCoordinate2DIsValid(location.coordinate)
    }

    private static func normalized(_ location: LocationResult) -> LocationResult {
        let trimmed = location.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty || trimmed.caseInsensitiveCompare("Unknown") == .orderedSame
            ? coordinateName(for: location.coordinate)
            : trimmed
        return LocationResult(
            id: location.id,
            name: name,
            latitude: location.latitude,
            longitude: location.longitude,
            timeZoneIdentifier: location.timeZoneIdentifier
        )
    }
}
