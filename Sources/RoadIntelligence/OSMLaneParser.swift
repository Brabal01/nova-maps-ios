import Foundation

/// Parses OpenStreetMap directional lane tags into the canonical `LaneGuidance` model.
///
/// The parser never fabricates a turn arrow. `turn:lanes=none` and an empty column are retained as
/// unknown movements; an unrecognised token rejects the whole layout. Directional arrays are read
/// in the driver's left-to-right order for the selected direction of travel. A bare `lanes` count is
/// only used as the directional count on a one-way way.
enum OSMLaneParser {
    struct Result {
        let guidance: LaneGuidance?
        let rejectionReason: String?
        let declaredLaneCount: Int?
        let parsedLaneCount: Int
        let restrictedLaneCount: Int

        static let rejected = Result(guidance: nil, rejectionReason: "noLaneTags",
                                     declaredLaneCount: nil, parsedLaneCount: 0, restrictedLaneCount: 0)
    }

    /// Recommendation-capable parse. Returns nil when the tags do not establish a movement for the
    /// intended maneuver. The independent resolver calls this only after it has verified the
    /// approach/departure association.
    static func parse(
        tags: [String: String],
        direction: RoadDirection,
        intendedManeuver: NavigationManeuver.Kind,
        followingManeuver: NavigationManeuver.Kind? = nil,
        followingDistanceMeters: Double? = nil,
        approachBearingDegrees: Double? = nil,
        drivingSide: DrivingSide = .right,
        associationVerified: Bool = false,
        maneuverID: UUID? = nil,
        approachWayID: Int64? = nil,
        departureWayID: Int64? = nil,
        approachRoadName: String? = nil,
        departureRoadName: String? = nil
    ) -> LaneGuidance? {
        parseDetailed(
            tags: tags,
            direction: direction,
            intendedManeuver: intendedManeuver,
            followingManeuver: followingManeuver,
            followingDistanceMeters: followingDistanceMeters,
            approachBearingDegrees: approachBearingDegrees,
            drivingSide: drivingSide,
            associationVerified: associationVerified,
            maneuverID: maneuverID,
            approachWayID: approachWayID,
            departureWayID: departureWayID,
            approachRoadName: approachRoadName,
            departureRoadName: departureRoadName
        ).guidance
    }

    /// Layout-only parse for the current-road Road Intelligence details. It never produces a
    /// recommendation and is not a substitute for maneuver-associated guidance.
    static func parseLayout(
        tags: [String: String],
        direction: RoadDirection,
        approachBearingDegrees: Double? = nil,
        drivingSide: DrivingSide = .right
    ) -> LaneGuidance? {
        parseDetailed(
            tags: tags,
            direction: direction,
            intendedManeuver: nil,
            followingManeuver: nil,
            followingDistanceMeters: nil,
            approachBearingDegrees: approachBearingDegrees,
            drivingSide: drivingSide,
            associationVerified: false,
            maneuverID: nil,
            approachWayID: nil,
            departureWayID: nil,
            approachRoadName: nil,
            departureRoadName: nil
        ).guidance
    }

    static func parseDetailed(
        tags: [String: String],
        direction: RoadDirection,
        intendedManeuver: NavigationManeuver.Kind?,
        followingManeuver: NavigationManeuver.Kind? = nil,
        followingDistanceMeters: Double? = nil,
        approachBearingDegrees: Double? = nil,
        drivingSide: DrivingSide = .right,
        associationVerified: Bool = false,
        maneuverID: UUID? = nil,
        approachWayID: Int64? = nil,
        departureWayID: Int64? = nil,
        approachRoadName: String? = nil,
        departureRoadName: String? = nil
    ) -> Result {
        // The following maneuver may influence future timing, but it must never promote a lane
        // without explicit connectivity. Keep the parameters for source compatibility.
        _ = followingManeuver
        _ = followingDistanceMeters

        let oneWay = oneWayDirection(tags)
        let suffix = direction.rawValue
        let oneWayForward = oneWay == .forward
        let directionalTurn = tags["turn:lanes:\(suffix)"]
        let unsuffixedTurn = direction == .forward && oneWayForward ? tags["turn:lanes"] : nil
        guard let rawTurnLanes = directionalTurn ?? unsuffixedTurn,
              !rawTurnLanes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .rejected
        }

        let rawColumns = splitColumns(rawTurnLanes)
        guard (1...12).contains(rawColumns.count) else {
            return Result(guidance: nil, rejectionReason: "laneColumnCountOutOfRange",
                          declaredLaneCount: nil, parsedLaneCount: rawColumns.count, restrictedLaneCount: 0)
        }

        let declared = declaredLaneCount(tags: tags, direction: direction, oneWay: oneWay)
        if let declared, declared != rawColumns.count {
            return Result(guidance: nil, rejectionReason: "laneCountMismatch",
                          declaredLaneCount: declared, parsedLaneCount: rawColumns.count, restrictedLaneCount: 0)
        }
        if let bothWays = Int(tags["lanes:both_ways"] ?? ""), bothWays > 0 {
            // A shared centre lane cannot be assigned safely without evaluating its permitted use.
            return Result(guidance: nil, rejectionReason: "sharedCenterLaneUncertain",
                          declaredLaneCount: declared, parsedLaneCount: rawColumns.count, restrictedLaneCount: 0)
        }

        if hasConditionalLaneAccess(tags) {
            return Result(guidance: nil, rejectionReason: "conditionalLaneAccess",
                          declaredLaneCount: declared, parsedLaneCount: rawColumns.count, restrictedLaneCount: 0)
        }

        let access = laneValues(tags: tags, base: "access", suffix: suffix, fallback: direction == .forward && oneWayForward,
                                count: rawColumns.count)
        let bus = laneValues(tags: tags, base: "bus", suffix: suffix, fallback: direction == .forward && oneWayForward,
                             count: rawColumns.count)
        let psv = laneValues(tags: tags, base: "psv", suffix: suffix, fallback: direction == .forward && oneWayForward,
                             count: rawColumns.count)
        let vehicle = laneValues(tags: tags, base: "vehicle", suffix: suffix, fallback: direction == .forward && oneWayForward,
                                 count: rawColumns.count)
        if access.mismatch || bus.mismatch || psv.mismatch || vehicle.mismatch {
            return Result(guidance: nil, rejectionReason: "laneRestrictionCountMismatch",
                          declaredLaneCount: declared, parsedLaneCount: rawColumns.count, restrictedLaneCount: 0)
        }

        let destination = laneValues(tags: tags, base: "destination", suffix: suffix,
                                     fallback: direction == .forward && oneWayForward,
                                     count: rawColumns.count, lowercased: false)
        let destinationRef = laneValues(tags: tags, base: "destination:ref", suffix: suffix,
                                        fallback: direction == .forward && oneWayForward,
                                        count: rawColumns.count, lowercased: false)
        let destinations = destination.mismatch ? nil : destination.values
        let destinationRefs = destinationRef.mismatch ? nil : destinationRef.values

        let target = intendedManeuver.map { targetLaneDirections(for: $0, drivingSide: drivingSide) } ?? []
        var parsedLanes: [LaneGuidance.Lane] = []
        parsedLanes.reserveCapacity(rawColumns.count)
        var compatibleIndices: [Int] = []
        var restrictedCount = 0

        for (index, column) in rawColumns.enumerated() {
            let movements = parseTurnColumn(column)
            guard !movements.isEmpty else {
                return Result(guidance: nil, rejectionReason: "unrecognizedTurnToken",
                              declaredLaneCount: declared, parsedLaneCount: rawColumns.count,
                              restrictedLaneCount: restrictedCount)
            }

            let accessState = laneAccessState(
                access: access.values?[index],
                bus: bus.values?[index],
                psv: psv.values?[index],
                vehicle: vehicle.values?[index]
            )
            let restricted = accessState.isRestricted
            if restricted { restrictedCount += 1 }

            let matching = accessState.canRecommend && !target.isEmpty
                ? movements.filter { target.contains($0) }
                : []
            if !matching.isEmpty { compatibleIndices.append(index) }

            let evidence = movements.map { movement -> LaneGuidance.DirectionEvidence in
                if accessState.isRestricted { return .init(movement, .restricted) }
                if accessState.isUnknown || movement == .unknown { return .init(movement, .unknown) }
                if target.contains(movement) { return .init(movement, .compatible) }
                return .init(movement, .available)
            }

            parsedLanes.append(
                LaneGuidance.Lane(
                    allowed: movements,
                    recommended: false,
                    isPreferred: false,
                    isRestricted: restricted,
                    evidenceByDirection: evidence,
                    destinations: splitList(destinations?[index]),
                    destinationRefs: splitList(destinationRefs?[index]),
                    restriction: accessState.reason
                )
            )
        }

        guard !parsedLanes.isEmpty else { return .rejected }

        // Layout-only parse: the arrows are mapped, but no recommendation is established.
        guard let intendedManeuver, !target.isEmpty else {
            return Result(
                guidance: laneGuidance(
                    lanes: parsedLanes,
                    approachBearing: approachBearingDegrees,
                    source: "OpenStreetMap (layout)",
                    sourceKind: .openStreetMap,
                    confidence: 0.55,
                    maneuverID: nil,
                    approachWayID: nil,
                    departureWayID: nil,
                    approachRoadName: nil,
                    departureRoadName: nil
                ),
                rejectionReason: nil,
                declaredLaneCount: declared,
                parsedLaneCount: parsedLanes.count,
                restrictedLaneCount: restrictedCount
            )
        }

        guard !compatibleIndices.isEmpty else {
            return Result(guidance: nil, rejectionReason: "noCompatibleLane",
                          declaredLaneCount: declared, parsedLaneCount: parsedLanes.count,
                          restrictedLaneCount: restrictedCount)
        }

        // A single compatible lane can become a recommendation only after the independent resolver
        // has verified the approach, departure and connectivity. Multiple compatible lanes remain
        // compatible: they are legal choices, not a mandatory lane.
        if associationVerified, compatibleIndices.count == 1 {
            let index = compatibleIndices[0]
            let lane = parsedLanes[index]
            let upgradedEvidence = lane.evidenceByDirection.map { item -> LaneGuidance.DirectionEvidence in
                if item.evidence == .compatible { return .init(item.direction, .recommended) }
                return item
            }
            parsedLanes[index] = LaneGuidance.Lane(
                allowed: lane.allowed,
                recommended: true,
                isPreferred: false,
                isRestricted: lane.isRestricted,
                evidenceByDirection: upgradedEvidence,
                destinations: lane.destinations,
                destinationRefs: lane.destinationRefs,
                restriction: lane.restriction
            )
        }

        let confidence: Double = associationVerified ? 0.86 : 0.66
        return Result(
            guidance: laneGuidance(
                lanes: parsedLanes,
                approachBearing: approachBearingDegrees,
                source: "OpenStreetMap",
                sourceKind: .openStreetMap,
                confidence: confidence,
                maneuverID: maneuverID,
                approachWayID: approachWayID,
                departureWayID: departureWayID,
                approachRoadName: approachRoadName,
                departureRoadName: departureRoadName
            ),
            rejectionReason: nil,
            declaredLaneCount: declared,
            parsedLaneCount: parsedLanes.count,
            restrictedLaneCount: restrictedCount
        )
    }

    private static func laneGuidance(
        lanes: [LaneGuidance.Lane],
        approachBearing: Double?,
        source: String,
        sourceKind: LaneGuidance.SourceKind,
        confidence: Double,
        maneuverID: UUID?,
        approachWayID: Int64?,
        departureWayID: Int64?,
        approachRoadName: String?,
        departureRoadName: String?
    ) -> LaneGuidance {
        LaneGuidance(
            lanesInTravelOrder: lanes,
            approachBearingDegrees: approachBearing,
            appliesBeforeMeters: 350,
            source: source,
            confidence: confidence,
            sourceKind: sourceKind,
            maneuverID: maneuverID,
            approachWayID: approachWayID,
            departureWayID: departureWayID,
            approachRoadName: approachRoadName,
            departureRoadName: departureRoadName
        )
    }

    private struct LaneAccessState {
        let isRestricted: Bool
        let isUnknown: Bool
        let reason: String?

        var canRecommend: Bool { !isRestricted && !isUnknown }

        static let open = LaneAccessState(isRestricted: false, isUnknown: false, reason: nil)
        static let unknown = LaneAccessState(isRestricted: false, isUnknown: true, reason: "unknownLaneAccess")
    }

    private static func laneAccessState(access: String?, bus: String?, psv: String?, vehicle: String?) -> LaneAccessState {
        if let vehicle = normalized(vehicle), ["no", "private"].contains(vehicle) {
            return LaneAccessState(isRestricted: true, isUnknown: false, reason: "vehicleRestricted")
        }
        if let bus = normalized(bus), bus == "designated" {
            return LaneAccessState(isRestricted: true, isUnknown: false, reason: "busLane")
        }
        if let psv = normalized(psv), psv == "designated" {
            return LaneAccessState(isRestricted: true, isUnknown: false, reason: "psvLane")
        }
        guard let access = normalized(access) else { return .open }
        switch access {
        case "yes", "designated", "permissive", "official":
            return .open
        case "no", "private", "agricultural", "forestry", "customers", "delivery", "destination":
            return LaneAccessState(isRestricted: true, isUnknown: false, reason: "access:\(access)")
        default:
            return .unknown
        }
    }

    private static func hasConditionalLaneAccess(_ tags: [String: String]) -> Bool {
        tags.keys.contains { key in
            (key.hasPrefix("access") || key.hasPrefix("motorcar") ||
             key.hasPrefix("motor_vehicle") || key.hasPrefix("vehicle") ||
             key.hasPrefix("bus") || key.hasPrefix("psv")) &&
                key.contains(":conditional")
        }
    }

    private struct LaneValues {
        let values: [String]?
        let mismatch: Bool

        static let absent = LaneValues(values: nil, mismatch: false)
    }

    private static func laneValues(tags: [String: String], base: String, suffix: String,
                                   fallback: Bool, count: Int,
                                   lowercased: Bool = true) -> LaneValues {
        let directional = tags["\(base):lanes:\(suffix)"]
        let unsuffixed = fallback ? tags["\(base):lanes"] : nil
        guard let raw = directional ?? unsuffixed, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .absent
        }
        let columns = splitColumns(raw, lowercased: lowercased)
        guard columns.count == count else { return LaneValues(values: nil, mismatch: true) }
        return LaneValues(values: columns, mismatch: false)
    }

    private static func splitList(_ raw: String?) -> [String] {
        guard let raw else { return [] }
        return raw.split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private static func declaredLaneCount(tags: [String: String], direction: RoadDirection,
                                          oneWay: RoadDirection?) -> Int? {
        if let directional = Int(tags["lanes:\(direction.rawValue)"] ?? "") {
            return (1...12).contains(directional) ? directional : nil
        }
        if oneWay != nil, let total = Int(tags["lanes"] ?? "") {
            return (1...12).contains(total) ? total : nil
        }
        return nil
    }

    private static func oneWayDirection(_ tags: [String: String]) -> RoadDirection? {
        switch tags["oneway"] {
        case "yes", "1", "true": return .forward
        case "-1": return .backward
        case nil:
            return tags["junction"] == "roundabout" || tags["highway"] == "motorway" ? .forward : nil
        default:
            return nil
        }
    }

    private static func splitColumns(_ raw: String, lowercased: Bool = true) -> [String] {
        raw.split(separator: "|", omittingEmptySubsequences: false).map {
            let value = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            return lowercased ? value.lowercased() : value
        }
    }

    private static func parseTurnColumn(_ raw: String) -> [LaneGuidance.Direction] {
        if raw.isEmpty || raw == "none" { return [.unknown] }
        let tokens = raw.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        var result: [LaneGuidance.Direction] = []
        for token in tokens {
            guard let direction = mapOSMToken(token) else { return [] }
            if !result.contains(direction) { result.append(direction) }
        }
        return result
    }

    private static func mapOSMToken(_ token: String) -> LaneGuidance.Direction? {
        switch token {
        case "through", "straight": return .straight
        case "left": return .left
        case "slight_left": return .slightLeft
        case "sharp_left": return .sharpLeft
        case "right": return .right
        case "slight_right": return .slightRight
        case "sharp_right": return .sharpRight
        case "reverse": return .uTurn
        case "merge_to_left": return .mergeLeft
        case "merge_to_right": return .mergeRight
        case "none": return .unknown
        default: return nil
        }
    }

    private static func targetLaneDirections(for maneuver: NavigationManeuver.Kind,
                                             drivingSide: DrivingSide) -> Set<LaneGuidance.Direction> {
        _ = drivingSide
        switch maneuver {
        case .straight:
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
        case .uTurn:
            return [.uTurn, .sharpLeft, .left]
        // Exit, ramp, merge, fork and roundabout lanes must be resolved from the verified
        // departure movement, not guessed from the maneuver name or driving side.
        case .exit, .rampStraight, .rampOn, .merge, .fork, .roundabout,
             .unknown, .destination, .waypoint, .ferry:
            return []
        }
    }

    private static func normalized(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.isEmpty ? nil : trimmed
    }
}
