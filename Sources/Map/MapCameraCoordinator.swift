import MapKit
import Observation

/// Which context currently owns the map camera. A higher authority always wins, and every
/// authority change invalidates requests issued under the previous generation so a stale
/// asynchronous command can never overwrite a newer context.
enum MapCameraAuthority: Int, Comparable, Sendable {
    case browse = 0
    case userTracking = 1
    case searchResults = 2
    case selectedPlace = 3
    case routePlanning = 4
    case activeNavigation = 5
    case maneuverPreview = 6

    static func < (left: MapCameraAuthority, right: MapCameraAuthority) -> Bool {
        left.rawValue < right.rawValue
    }

    var title: String {
        switch self {
        case .browse: "browse"
        case .userTracking: "userTracking"
        case .searchResults: "searchResults"
        case .selectedPlace: "selectedPlace"
        case .routePlanning: "routePlanning"
        case .activeNavigation: "activeNavigation"
        case .maneuverPreview: "maneuverPreview"
        }
    }
}

/// Single source of truth for camera ownership.
///
/// Every `MKMapView` camera mutation is authorised through this object. A writer asks for a
/// token, then re-checks `isCurrent(_:for:)` immediately before touching the map. A context
/// change (`claim`/`reset`) rotates the token, so an in-flight task from the previous context
/// becomes a no-op instead of fighting the new one.
@MainActor @Observable
final class MapCameraCoordinator {
    private(set) var authority: MapCameraAuthority = .browse
    private(set) var generation = UUID()
    private(set) var lastReason = "browse"
    /// Rendered span of the most recent search/selection write, in metres. Diagnostics only.
    private(set) var lastRenderedSpanMeters: Double?
    /// Span the last write was allowed to produce, in metres. Diagnostics only.
    private(set) var lastRequestedSpanMeters: Double?

    /// Raises the authority (never lowers it) and invalidates pending requests.
    func claim(_ requested: MapCameraAuthority, reason: String) {
        if requested > authority { authority = requested }
        lastReason = reason
        generation = UUID()
    }

    /// Sets the authority explicitly, used when returning to an earlier context.
    func reset(to newAuthority: MapCameraAuthority, reason: String) {
        authority = newAuthority
        lastReason = reason
        generation = UUID()
    }

    func token() -> UUID { generation }

    /// A request may run only when the current authority does not outrank it.
    func permits(_ requested: MapCameraAuthority) -> Bool {
        requested >= authority
    }

    func isCurrent(_ token: UUID, for requested: MapCameraAuthority) -> Bool {
        token == generation && permits(requested)
    }

    func recordRenderedSpan(_ meters: Double?, requested: Double?) {
        if let meters, meters.isFinite { lastRenderedSpanMeters = meters }
        lastRequestedSpanMeters = requested
    }

    /// Largest on-screen dimension of a region in metres. Used to validate what the user really
    /// sees after MapKit applied edge padding and the screen aspect ratio.
    static func visibleSpanMeters(of region: MKCoordinateRegion) -> Double {
        guard region.center.latitude.isFinite, region.center.longitude.isFinite,
              region.span.latitudeDelta.isFinite, region.span.longitudeDelta.isFinite else { return 0 }
        let latitudeMeters = abs(region.span.latitudeDelta) * 111_320
        let longitudeMeters = abs(region.span.longitudeDelta) * 111_320
            * cos(region.center.latitude * .pi / 180)
        return max(latitudeMeters, longitudeMeters)
    }
}
