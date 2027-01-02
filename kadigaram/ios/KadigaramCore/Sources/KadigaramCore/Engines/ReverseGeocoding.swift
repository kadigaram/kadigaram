import CoreLocation
import Foundation

/// Injectable reverse geocoder used to turn GPS coordinates into a display name.
public protocol ReverseGeocoding: Sendable {
    func name(for coordinate: CLLocationCoordinate2D) async throws -> String?
}

public struct CoreLocationReverseGeocoder: ReverseGeocoding {
    public init() {}

    public func name(for coordinate: CLLocationCoordinate2D) async throws -> String? {
        let placemarks = try await CLGeocoder().reverseGeocodeLocation(
            CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        )
        guard let placemark = placemarks.first else { return nil }

        var components: [String] = []
        for value in [placemark.locality ?? placemark.name, placemark.administrativeArea, placemark.country] {
            guard let component = value?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !component.isEmpty,
                  !components.contains(component) else { continue }
            components.append(component)
        }
        return components.isEmpty ? nil : components.joined(separator: ", ")
    }
}
