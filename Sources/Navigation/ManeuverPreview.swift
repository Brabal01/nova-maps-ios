import Foundation

struct ManeuverPreviewState: Equatable, Sendable {
    var activeRouteID: UUID? = nil
    var previewedManeuverID: UUID? = nil
    var enteredAt: Date? = nil
    var lastInteractionAt: Date? = nil

    var isPreviewing: Bool {
        previewedManeuverID != nil
    }
}

enum ManeuverPreviewAutoReturnReason: String, Equatable, Sendable {
    case routeRecalculated
    case imminentManeuver
    case inactivityTimeout
    case maneuverPassed
}

/// Pure smart auto-return policy balancing driver safety and walking/stationary inspection comfort.
enum ManeuverPreviewAutoReturnPolicy {
    static let drivingInactivitySeconds: TimeInterval = 15.0
    static let cyclingInactivitySeconds: TimeInterval = 15.0
    static let drivingImminentMeters: Double = 150.0
    static let drivingImminentSeconds: TimeInterval = 10.0
    static let walkingImminentMeters: Double = 40.0
    static let cyclingImminentMeters: Double = 75.0
    static let cyclingImminentSeconds: TimeInterval = 10.0
    static let movingSpeedThreshold: Double = 1.5

    static func shouldAutoReturn(
        state: ManeuverPreviewState,
        mode: RouteMode,
        speed: Double?,
        realManeuverDistance: Double?,
        realManeuverKind: NavigationManeuver.Kind?,
        gpsAccuracy: Double? = nil,
        now: Date = Date()
    ) -> ManeuverPreviewAutoReturnReason? {
        guard state.isPreviewing else { return nil }
        let v = max(0, speed ?? 0)
        let isMoving = v >= movingSpeedThreshold

        switch mode {
        case .driving:
            if isMoving, let last = state.lastInteractionAt,
               now.timeIntervalSince(last) >= drivingInactivitySeconds {
                return .inactivityTimeout
            }
            if let dist = realManeuverDistance, dist >= 0 {
                let complexityBonus: Double = switch realManeuverKind {
                case .roundabout, .exit, .fork, .sharpLeft, .sharpRight, .uTurn:
                    v >= 18 ? 50 : 20
                default:
                    0
                }
                let distanceThreshold = drivingImminentMeters + complexityBonus
                if dist <= distanceThreshold {
                    return .imminentManeuver
                }
                if isMoving && (dist / v) <= drivingImminentSeconds {
                    return .imminentManeuver
                }
            }
            return nil

        case .walking:
            // No inactivity timeout while walking; auto-return smoothly when real turn is ~40m ahead.
            if let dist = realManeuverDistance, dist >= 0 {
                let accuracyPad = min(10, max(0, (gpsAccuracy ?? 0) * 0.25))
                let threshold = max(35, min(50, walkingImminentMeters + accuracyPad))
                if dist <= threshold {
                    return .imminentManeuver
                }
            }
            return nil

        case .cycling:
            if isMoving, let last = state.lastInteractionAt,
               now.timeIntervalSince(last) >= cyclingInactivitySeconds {
                return .inactivityTimeout
            }
            if let dist = realManeuverDistance, dist >= 0 {
                if dist <= cyclingImminentMeters {
                    return .imminentManeuver
                }
                if isMoving && (dist / v) <= cyclingImminentSeconds {
                    return .imminentManeuver
                }
            }
            return nil

        case .transit:
            return nil
        }
    }
}

/// Pure, route-identity-safe controller for horizontal swipe maneuver previewing.
struct ManeuverPreviewController: Equatable, Sendable {
    private(set) var state = ManeuverPreviewState()

    var isPreviewing: Bool { state.isPreviewing }
    var previewedManeuverID: UUID? { state.previewedManeuverID }

    /// Extracts ordered, deduplicated upcoming maneuvers starting from the current maneuver through destination.
    static func upcomingManeuvers(
        from geometry: RouteGeometryIndex,
        legIndex: Int,
        currentOffset: Double,
        currentManeuverID: UUID?
    ) -> [NavigationManeuver] {
        guard geometry.legs.indices.contains(legIndex) else { return [] }
        var raw: [NavigationManeuver] = []
        for idx in legIndex..<geometry.legs.count {
            let legManeuvers = geometry.legs[idx].maneuvers
            if idx == legIndex {
                if let currentManeuverID,
                   let startIdx = legManeuvers.firstIndex(where: { $0.id == currentManeuverID }) {
                    raw.append(contentsOf: legManeuvers[startIdx...])
                } else {
                    raw.append(contentsOf: legManeuvers.filter { $0.offset >= currentOffset - 5 })
                }
            } else {
                raw.append(contentsOf: legManeuvers)
            }
        }

        // Deduplicate same-roundabout exit splits and near-coincident duplicate entries.
        var filtered: [NavigationManeuver] = []
        for candidate in raw {
            if let last = filtered.last {
                if candidate.id == last.id { continue }
                if abs(candidate.offset - last.offset) < 5 &&
                    candidate.presentationInstruction.caseInsensitiveCompare(last.presentationInstruction) == .orderedSame {
                    continue
                }
                if last.kind == .roundabout && candidate.kind == .roundabout &&
                    (candidate.offset - last.offset) < 65 &&
                    (candidate.step.structuredKind == .roundaboutExit || candidate.exitNumber == last.exitNumber) {
                    continue
                }
            }
            filtered.append(candidate)
        }
        return filtered
    }

    static func alongRouteDistance(to maneuver: NavigationManeuver, from currentOffset: Double) -> Double {
        max(0, maneuver.offset - currentOffset)
    }

    static func cameraTarget(for maneuver: NavigationManeuver, geometry: RouteGeometryIndex) -> ManeuverPreviewCameraTarget {
        let approachOffset = max(0, maneuver.offset - 45)
        let exitOffset = min(geometry.length, maneuver.offset + 45)
        let approachPoint = geometry.position(at: approachOffset)
        let exitPoint = geometry.position(at: exitOffset)
        let bearing = approachPoint.map { NavigationMath.bearing($0, maneuver.location) }
            ?? geometry.bearing(at: max(0, maneuver.offset - 8))
        var framing: [GeoPoint] = [maneuver.location]
        if let approachPoint { framing.append(approachPoint) }
        if let exitPoint { framing.append(exitPoint) }
        return ManeuverPreviewCameraTarget(
            maneuverID: maneuver.id,
            focusPoint: maneuver.location,
            approachBearing: bearing,
            framingPoints: framing
        )
    }

    func activeIndex(in maneuvers: [NavigationManeuver]) -> Int {
        guard let id = state.previewedManeuverID,
              let idx = maneuvers.firstIndex(where: { $0.id == id }) else {
            return 0
        }
        return idx
    }

    func previewedManeuver(in maneuvers: [NavigationManeuver]) -> NavigationManeuver? {
        guard let id = state.previewedManeuverID else { return nil }
        return maneuvers.first(where: { $0.id == id })
    }

    /// Swipe left: advance to the next upcoming maneuver.
    @discardableResult
    mutating func stepForward(maneuvers: [NavigationManeuver], routeID: UUID, now: Date = Date()) -> NavigationManeuver? {
        guard maneuvers.count > 1 else { return nil }
        let currentIdx = activeIndex(in: maneuvers)
        let nextIdx = min(maneuvers.count - 1, currentIdx + 1)
        guard nextIdx > 0, nextIdx != currentIdx else { return previewedManeuver(in: maneuvers) }
        let target = maneuvers[nextIdx]
        state.activeRouteID = routeID
        state.previewedManeuverID = target.id
        if state.enteredAt == nil { state.enteredAt = now }
        state.lastInteractionAt = now
        return target
    }

    /// Swipe right: step back toward the live current maneuver. Reaching index 0 exits preview cleanly.
    @discardableResult
    mutating func stepBackward(maneuvers: [NavigationManeuver], routeID: UUID, now: Date = Date()) -> NavigationManeuver? {
        guard state.isPreviewing, !maneuvers.isEmpty else { return nil }
        let currentIdx = activeIndex(in: maneuvers)
        if currentIdx <= 1 {
            exit()
            return nil
        }
        let target = maneuvers[currentIdx - 1]
        state.activeRouteID = routeID
        state.previewedManeuverID = target.id
        state.lastInteractionAt = now
        return target
    }

    mutating func exit() {
        state = ManeuverPreviewState()
    }

    /// Validates preview state against route recalculation or maneuver passage.
    /// Returns a reason if preview was invalidated and exited.
    @discardableResult
    mutating func validate(routeID: UUID, maneuvers: [NavigationManeuver]) -> ManeuverPreviewAutoReturnReason? {
        guard state.isPreviewing else { return nil }
        if state.activeRouteID != routeID {
            exit()
            return .routeRecalculated
        }
        guard let id = state.previewedManeuverID,
              let idx = maneuvers.firstIndex(where: { $0.id == id }),
              idx > 0 else {
            exit()
            return .maneuverPassed
        }
        return nil
    }
}
