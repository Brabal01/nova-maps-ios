import Foundation

enum CrossingProtection: String, Codable, Equatable, Hashable, Sendable {
    case barrier
    case protected
    case unprotected
    case unspecified
}

struct RoadObject: Equatable, Identifiable, Sendable {
    enum Kind: Equatable, Hashable, Sendable {
        case trafficSignal
        case railwayCrossing(CrossingProtection)
        case stopSign
        case giveWay

        var title: String {
            switch self {
            case .trafficSignal: String(localized: "Traffic signal")
            case .stopSign: String(localized: "Stop sign")
            case .giveWay: String(localized: "Give way")
            case let .railwayCrossing(protection):
                switch protection {
                case .barrier: String(localized: "Railway crossing with barriers")
                case .protected: String(localized: "Protected railway crossing")
                case .unprotected: String(localized: "Unprotected railway crossing")
                case .unspecified: String(localized: "Railway crossing")
                }
            }
        }
    }

    let id: String
    let nodeID: Int64
    let wayID: Int64
    let kind: Kind
    let point: GeoPoint
    /// Signed distance along the matched road graph (+ ahead, - recently passed).
    let distanceMeters: Double
    let isPassed: Bool
}

/// Extracts strictly road-matched, direction-verified traffic signals, railway level crossings,
/// and STOP signs along the independent OSM `RoadGraph` during active driving navigation and Free Drive.
/// Never displays or fetches objects during route planning; never fabricates live signal states.
enum RoadObjectsEngine {
    static let maxLookAheadMeters: Double = 1_500
    static let passedRetainMeters: Double = 40
    static let signalClusterMeters: Double = 18

    static func extractAhead(
        in graph: RoadGraph,
        match: RoadMatch,
        includeSignals: Bool,
        includeStops: Bool,
        includeCrossings: Bool,
        routePosition: ((Double) -> GeoPoint?)? = nil
    ) -> [RoadObject] {
        guard includeSignals || includeStops || includeCrossings,
              let currentWay = graph.ways[match.edge.wayID] else { return [] }

        var rawObjects: [RoadObject] = []

        // 1. Check recently passed node right behind current position on current edge (for dim-out)
        let entryNodeID = match.edge.entry(match.direction)
        let edgeLen = match.edge.start.distance(to: match.edge.end)
        let behindDist = match.travelFraction * edgeLen
        if behindDist <= passedRetainMeters,
           let obj = classifyNode(
               entryNodeID,
               on: currentWay,
               direction: match.direction,
               distanceMeters: -behindDist,
               isPassed: true,
               graph: graph,
               includeSignals: includeSignals,
               includeStops: includeStops,
               includeCrossings: includeCrossings
           ) {
            rawObjects.append(obj)
        }

        // 2. Walk forward along the matched road and unambiguous single-corridor continuations up to maxLookAheadMeters
        var cursor = match
        var cursorWay = currentWay
        var traveled = (1.0 - match.travelFraction) * edgeLen
        var visitedEdges = Set<String>(["\(match.edge.wayID):\(match.edge.index)"])
        var visitedNodes = Set<Int64>()

        for _ in 0..<64 {
            let exitNodeID = cursor.edge.exit(cursor.direction)
            if visitedNodes.insert(exitNodeID).inserted,
               traveled <= maxLookAheadMeters,
               let obj = classifyNode(
                   exitNodeID,
                   on: cursorWay,
                   direction: cursor.direction,
                   distanceMeters: traveled,
                   isPassed: false,
                   graph: graph,
                   includeSignals: includeSignals,
                   includeStops: includeStops,
                   includeCrossings: includeCrossings
               ) {
                rawObjects.append(obj)
            }

            guard traveled < maxLookAheadMeters else { break }

            // Follow continuation edges in travel direction (prefer same way or same named/ref corridor)
            let forward = graph.forwardEdges(after: cursor).filter { edge, direction in
                graph.connected(cursor, RoadMatch(edge: edge, direction: direction,
                                                 fraction: direction == .forward ? 0 : 1, distance: 0))
            }
            let bearing = cursor.direction == .forward ? cursor.edge.bearing : NavigationMath.angle(cursor.edge.bearing + 180)
            let continuation = if let routePosition {
                routeContinuation(from: forward, distanceFromVehicle: traveled, routePosition: routePosition)
            } else {
                chooseContinuation(from: forward, currentWay: cursorWay, currentBearing: bearing, graph: graph)
            }
            guard let next = continuation else { break }
            let edgeKey = "\(next.edge.wayID):\(next.edge.index)"
            guard visitedEdges.insert(edgeKey).inserted,
                  let nextWay = graph.ways[next.edge.wayID] else { break }

            cursor = RoadMatch(
                edge: next.edge,
                direction: next.direction,
                fraction: next.direction == .forward ? 0 : 1,
                distance: 0
            )
            cursorWay = nextWay
            traveled += next.edge.start.distance(to: next.edge.end)
        }

        return deduplicate(rawObjects)
    }

    private static func classifyNode(
        _ nodeID: Int64,
        on way: RoadWay,
        direction: RoadDirection,
        distanceMeters: Double,
        isPassed: Bool,
        graph: RoadGraph,
        includeSignals: Bool,
        includeStops: Bool,
        includeCrossings: Bool
    ) -> RoadObject? {
        guard let node = graph.nodes[nodeID],
              let tags = node.tags,
              let lat = node.lat, let lon = node.lon,
              let point = GeoPoint(latitude: lat, longitude: lon) else { return nil }

        // Only accept nodes that truly belong to this matched way (rejects side-street stops/signals)
        guard way.nodes.contains(nodeID) else { return nil }

        // 1. Railway level crossing (never confuse grade-separated bridges/tunnels!)
        if includeCrossings, tags["railway"] == "level_crossing" {
            if way.structure() != nil { return nil }
            if let layer = tags["layer"], layer != "0" { return nil }
            let protection = resolveCrossingProtection(tags)
            return RoadObject(
                id: "crossing-\(nodeID)",
                nodeID: nodeID,
                wayID: way.id,
                kind: .railwayCrossing(protection),
                point: point,
                distanceMeters: distanceMeters,
                isPassed: isPassed
            )
        }

        // 2. Traffic signals (represents existence only — never live red/green signal state!)
        if includeSignals, tags["highway"] == "traffic_signals" {
            if !matchesDirection(tags["traffic_signals:direction"] ?? tags["direction"], travel: direction) {
                return nil
            }
            return RoadObject(
                id: "signal-\(nodeID)",
                nodeID: nodeID,
                wayID: way.id,
                kind: .trafficSignal,
                point: point,
                distanceMeters: distanceMeters,
                isPassed: isPassed
            )
        }

        // 3. STOP / give-way sign (strictly directional — never show a side-road obligation on the main road)
        if includeStops, (tags["highway"] == "stop" || tags["highway"] == "give_way") {
            let appliesToAll = tags["stop"] == "all" || tags["give_way"] == "all"
            let sharedJunction = graph.edges(at: nodeID).contains { $0.wayID != way.id }
            let stopDirection = tags["stop:direction"] ?? tags["direction"]
            let explicitDirection = stopDirection != nil
            guard (appliesToAll || explicitDirection || !sharedJunction),
                  matchesDirection(stopDirection, travel: direction),
                  stopDirection == nil || ["forward", "backward", "both", "all"].contains(stopDirection?.lowercased() ?? "") else {
                return nil
            }
            return RoadObject(
                id: "\(tags["highway"] == "give_way" ? "give-way" : "stop")-\(nodeID)",
                nodeID: nodeID,
                wayID: way.id,
                kind: tags["highway"] == "give_way" ? .giveWay : .stopSign,
                point: point,
                distanceMeters: distanceMeters,
                isPassed: isPassed
            )
        }

        return nil
    }

    private static func matchesDirection(_ tag: String?, travel: RoadDirection) -> Bool {
        guard let raw = tag?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !raw.isEmpty else {
            return true
        }
        switch raw {
        case "both", "all": return true
        case "forward": return travel == .forward
        case "backward": return travel == .backward
        default: return true
        }
    }

    private static func resolveCrossingProtection(_ tags: [String: String]) -> CrossingProtection {
        if let barrier = tags["crossing:barrier"]?.lowercased(),
           ["yes", "full", "half", "double_half", "gate"].contains(barrier) {
            return .barrier
        }
        if tags["crossing:light"] == "yes" || tags["crossing:bell"] == "yes" || tags["crossing:saltire"] == "yes" {
            return .protected
        }
        if tags["crossing:barrier"] == "no" && tags["crossing:light"] == "no" {
            return .unprotected
        }
        if tags["crossing"] == "uncontrolled" {
            return .unprotected
        }
        return .unspecified
    }

    private static func routeContinuation(
        from options: [(RoadEdge, RoadDirection)], distanceFromVehicle: Double,
        routePosition: (Double) -> GeoPoint?
    ) -> (edge: RoadEdge, direction: RoadDirection)? {
        let matches = options.filter { edge, direction in
            let start = direction == .forward ? edge.start : edge.end
            let end = direction == .forward ? edge.end : edge.start
            let length = start.distance(to: end)
            let probe = min(16, 0.8 * length)
            guard probe >= 3, let expected = routePosition(distanceFromVehicle + probe) else { return false }
            let projected = NavigationMath.project(expected, from: start, to: end)
            return projected.distance <= min(6, probe * 0.4) && projected.fraction * length >= probe * 0.5
        }
        return matches.count == 1 ? matches.first : nil
    }

    private static func chooseContinuation(
        from options: [(RoadEdge, RoadDirection)],
        currentWay: RoadWay,
        currentBearing: Double,
        graph: RoadGraph
    ) -> (edge: RoadEdge, direction: RoadDirection)? {
        guard !options.isEmpty else { return nil }
        if options.count == 1 { return options[0] }
        let corridorKey = currentWay.tags["ref"] ?? currentWay.tags["name"]
        let scored = options.compactMap { pair -> ((RoadEdge, RoadDirection), Double)? in
            guard let way = graph.ways[pair.0.wayID] else { return nil }
            let nextBearing = pair.1 == .forward ? pair.0.bearing : NavigationMath.angle(pair.0.bearing + 180)
            let delta = abs(NavigationMath.delta(currentBearing, nextBearing))
            guard delta <= 48 else { return nil }
            let sameWayBonus: Double = pair.0.wayID == currentWay.id ? -30 : 0
            let sameCorridorBonus: Double = (corridorKey != nil && (way.tags["ref"] ?? way.tags["name"]) == corridorKey) ? -20 : 0
            return (pair, delta + sameWayBonus + sameCorridorBonus)
        }
        let ranked = scored.sorted { $0.1 < $1.1 }
        guard let best = ranked.first,
              ranked.dropFirst().first.map({ $0.1 - best.1 >= 8 }) ?? true else { return nil }
        return best.0
    }

    /// Clusters nearby signals and keeps an upcoming signal visible ahead of a passed one.
    private static func deduplicate(_ objects: [RoadObject]) -> [RoadObject] {
        var result: [RoadObject] = []
        let ranked = objects.sorted {
            if $0.isPassed != $1.isPassed { return !$0.isPassed }
            return $0.distanceMeters < $1.distanceMeters
        }
        for object in ranked {
            let duplicatesSignal = object.kind == .trafficSignal && result.contains { existing in
                existing.kind == .trafficSignal && existing.point.distance(to: object.point) < signalClusterMeters
            }
            if !duplicatesSignal { result.append(object) }
        }
        return result.sorted { $0.distanceMeters < $1.distanceMeters }
    }
}
