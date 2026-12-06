import Foundation

/// Validated public Waze Universal Link builder for explicit user destination handoff.
///
/// This module strictly performs destination handoff only (`https://waze.com/ul`).
/// It never transmits user current location, search history, or Nova Maps route geometry,
/// and never accesses undocumented or unauthorized Waze data endpoints.
enum WazeHandoff {
    struct Destination: Equatable, Sendable {
        let point: GeoPoint
        let title: String?
        let hasIntermediateStops: Bool
    }

    static let utmSource = "nova_maps_ios"

    /// Builds an official Waze public HTTPS Universal Link (`https://waze.com/ul`) for a valid
    /// destination coordinate using POSIX dot-decimal formatting (`lat,lon`).
    static func navigationURL(for point: GeoPoint) -> URL? {
        guard point.latitude.isFinite, point.longitude.isFinite,
              (-90.0...90.0).contains(point.latitude),
              (-180.0...180.0).contains(point.longitude) else {
            return nil
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "waze.com"
        components.path = "/ul"
        let posix = Locale(identifier: "en_US_POSIX")
        let lat = String(format: "%.6f", locale: posix, point.latitude)
        let lon = String(format: "%.6f", locale: posix, point.longitude)
        components.queryItems = [
            URLQueryItem(name: "ll", value: "\(lat),\(lon)"),
            URLQueryItem(name: "navigate", value: "yes"),
            URLQueryItem(name: "utm_source", value: utmSource)
        ]
        return components.url
    }

    /// Extracts the single final destination from an ordered route waypoint list.
    /// Waze Universal Links accept a single destination; `hasIntermediateStops` informs the UI
    /// so it can state clearly that intermediate stops are not transferred.
    static func destination(for waypoints: [RouteWaypoint]) -> Destination? {
        guard let last = waypoints.last, let point = last.point else { return nil }
        guard navigationURL(for: point) != nil else { return nil }
        let title = last.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return Destination(
            point: point,
            title: title.isEmpty ? nil : title,
            hasIntermediateStops: waypoints.count > 2
        )
    }
}
