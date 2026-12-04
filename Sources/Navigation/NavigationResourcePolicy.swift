import CoreLocation
import Foundation

/// One centralized, automatic resource policy for navigation. The user never selects a profile;
/// diagnostics describe the current one.
enum NavigationResourceProfile: String, Equatable, Sendable {
    case balanced
    case batterySaver
    case maximumAccuracy

    var title: String {
        switch self {
        case .balanced: String(localized: "Balanced")
        case .batterySaver: String(localized: "Battery Saver")
        case .maximumAccuracy: String(localized: "Maximum Accuracy")
        }
    }
}

struct NavigationResourceInput: Equatable, Sendable {
    var mode: RouteMode
    var guided: Bool
    var foreground: Bool
    var backgroundPreference: Bool
    var lowPower: Bool
    /// `ProcessInfo.ThermalState.rawValue`: nominal 0, fair 1, serious 2, critical 3.
    var thermalRawValue: Int
    var memoryPressure: Bool
    var gpsQuality: NavigationGPSQuality
    var speed: Double?
    var maneuverDistance: Double?
}

struct NavigationResourceDecision: Equatable, Sendable {
    let profile: NavigationResourceProfile
    let desiredAccuracy: CLLocationAccuracy
    let distanceFilter: CLLocationDistance
    let headingActive: Bool
    let allowsTrafficRefresh: Bool
    let allowsAlternativeChecks: Bool
    let allowsTopologyPrefetch: Bool
    let allowsParkingDiscovery: Bool
    let allowsPreviewCapture: Bool

    var isPowerConstrained: Bool { profile == .batterySaver }
}

/// Pure policy with explicit hysteresis. Accuracy is never reduced near a maneuver, while walking,
/// or when GPS quality is degraded: essential guidance wins over power savings.
struct NavigationResourcePolicy {
    private var current: NavigationResourceProfile = .balanced
    private var candidate: NavigationResourceProfile = .balanced
    private var candidateSince: Date?
    private var lastChange = Date.distantPast

    mutating func update(_ input: NavigationResourceInput, now: Date = Date()) -> NavigationResourceDecision {
        let target = targetProfile(input)
        if input.thermalRawValue >= 2 || input.lowPower || input.memoryPressure {
            // System pressure is explicit: apply immediately and keep it until the system recovers.
            apply(target, now: now)
        } else if target == current {
            candidate = target
            candidateSince = nil
        } else {
            if candidate != target {
                candidate = target
                candidateSince = now
            }
            let required: TimeInterval = target == .maximumAccuracy ? 5 : 20
            if let since = candidateSince, now.timeIntervalSince(since) >= required,
               now.timeIntervalSince(lastChange) >= required {
                apply(target, now: now)
            }
        }
        return decision(for: current, input: input)
    }

    mutating func reset() {
        current = .balanced
        candidate = .balanced
        candidateSince = nil
        lastChange = .distantPast
    }

    private mutating func apply(_ profile: NavigationResourceProfile, now: Date) {
        guard current != profile else { return }
        current = profile
        lastChange = now
        candidate = profile
        candidateSince = nil
    }

    private func targetProfile(_ input: NavigationResourceInput) -> NavigationResourceProfile {
        if input.lowPower || input.thermalRawValue >= 2 {
            return .batterySaver
        }
        if input.mode == .walking { return .balanced }
        if input.guided, input.foreground {
            if let distance = input.maneuverDistance, distance <= 500 { return .maximumAccuracy }
            if input.gpsQuality == .reducedAccuracy || input.gpsQuality == .stale { return .maximumAccuracy }
            if input.mode == .driving, (input.speed ?? 0) >= 22 { return .maximumAccuracy }
        }
        if input.thermalRawValue == 1 || input.memoryPressure { return .batterySaver }
        return .balanced
    }

    private func decision(for profile: NavigationResourceProfile,
                          input: NavigationResourceInput) -> NavigationResourceDecision {
        switch profile {
        case .maximumAccuracy:
            return NavigationResourceDecision(
                profile: profile,
                desiredAccuracy: kCLLocationAccuracyBestForNavigation,
                distanceFilter: kCLDistanceFilterNone,
                headingActive: input.foreground && input.mode != .transit,
                allowsTrafficRefresh: input.foreground,
                allowsAlternativeChecks: input.foreground,
                allowsTopologyPrefetch: true,
                allowsParkingDiscovery: input.foreground,
                allowsPreviewCapture: input.foreground
            )
        case .balanced:
            let accuracy: CLLocationAccuracy = input.foreground && input.mode != .transit
                ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyBest
            return NavigationResourceDecision(
                profile: profile,
                desiredAccuracy: accuracy,
                distanceFilter: kCLDistanceFilterNone,
                headingActive: input.foreground && input.mode != .transit,
                allowsTrafficRefresh: input.foreground,
                allowsAlternativeChecks: input.foreground,
                allowsTopologyPrefetch: input.foreground,
                allowsParkingDiscovery: input.foreground,
                allowsPreviewCapture: input.foreground
            )
        case .batterySaver:
            // Never degrade while a maneuver is close or a pedestrian is navigating. Background
            // updates keep Core Location's own filtering so arrival/departure evidence stays valid.
            let nearManeuver = input.foreground &&
                (input.maneuverDistance.map { $0 <= 500 } ?? false)
            let accuracy: CLLocationAccuracy = (nearManeuver || input.mode == .walking)
                ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyBest
            let filter: CLLocationDistance = input.foreground && input.mode == .walking ? 5 : kCLDistanceFilterNone
            return NavigationResourceDecision(
                profile: profile,
                desiredAccuracy: accuracy,
                distanceFilter: filter,
                headingActive: input.foreground && input.mode == .walking,
                allowsTrafficRefresh: false,
                allowsAlternativeChecks: false,
                allowsTopologyPrefetch: input.foreground && nearManeuver,
                allowsParkingDiscovery: input.foreground && !input.lowPower,
                allowsPreviewCapture: input.foreground
            )
        }
    }
}
