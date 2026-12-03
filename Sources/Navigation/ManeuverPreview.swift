import Foundation

struct ManeuverPreviewState: Equatable, Sendable {
    var activeRouteID: UUID? = nil
    var previewedManeuverID: UUID? = nil
    var lastInteractionAt: ContinuousClock.Instant? = nil
    var isInteracting = false

    var isPreviewing: Bool {
        previewedManeuverID != nil
    }
}

enum ManeuverPreviewAutoReturnReason: String, Equatable, Sendable {
    case routeRecalculated
    case imminentManeuver
    case inactivityTimeout
    case maneuverPassed
    case manualReturn
}

enum ManeuverPreviewAutoReturnPolicy {
    static func inactivityDeadline(
        state: ManeuverPreviewState, mode: RouteMode, speed: Double?
    ) -> ContinuousClock.Instant? {
        guard state.isPreviewing, !state.isInteracting, let last = state.lastInteractionAt,
              let speed, speed.isFinite else { return nil }
        switch mode {
        case .driving where speed >= 1.0: return last.advanced(by: .seconds(30))
        case .cycling where speed >= 0.9: return last.advanced(by: .seconds(45))
        default: return nil
        }
    }

    static func shouldAutoReturn(
        state: ManeuverPreviewState,
        mode: RouteMode,
        speed: Double?,
        realManeuverDistance: Double?,
        realManeuverKind: NavigationManeuver.Kind?,
        gpsAccuracy: Double,
        isApproaching: Bool,
        now: ContinuousClock.Instant = ContinuousClock().now
    ) -> ManeuverPreviewAutoReturnReason? {
        guard state.isPreviewing else { return nil }
        if isApproaching, let distance = realManeuverDistance, distance.isFinite, distance >= 0,
           let speed, speed.isFinite, let kind = realManeuverKind,
           kind.isTurn || kind == .waypoint || kind == .destination,
           let lead = safetyLead(mode: mode, speed: speed, kind: kind, accuracy: gpsAccuracy),
           distance <= lead {
            return .imminentManeuver
        }
        if let deadline = inactivityDeadline(state: state, mode: mode, speed: speed), now >= deadline {
            return .inactivityTimeout
        }
        return nil
    }

    private static func safetyLead(mode: RouteMode, speed: Double, kind: NavigationManeuver.Kind,
                                   accuracy: Double) -> Double? {
        guard accuracy.isFinite, accuracy >= 0, accuracy <= 45 else { return nil }
        let complex = [.roundabout, .exit, .fork, .sharpLeft, .sharpRight, .uTurn].contains(kind)
        let accuracyMargin = min(10, accuracy * 0.2)
        switch mode {
        case .driving where speed >= 1.0:
            return max(16, min(300, speed * (complex ? 12 : 10))) + accuracyMargin
        case .cycling where speed >= 0.9:
            return max(14, min(115, speed * (complex ? 12 : 10))) + accuracyMargin
        case .walking where speed >= 0.35:
            return max(15, min(40, speed * 24)) + accuracyMargin
        default:
            return nil
        }
    }
}

/// Pure, route-identity-safe controller for horizontal swipe maneuver previewing.
struct ManeuverPreviewController: Equatable, Sendable {
    private struct ApproachSample: Equatable, Sendable {
        let maneuverID: UUID
        var anchor: Double
        var anchorTime: ContinuousClock.Instant
        var latest: Double
        var confirmedAt: ContinuousClock.Instant? = nil
    }

    private(set) var state = ManeuverPreviewState()
    private var approach: ApproachSample?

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
                    last.step.structuredKind == .roundaboutEnter &&
                    candidate.step.structuredKind == .roundaboutExit {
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
    mutating func stepForward(maneuvers: [NavigationManeuver], routeID: UUID,
                              now: ContinuousClock.Instant = ContinuousClock().now) -> NavigationManeuver? {
        if state.isPreviewing { state.lastInteractionAt = now }
        guard maneuvers.count > 1 else { return nil }
        let currentIdx = activeIndex(in: maneuvers)
        let nextIdx = min(maneuvers.count - 1, currentIdx + 1)
        guard nextIdx > 0, nextIdx != currentIdx else { return previewedManeuver(in: maneuvers) }
        let target = maneuvers[nextIdx]
        state.activeRouteID = routeID
        state.previewedManeuverID = target.id
        state.lastInteractionAt = now
        return target
    }

    /// Swipe right: step back toward the live current maneuver. Reaching index 0 exits preview cleanly.
    @discardableResult
    mutating func stepBackward(maneuvers: [NavigationManeuver], routeID: UUID,
                               now: ContinuousClock.Instant = ContinuousClock().now) -> NavigationManeuver? {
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

    mutating func setInteracting(_ isInteracting: Bool, now: ContinuousClock.Instant = ContinuousClock().now) {
        guard state.isInteracting != isInteracting else { return }
        state.isInteracting = isInteracting
        if state.isPreviewing { state.lastInteractionAt = now }
    }

    /// Require real forward movement across reliable fixes for the live maneuver.
    mutating func observeApproach(maneuverID: UUID?, distance: Double?, accuracy: Double,
                                  now: ContinuousClock.Instant = ContinuousClock().now) -> Bool {
        guard let maneuverID, let distance, distance.isFinite, distance >= 0,
              accuracy.isFinite, (0...45).contains(accuracy) else {
            approach = nil
            return false
        }
        guard var sample = approach, sample.maneuverID == maneuverID,
              sample.anchorTime.duration(to: now) <= .seconds(5), distance <= sample.latest + 2 else {
            approach = ApproachSample(maneuverID: maneuverID, anchor: distance, anchorTime: now, latest: distance)
            return false
        }
        sample.latest = distance
        if sample.anchor - distance >= max(1.5, accuracy * 0.20) {
            sample.anchor = distance
            sample.anchorTime = now
            sample.confirmedAt = now
        }
        approach = sample
        return sample.confirmedAt.map { $0.duration(to: now) <= .seconds(3) } ?? false
    }

    mutating func exit() {
        state = ManeuverPreviewState()
        approach = nil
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
