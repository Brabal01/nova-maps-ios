import Foundation

/// Parses OpenStreetMap directional lane tags (`turn:lanes`, `turn:lanes:forward`, `turn:lanes:backward`,
/// `lanes`, `lanes:forward`, `lanes:backward`, `bus:lanes`, `psv:lanes`, `vehicle:lanes`) into canonical
/// `LaneGuidance` in exact left-to-right travel order.
///
/// Explicitly supports continuing STRAIGHT through multi-lane junctions (highlighting ALL valid lanes,
/// e.g. `left;through|through|right` -> highlights lanes 0 & 1) and distinguishes preferred lanes when a
/// follow-up maneuver occurs soon after. Never fabricates lanes when OSM tags are absent or invalid.
enum OSMLaneParser {
    static func parse(
        tags: [String: String],
        direction: RoadDirection,
        intendedManeuver: NavigationManeuver.Kind,
        followingManeuver: NavigationManeuver.Kind? = nil,
        followingDistanceMeters: Double? = nil,
        approachBearingDegrees: Double? = nil,
        drivingSide: DrivingSide = .right
    ) -> LaneGuidance? {
        let suffix = direction.rawValue // "forward" or "backward"
        let isOneWay = ["yes", "1", "true", "-1"].contains(tags["oneway"] ?? "") ||
            tags["junction"] == "roundabout" ||
            tags["highway"] == "motorway"

        // Resolve directional turn:lanes tag (prefer directional tag; only use unsuffixed `turn:lanes` on one-way ways)
        let rawTurnLanes: String? = tags["turn:lanes:\(suffix)"]
            ?? (isOneWay ? tags["turn:lanes"] : nil)

        guard let rawTurnLanes, !rawTurnLanes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }

        // OSM `turn:lanes` is ordered left-to-right relative to the direction of travel (`forward` or `backward`).
        let rawColumns = rawTurnLanes.split(separator: "|", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        guard rawColumns.count >= 2 && rawColumns.count <= 10 else { return nil }

        // Optional restriction tags (bus/psv/taxi-only lanes)
        let busLanes = parseFlagColumns(tags["bus:lanes:\(suffix)"] ?? (isOneWay ? tags["bus:lanes"] : nil), count: rawColumns.count)
        let psvLanes = parseFlagColumns(tags["psv:lanes:\(suffix)"] ?? (isOneWay ? tags["psv:lanes"] : nil), count: rawColumns.count)
        let vehicleLanes = parseFlagColumns(tags["vehicle:lanes:\(suffix)"] ?? (isOneWay ? tags["vehicle:lanes"] : nil), count: rawColumns.count)

        let targetDirections = targetLaneDirections(for: intendedManeuver, drivingSide: drivingSide)
        guard !targetDirections.isEmpty else { return nil }

        var parsedLanes: [LaneGuidance.Lane] = []
        parsedLanes.reserveCapacity(rawColumns.count)

        for (idx, col) in rawColumns.enumerated() {
            let directions = parseTurnColumn(col)
            guard !directions.isEmpty else { return nil } // Corrupt/unrecognized tag -> do not fabricate

            let restricted = isRestrictedForCar(
                bus: busLanes?[idx],
                psv: psvLanes?[idx],
                vehicle: vehicleLanes?[idx]
            )
            let matchesIntended = !restricted && directions.contains(where: { targetDirections.contains($0) })
            parsedLanes.append(
                LaneGuidance.Lane(
                    allowed: directions,
                    recommended: matchesIntended,
                    isPreferred: false,
                    isRestricted: restricted
                )
            )
        }

        // If ZERO lanes match the intended maneuver, do not show misleading lane guidance.
        let validIndices = parsedLanes.indices.filter { parsedLanes[$0].recommended }
        guard !validIndices.isEmpty else { return nil }

        // If a follow-up maneuver occurs soon after (<= 260m) and multiple lanes are valid now,
        // mark the optimal lane(s) for the upcoming turn as `isPreferred = true` while keeping all valid lanes recommended.
        if validIndices.count > 1,
           let nextKind = followingManeuver,
           (followingDistanceMeters ?? 999) <= 260 {
            let preferLeft = [.left, .slightLeft, .sharpLeft, .keepLeft, .uTurn].contains(nextKind)
            let preferRight = [.right, .slightRight, .sharpRight, .keepRight, .exit].contains(nextKind)
            if preferLeft, let first = validIndices.first {
                let l = parsedLanes[first]
                parsedLanes[first] = LaneGuidance.Lane(allowed: l.allowed, recommended: true, isPreferred: true, isRestricted: l.isRestricted)
            } else if preferRight, let last = validIndices.last {
                let l = parsedLanes[last]
                parsedLanes[last] = LaneGuidance.Lane(allowed: l.allowed, recommended: true, isPreferred: true, isRestricted: l.isRestricted)
            }
        }

        return LaneGuidance(
            lanesInTravelOrder: parsedLanes,
            approachBearingDegrees: approachBearingDegrees,
            appliesBeforeMeters: 350,
            source: "OpenStreetMap",
            confidence: 0.92
        )
    }

    private static func parseTurnColumn(_ raw: String) -> [LaneGuidance.Direction] {
        if raw.isEmpty || raw == "none" {
            return [.straight]
        }
        let tokens = raw.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        var result: [LaneGuidance.Direction] = []
        for token in tokens {
            guard let dir = mapOSMToken(token) else { return [] }
            if !result.contains(dir) { result.append(dir) }
        }
        return result
    }

    private static func mapOSMToken(_ token: String) -> LaneGuidance.Direction? {
        switch token {
        case "through", "straight", "none": return .straight
        case "left": return .left
        case "slight_left": return .slightLeft
        case "sharp_left": return .sharpLeft
        case "right": return .right
        case "slight_right": return .slightRight
        case "sharp_right": return .sharpRight
        case "reverse": return .uTurn
        case "merge_to_left": return .mergeLeft
        case "merge_to_right": return .mergeRight
        default: return nil
        }
    }

    private static func targetLaneDirections(for maneuver: NavigationManeuver.Kind, drivingSide: DrivingSide) -> Set<LaneGuidance.Direction> {
        switch maneuver {
        case .straight, .unknown, .destination, .waypoint, .ferry:
            return [.straight]
        case .left:
            return [.left, .slightLeft, .sharpLeft]
        case .slightLeft, .keepLeft:
            return [.slightLeft, .left, .mergeLeft]
        case .sharpLeft:
            return [.sharpLeft, .left]
        case .right:
            return [.right, .slightRight, .sharpRight]
        case .slightRight, .keepRight:
            return [.slightRight, .right, .mergeRight]
        case .sharpRight:
            return [.sharpRight, .right]
        case .exit:
            return drivingSide == .left ? [.slightLeft, .left, .slightRight, .right] : [.slightRight, .right, .slightLeft, .left]
        case .rampOn, .merge, .fork:
            return [.straight, .slightLeft, .slightRight, .mergeLeft, .mergeRight]
        case .uTurn:
            return [.uTurn, .sharpLeft, .left]
        case .roundabout:
            return [.straight, .left, .right, .slightLeft, .slightRight]
        }
    }

    private static func parseFlagColumns(_ raw: String?, count: Int) -> [String]? {
        guard let raw, !raw.isEmpty else { return nil }
        let cols = raw.split(separator: "|", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        return cols.count == count ? cols : nil
    }

    private static func isRestrictedForCar(bus: String?, psv: String?, vehicle: String?) -> Bool {
        if vehicle == "no" || vehicle == "private" { return true }
        if bus == "designated" || psv == "designated" { return true }
        return false
    }
}
