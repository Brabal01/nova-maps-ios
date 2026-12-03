import Foundation

enum RoundaboutKind: String, Codable, Equatable, Sendable {
    case standard
    case mini
    case multiLane
    case turbo
}

enum RoundaboutConfidence: String, Codable, Equatable, Sendable {
    case topologyVerified
    case providerStructured
    case textAndGeometry
    case textOnly
}

/// Canonical roundabout maneuver descriptor driving the vector icon, HUD, and voice synthesis.
struct RoundaboutDetails: Equatable, Sendable {
    let exitNumber: Int?
    /// Relative exit direction in degrees from straight-ahead (0° = straight, +90° = right, -90° = left, ±180° = U-turn).
    let exitAngleDegrees: Double?
    let drivingSide: DrivingSide
    let kind: RoundaboutKind
    let confidence: RoundaboutConfidence
    /// Sanitized explanation for an unresolved ordinal. Never contains raw user locations.
    var unresolvedReason: String? = nil
    var topologyAvailable: Bool? = nil
    var topologyAgeSeconds: Int? = nil
    var candidateExitCount: Int? = nil

    func resolving(reason: String?, topologyAvailable: Bool?, candidateExitCount: Int?,
                   topologyAgeSeconds: Int? = nil) -> Self {
        var copy = self
        copy.unresolvedReason = reason
        copy.topologyAvailable = topologyAvailable
        copy.candidateExitCount = candidateExitCount
        copy.topologyAgeSeconds = topologyAgeSeconds
        return copy
    }
}

enum RoundaboutResolver {
    /// An exit number describes its order around the ring. Only geometry supplies its direction.
    static func resolveDetails(
        exitNumber: Int?,
        turnAngleDegrees: Double?,
        location: GeoPoint,
        drivingSideOverride: DrivingSide? = nil,
        kind: RoundaboutKind = .standard,
        confidence: RoundaboutConfidence,
        unresolvedReason: String? = nil
    ) -> RoundaboutDetails {
        let side = drivingSideOverride ?? GlobalRegionEngine.drivingSide(at: location)
        let angle = turnAngleDegrees.flatMap { $0.isFinite ? max(-180, min(180, $0)) : nil }
        let verifiedExit = exitNumber.flatMap { $0 > 0 ? $0 : nil }
        return RoundaboutDetails(
            exitNumber: verifiedExit,
            exitAngleDegrees: angle,
            drivingSide: side,
            kind: kind,
            confidence: confidence,
            unresolvedReason: verifiedExit == nil ? (unresolvedReason ?? "instructionWithoutOrdinal") : nil
        )
    }

    struct ExitCountResult: Equatable, Sendable {
        let exitNumber: Int?
        let candidateExits: Int
        let reason: String
    }

    /// Counts exits on a complete directed ring. An ambiguous join or outbound branch leaves the ordinal unknown.
    static func countExit(
        in graph: RoadGraph,
        entryPoint: GeoPoint,
        departurePoint: GeoPoint,
        drivingSide: DrivingSide,
        approachBearing: Double? = nil,
        departureBearing: Double? = nil
    ) -> Int? {
        countExitResult(in: graph, entryPoint: entryPoint, departurePoint: departurePoint,
                        drivingSide: drivingSide, approachBearing: approachBearing,
                        departureBearing: departureBearing).exitNumber
    }

    /// Diagnostic variant of `countExit`. `candidateExits` is the number of usable exits found
    /// before the trip became ambiguous; it is never used to fabricate an ordinal.
    static func countExitResult(
        in graph: RoadGraph,
        entryPoint: GeoPoint,
        departurePoint: GeoPoint,
        drivingSide: DrivingSide,
        approachBearing: Double? = nil,
        departureBearing: Double? = nil
    ) -> ExitCountResult {
        let entryNode = junction(near: entryPoint, in: graph)
        let targetNode = junction(near: departurePoint, in: graph)
        guard let entryNode, let targetNode else {
            return ExitCountResult(exitNumber: nil, candidateExits: 0, reason: "entryOrDepartureNodeUnmatched")
        }

        if entryNode == targetNode {
            guard graph.nodes[entryNode]?.tags?["highway"] == "mini_roundabout",
                  let approachBearing, let departureBearing else {
                return ExitCountResult(exitNumber: nil, candidateExits: 0, reason: "miniRoundaboutIncomplete")
            }
            let count = countMiniExit(at: entryNode, in: graph, side: drivingSide,
                                      approachBearing: approachBearing, departureBearing: departureBearing)
            return ExitCountResult(exitNumber: count, candidateExits: count ?? 0,
                                   reason: count == nil ? "miniRoundaboutAmbiguous" : "topologyVerified")
        }

        let firstEdges = directedEdges(from: entryNode, in: graph).filter {
            isRoundaboutWay(graph.ways[$0.edge.wayID])
        }
        let rings = firstEdges.compactMap { traceRing(startingAt: $0, entryNode: entryNode, in: graph, side: drivingSide) }
        guard rings.count == 1, let ring = rings.first, let first = ring.first else {
            return ExitCountResult(exitNumber: nil, candidateExits: 0, reason: "ringTraceAmbiguous")
        }
        if let approachBearing {
            let entries = directedEdges(from: entryNode, in: graph, incoming: true).filter {
                !isRoundaboutWay(graph.ways[$0.edge.wayID]) && graph.connected($0, first)
            }
            guard matching(entries, bearing: approachBearing) != nil else {
                return ExitCountResult(exitNumber: nil, candidateExits: 0, reason: "approachDirectionAmbiguous")
            }
        }

        var exits: [RoadMatch] = []
        for edge in ring {
            let node = edge.edge.exit(edge.direction)
            if node == entryNode { break }
            let candidates = outbound(from: node, in: graph).filter { graph.connected(edge, $0) }
            if node == targetNode {
                // A roundabout node can legitimately carry more than one outbound way (a dual
                // carriageway or a fork immediately after the exit). The maneuver's departure
                // bearing must still select exactly one of them; otherwise the ring is ambiguous.
                guard let departure = matching(candidates, bearing: departureBearing) else {
                    return ExitCountResult(exitNumber: nil, candidateExits: exits.count,
                                           reason: "departureDirectionAmbiguous")
                }
                if exits.last.map({ sameExit($0, departure, in: graph) }) != true {
                    exits.append(departure)
                }
                return ExitCountResult(exitNumber: exits.count, candidateExits: exits.count,
                                       reason: "topologyVerified")
            }
            guard candidates.count <= 1 else {
                return ExitCountResult(exitNumber: nil, candidateExits: exits.count,
                                       reason: "intermediateExitAmbiguous")
            }
            if let candidate = candidates.first {
                if exits.last.map({ sameExit($0, candidate, in: graph) }) != true {
                    exits.append(candidate)
                }
            }
        }
        return ExitCountResult(exitNumber: nil, candidateExits: exits.count, reason: "departureNodeNotFound")
    }

    private static func junction(near point: GeoPoint, in graph: RoadGraph) -> Int64? {
        var nodes: [Int64: Double] = [:]
        for edge in graph.candidates(at: point, radius: 24) {
            for (id, location) in [(edge.startNode, edge.start), (edge.endNode, edge.end)] {
                let distance = point.distance(to: location)
                guard distance <= 14,
                      graph.nodes[id]?.tags?["highway"] == "mini_roundabout"
                        || (isRoundaboutWay(graph.ways[edge.wayID]) && graph.edges(at: id).contains {
                            !isRoundaboutWay(graph.ways[$0.wayID])
                        }) else { continue }
                nodes[id] = distance
            }
        }
        let ranked = nodes.sorted { $0.value < $1.value }
        guard let closest = ranked.first,
              ranked.dropFirst().first.map({ $0.value - closest.value >= 4 }) ?? true else { return nil }
        return closest.key
    }

    private static func directedEdges(from node: Int64, in graph: RoadGraph, incoming: Bool = false) -> [RoadMatch] {
        graph.edges(at: node).compactMap { edge in
            let direction: RoadDirection = (edge.startNode == node) != incoming ? .forward : .backward
            guard graph.ways[edge.wayID]?.allowsDriving(direction) == true else { return nil }
            return RoadMatch(edge: edge, direction: direction, fraction: direction == .forward ? 0 : 1, distance: 0)
        }
    }

    private static func traceRing(startingAt first: RoadMatch, entryNode: Int64, in graph: RoadGraph,
                             side: DrivingSide) -> [RoadMatch]? {
        var result = [first]
        var visited = Set([entryNode])
        for _ in 0..<63 {
            guard let last = result.last else { return nil }
            let node = last.edge.exit(last.direction)
            if node == entryNode {
                guard result.count >= 3, graph.connected(last, first) else { return nil }
                let closed = result + [first]
                let winding = zip(closed, closed.dropFirst()).reduce(0.0) {
                    $0 + NavigationMath.delta(bearing($1.0), bearing($1.1))
                }
                return (side.isRoundaboutClockwise ? winding >= 250 : winding <= -250) ? result : nil
            }
            guard visited.insert(node).inserted else { return nil }
            let continuations = directedEdges(from: node, in: graph).filter {
                isRoundaboutWay(graph.ways[$0.edge.wayID])
                    && ($0.edge.wayID != last.edge.wayID || $0.edge.index != last.edge.index)
                    && graph.connected(last, $0)
            }
            guard continuations.count == 1, let next = continuations.first else { return nil }
            result.append(next)
        }
        return nil
    }

    private static func outbound(from node: Int64, in graph: RoadGraph) -> [RoadMatch] {
        directedEdges(from: node, in: graph).filter { candidate in
            guard let way = graph.ways[candidate.edge.wayID], !isRoundaboutWay(way),
                  let highway = way.tags["highway"] else { return false }
            return !["service", "track", "footway", "cycleway", "path"].contains(highway)
                && ["motorcar", "motor_vehicle", "vehicle", "access"].allSatisfy {
                    let access = way.tags["\($0):\(candidate.direction.rawValue)"] ?? way.tags[$0]
                    return access != "destination" && access != "customers" && access != "delivery"
                }
        }
    }

    private static func matching(_ candidates: [RoadMatch], bearing expected: Double?) -> RoadMatch? {
        let matches = candidates.filter { candidate in
            expected.map { abs(NavigationMath.delta(bearing(candidate), $0)) <= 32 } ?? true
        }
        return matches.count == 1 ? matches.first : nil
    }

    private static func bearing(_ match: RoadMatch) -> Double {
        NavigationMath.angle(match.edge.bearing + (match.direction == .forward ? 0 : 180))
    }

    private static func sameExit(_ a: RoadMatch, _ b: RoadMatch, in graph: RoadGraph) -> Bool {
        guard let first = graph.ways[a.edge.wayID], let second = graph.ways[b.edge.wayID],
              let key = first.tags["ref"] ?? first.tags["name"],
              key == (second.tags["ref"] ?? second.tags["name"]) else { return false }
        return abs(NavigationMath.delta(bearing(a), bearing(b))) < 20 && a.position.distance(to: b.position) < 14
    }

    private static func countMiniExit(at node: Int64, in graph: RoadGraph, side: DrivingSide,
                                      approachBearing: Double, departureBearing: Double) -> Int? {
        guard let entry = matching(directedEdges(from: node, in: graph, incoming: true), bearing: approachBearing) else { return nil }
        let choices = outbound(from: node, in: graph).filter {
            ($0.edge.wayID != entry.edge.wayID || $0.edge.index != entry.edge.index) && graph.connected(entry, $0)
        }
        guard let departure = matching(choices, bearing: departureBearing) else { return nil }
        let outside = NavigationMath.angle(approachBearing + 180)
        func order(_ candidate: RoadMatch) -> Double {
            NavigationMath.angle(side.isRoundaboutClockwise ? bearing(candidate) - outside : outside - bearing(candidate))
        }
        let ranked = choices.sorted { order($0) < order($1) }
        guard !zip(ranked, ranked.dropFirst()).contains(where: { a, b in order(b) - order(a) < 10 }),
              let ordinal = ranked.firstIndex(where: { $0.edge.wayID == departure.edge.wayID && $0.edge.index == departure.edge.index })
        else { return nil }
        return ordinal + 1
    }

    static func isRoundaboutWay(_ way: RoadWay?) -> Bool {
        guard let tags = way?.tags else { return false }
        return tags["junction"] == "roundabout" || tags["junction"] == "circular"
    }

    static func detectKind(from way: RoadWay?) -> RoundaboutKind {
        guard let tags = way?.tags else { return .standard }
        if tags["highway"] == "mini_roundabout" { return .mini }
        if tags["roundabout"] == "turbo" || tags["junction:roundabout"] == "turbo" { return .turbo }
        if let lanes = tags["lanes"].flatMap(Int.init), lanes >= 2 { return .multiLane }
        return .standard
    }
}

/// Canonical multilingual voice prompt builder for roundabouts (consistent with icon & HUD).
enum RoundaboutVoiceFormatter {
    static func prompt(
        exitNumber: Int?,
        roadName: String?,
        distanceMeters: Double?,
        units: DistanceUnits,
        locale: Locale
    ) -> String {
        let isCzech = (locale.language.languageCode?.identifier ?? "").lowercased().hasPrefix("cs")
        let cleanRoad = roadName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let validRoad = (cleanRoad?.isEmpty == false) ? cleanRoad : nil

        if isCzech {
            let core: String
            if let exit = exitNumber, exit > 0 {
                let ordinal = czechOrdinalAccusative(exit)
                if let validRoad {
                    core = "použijte na kruhovém objezdu \(ordinal) výjezd na \(validRoad)"
                } else {
                    core = "použijte na kruhovém objezdu \(ordinal) výjezd"
                }
            } else if let validRoad {
                core = "vjeďte na kruhový objezd a pokračujte na \(validRoad)"
            } else {
                core = "vjeďte na kruhový objezd"
            }

            if let distanceMeters, distanceMeters >= 20 {
                let spokenDist = NavigationValueFormatter.distance(distanceMeters, units: units, locale: locale, spoken: true)
                return "Za \(spokenDist) \(core)."
            }
            return core.prefix(1).uppercased() + core.dropFirst() + "."
        } else {
            let core: String
            if let exit = exitNumber, exit > 0 {
                let ordinal = englishOrdinal(exit)
                if let validRoad {
                    core = "at the roundabout, take the \(ordinal) exit onto \(validRoad)"
                } else {
                    core = "at the roundabout, take the \(ordinal) exit"
                }
            } else if let validRoad {
                core = "enter the roundabout toward \(validRoad)"
            } else {
                core = "enter the roundabout"
            }

            if let distanceMeters, distanceMeters >= 20 {
                let spokenDist = NavigationValueFormatter.distance(distanceMeters, units: units, locale: locale, spoken: true)
                return "In \(spokenDist), \(core)."
            }
            return core.prefix(1).uppercased() + core.dropFirst() + "."
        }
    }

    static func czechOrdinalAccusative(_ exit: Int) -> String {
        switch exit {
        case 1: "první"
        case 2: "druhý"
        case 3: "třetí"
        case 4: "čtvrtý"
        case 5: "pátý"
        case 6: "šestý"
        case 7: "sedmý"
        case 8: "osmý"
        case 9: "devátý"
        default: "\(exit)."
        }
    }

    static func englishOrdinal(_ exit: Int) -> String {
        switch exit {
        case 1: "1st"
        case 2: "2nd"
        case 3: "3rd"
        default: "\(exit)th"
        }
    }
}
