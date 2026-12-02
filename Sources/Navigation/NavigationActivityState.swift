import Foundation

/// Single-source navigation telemetry snapshot synchronized from NavigationSession.
/// Consumed by diagnostics, UI, and ready for Live Activities without requiring
/// extra Widget Extension entitlements in the unsigned SideStore target.
struct NavigationActivityState: Equatable, Sendable {
    let routeID: UUID
    let mode: RouteMode
    let state: NavigationState
    let maneuverKind: NavigationManeuver.Kind
    let instruction: String
    let roadName: String?
    let maneuverDistanceMeters: Double?
    let remainingDistanceMeters: Double
    let remainingTimeSeconds: TimeInterval
    let eta: Date
    let provider: RoutingProviderKind
    let offRouteState: OffRouteState
    let isReliable: Bool
    let updatedAt: Date
}
