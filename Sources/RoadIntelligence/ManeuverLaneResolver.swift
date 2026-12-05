import Foundation

/// Associates independent OSM lane tags with a specific upcoming maneuver. This is deliberately
/// stricter than proximity matching: the approach and departure roads must be found on the route
/// geometry and be connected in the directed road graph, including mapped turn restrictions.
enum ManeuverLaneResolver {
    struct Request {
        let routeID: UUID
        let provider: RoutingProviderKind
        let offset: Double
        let speed: Double?
        let drivingSide: DrivingSide
        let maneuvers: [NavigationManeuver]
        let positionAt: (Double) -> GeoPoint?
    }

    struct Output {
        let guidance: LaneGuidance?
        let rejectionReason: String?
        let windowMeters: Double?

        static let unavailable = Output(guidance: nil, rejectionReason: nil, windowMeters: nil)
    }

    static func resolve(graph: RoadGraph, request: Request) -> Output {
        guard request.provider == .valhalla || request.provider == .osrm else {
            return Output(guidance: nil, rejectionReason: "providerNotEligible", windowMeters: nil)
        }
        guard let maneuver = request.maneuvers.first(where: {
            $0.offset >= request.offset - 5 &&
                $0.kind != .destination && $0.kind != .waypoint && $0.kind != .ferry
        }) else {
            return Output(guidance: nil, rejectionReason: "noUpcomingManeuver", windowMeters: nil)
        }

        let distance = maneuver.offset - request.offset
        let window = displayWindow(for: maneuver, speed: request.speed)
        guard distance >= 0, distance <= window else {
            return Output(guidance: nil, rejectionReason: "outsideLaneWindow", windowMeters: window)
        }
        // The roundabout entry geometry is not the intended exit. V6.7 only adds independent
        // approach lanes after the exit association is verified (Checkpoint 2). Provider-native
        // lanes attached to the roundabout step are unaffected.
        if maneuver.kind == .roundabout {
            return Output(guidance: nil, rejectionReason: "roundaboutApproachNeedsExitAssociation",
                          windowMeters: window)
        }

        guard let approachPoint = request.positionAt(maneuver.offset - 18),
              let preManeuverPoint = request.positionAt(maneuver.offset - 35),
              let departurePoint = request.positionAt(maneuver.offset + 22),
              let postDeparturePoint = request.positionAt(maneuver.offset + 45) else {
            return Output(guidance: nil, rejectionReason: "routeGeometryUnavailable", windowMeters: window)
        }

        let approachBearing = NavigationMath.bearing(preManeuverPoint, maneuver.location)
        let departureBearing = NavigationMath.bearing(maneuver.location, postDeparturePoint)
        guard let approach = matchEdge(graph: graph, at: approachPoint, course: approachBearing, radius: 24),
              let departure = matchEdge(graph: graph, at: departurePoint, course: departureBearing, radius: 28) else {
            return Output(guidance: nil, rejectionReason: "approachOrDepartureUnmatched", windowMeters: window)
        }

        let direct = approach.edge.wayID == departure.edge.wayID && approach.direction == departure.direction
        let connected = connection(graph: graph, from: approach, to: departure)
        guard connected else {
            return Output(guidance: nil, rejectionReason: "approachDepartureDisconnected", windowMeters: window)
        }

        guard let approachWay = graph.ways[approach.edge.wayID],
              let departureWay = graph.ways[departure.edge.wayID],
              approachWay.allowsDriving(approach.direction),
              departureWay.allowsDriving(departure.direction) else {
            return Output(guidance: nil, rejectionReason: "approachDepartureNotDrivable", windowMeters: window)
        }

        let turn = NavigationMath.delta(approachBearing, departureBearing)
        let movement = movementKind(turn: turn)
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        let parsed = OSMLaneParser.parseDetailed(
            tags: approachWay.tags,
            direction: approach.direction,
            intendedManeuver: movement,
            approachBearingDegrees: approachBearing,
            drivingSide: request.drivingSide,
            associationVerified: true,
            maneuverID: maneuver.id,
            approachWayID: approachWay.id,
            departureWayID: departureWay.id,
            approachRoadName: approachWay.displayName(language: language),
            departureRoadName: departureWay.displayName(language: language)
        )

        guard var guidance = parsed.guidance else {
            return Output(guidance: nil, rejectionReason: parsed.rejectionReason ?? "laneParseRejected",
                          windowMeters: window)
        }

        // The parser's base confidence is intentionally conservative. A direct graph connection
        // is stronger than a validated one-edge connector.
        guidance.confidence = min(0.94, (guidance.confidence ?? 0.8) + (direct ? 0.05 : 0.0))
        guidance.appliesBeforeMeters = window
        return Output(guidance: guidance, rejectionReason: nil, windowMeters: window)
    }

    static func displayWindow(for maneuver: NavigationManeuver, speed: Double?) -> Double {
        let pace = max(0, speed ?? 0)
        let highway = maneuver.step.isHighway == true ||
            [.exit, .rampStraight, .rampOn, .merge, .fork].contains(maneuver.kind)
        if highway {
            return min(1_500, max(500, pace * 18))
        }
        if maneuver.kind == .straight {
            return min(500, max(150, pace * 8))
        }
        return min(600, max(180, pace * 10))
    }

    private static func movementKind(turn: Double) -> NavigationManeuver.Kind {
        let magnitude = abs(turn)
        let right = turn > 0
        if magnitude <= 25 { return .straight }
        if magnitude <= 60 { return right ? .slightRight : .slightLeft }
        if magnitude <= 135 { return right ? .right : .left }
        if magnitude <= 160 { return right ? .sharpRight : .sharpLeft }
        return .uTurn
    }

    private static func matchEdge(graph: RoadGraph, at point: GeoPoint, course: Double,
                                  radius: Double) -> RoadMatch? {
        var best: (match: RoadMatch, score: Double)?
        for edge in graph.candidates(at: point, radius: radius) {
            let projection = NavigationMath.project(point, from: edge.start, to: edge.end)
            guard projection.distance <= radius else { continue }
            let forwardError = abs(NavigationMath.delta(edge.bearing, course))
            let backwardError = abs(NavigationMath.delta(edge.bearing + 180, course))
            let direction: RoadDirection = forwardError <= backwardError ? .forward : .backward
            let bearingError = min(forwardError, backwardError)
            guard bearingError <= 55,
                  graph.ways[edge.wayID]?.allowsDriving(direction) == true else { continue }
            let score = projection.distance + bearingError * 0.28
            if best == nil || score < best!.score {
                best = (RoadMatch(edge: edge, direction: direction,
                                  fraction: projection.fraction, distance: projection.distance), score)
            }
        }
        return best?.match
    }

    private static func connection(graph: RoadGraph, from: RoadMatch, to: RoadMatch) -> Bool {
        if from.edge.wayID == to.edge.wayID && from.direction == to.direction { return true }
        if graph.connected(from, to) { return true }
        // A single short connector is common at mapped junctions where the approach and departure
        // are split across multiple OSM ways. More than one connector is not treated as proof.
        for (edge, direction) in graph.forwardEdges(after: from) {
            let middle = RoadMatch(edge: edge, direction: direction, fraction: 0.5, distance: 0)
            if graph.connected(from, middle) && graph.connected(middle, to) {
                return true
            }
        }
        return false
    }
}
