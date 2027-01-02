import Foundation
import CoreLocation

@MainActor
public class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let reverseGeocoder: ReverseGeocoding
    private var geocodeTask: Task<Void, Never>?
    private var lastGeocodeCoordinate: CLLocationCoordinate2D?

    @Published public var location: CLLocationCoordinate2D?
    @Published public var locationName: String = "Unknown"
    @Published public var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published public var isManual: Bool = false

    public static let shared = LocationManager()

    public init(reverseGeocoder: ReverseGeocoding = CoreLocationReverseGeocoder()) {
        self.reverseGeocoder = reverseGeocoder
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    /// The current GPS reading in the common location format, or nil before the first reading.
    public var gpsLocation: LocationResult? {
        guard !isManual, let location else { return nil }
        return LocationResult(
            name: locationName,
            latitude: location.latitude,
            longitude: location.longitude,
            timeZoneIdentifier: TimeZone.current.identifier
        )
    }

    public func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    public func startLocation() {
        geocodeTask?.cancel()
        lastGeocodeCoordinate = nil
        isManual = false
        // Never mistake a previously selected manual place for a new GPS reading.
        location = nil
        locationName = "Unknown"
        manager.startUpdatingLocation()
    }

    public func stopLocation() {
        manager.stopUpdatingLocation()
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard let coordinate = locations.last?.coordinate else { return }
            self.updateGPSLocation(coordinate)
        }
    }

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.authorizationStatus = self.manager.authorizationStatus
        }
    }

    public func setManualLocation(latitude: Double, longitude: Double, name: String) {
        geocodeTask?.cancel()
        lastGeocodeCoordinate = nil
        isManual = true
        stopLocation()

        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        guard CLLocationCoordinate2DIsValid(coordinate) else {
            location = nil
            locationName = "Unknown"
            return
        }
        location = coordinate
        locationName = name
    }

    /// Update from GPS and request a place name at most once per kilometre.
    /// Internal for deterministic tests; production updates arrive through CLLocationManagerDelegate.
    func updateGPSLocation(_ coordinate: CLLocationCoordinate2D) {
        guard !isManual, CLLocationCoordinate2DIsValid(coordinate) else { return }
        location = coordinate

        guard shouldReverseGeocode(coordinate) else { return }
        lastGeocodeCoordinate = coordinate
        locationName = LocationResolver.coordinateName(for: coordinate)
        geocodeTask?.cancel()
        geocodeTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let name = try await self.reverseGeocoder.name(for: coordinate)
                guard !Task.isCancelled,
                      !self.isManual,
                      self.sameCoordinate(self.lastGeocodeCoordinate, coordinate) else { return }
                if let name {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.locationName = trimmed.isEmpty
                        ? LocationResolver.coordinateName(for: coordinate)
                        : trimmed
                }
            } catch {
                // Coordinates remain visible and usable when geocoding fails or is offline.
            }
        }
    }

    private func shouldReverseGeocode(_ coordinate: CLLocationCoordinate2D) -> Bool {
        guard let lastGeocodeCoordinate else { return true }
        let previous = CLLocation(
            latitude: lastGeocodeCoordinate.latitude,
            longitude: lastGeocodeCoordinate.longitude
        )
        let current = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return current.distance(from: previous) >= 1_000
    }

    private func sameCoordinate(_ lhs: CLLocationCoordinate2D?, _ rhs: CLLocationCoordinate2D) -> Bool {
        lhs?.latitude == rhs.latitude && lhs?.longitude == rhs.longitude
    }
}
