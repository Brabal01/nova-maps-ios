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
    let exitAngleDegrees: Double
    let drivingSide: DrivingSide
    let kind: RoundaboutKind
    let confidence: RoundaboutConfidence
}

enum RoundaboutResolver {
    /// Estimates the visual exit direction angle from geometry turn angle if available, or conservatively
    /// from the exit number & driving side only for icon exit-arm geometry (never fabricating exitNumber!).
    static func resolveDetails(
        exitNumber: Int?,
        turnAngleDegrees: Double?,
        location: GeoPoint,
        drivingSideOverride: DrivingSide? = nil,
        kind: RoundaboutKind = .standard,
        confidence: RoundaboutConfidence
    ) -> RoundaboutDetails {
        let side = drivingSideOverride ?? GlobalRegionEngine.drivingSide(at: location)
        let angle: Double
        if let turnAngleDegrees, turnAngleDegrees.isFinite {
            angle = max(-165, min(165, turnAngleDegrees))
        } else if let exitNumber, exitNumber > 0 {
            // Right-hand traffic (counter-clockwise): 1st exit ~ +90° (right), 2nd ~ 0° (straight), 3rd ~ -90° (left), 4th ~ -150°
            // Left-hand traffic (clockwise): 1st exit ~ -90° (left), 2nd ~ 0° (straight), 3rd ~ +90° (right), 4th ~ +150°
            let sign: Double = side == .right ? 1.0 : -1.0
            switch exitNumber {
            case 1: angle = sign * 90.0
            case 2: angle = 0.0
            case 3: angle = -sign * 90.0
            default: angle = -sign * 145.0
            }
        } else {
            angle = 0.0
        }
        return RoundaboutDetails(
            exitNumber: exitNumber,
            exitAngleDegrees: angle,
            drivingSide: side,
            kind: kind,
            confidence: confidence
        )
    }

    /// Topologically counts usable drivable exits around an OSM roundabout ring from entry to departure,
    /// ignoring incoming-only one-ways, prohibited/service ways, and turn-restricted exits.
    static func countExit(
        in graph: RoadGraph,
        entryPoint: GeoPoint,
        departurePoint: GeoPoint,
        drivingSide: DrivingSide
    ) -> Int? {
        // Find the nearest roundabout ring nodes to entryPoint and departurePoint deterministically
        let entryCandidates = graph.candidates(at: entryPoint, radius: 35).filter { edge in
            isRoundaboutWay(graph.ways[edge.wayID])
        }
        let exitCandidates = graph.candidates(at: departurePoint, radius: 35).filter { edge in
            isRoundaboutWay(graph.ways[edge.wayID])
        }

        func nearestNode(to target: GeoPoint, in edges: [RoadEdge]) -> Int64? {
            var bestNode: Int64?
            var bestDist = Double.infinity
            for edge in edges {
                let dStart = target.distance(to: edge.start)
                if dStart < bestDist { bestDist = dStart; bestNode = edge.startNode }
                let dEnd = target.distance(to: edge.end)
                if dEnd < bestDist { bestDist = dEnd; bestNode = edge.endNode }
            }
            return bestNode
        }

        guard let entryNode = nearestNode(to: entryPoint, in: entryCandidates),
              let targetNode = nearestNode(to: departurePoint, in: exitCandidates),
              entryNode != targetNode,
              let firstRingEdge = graph.edges(at: entryNode).first(where: { edge in
                  isRoundaboutWay(graph.ways[edge.wayID]) && edge.startNode == entryNode
              }) else { return nil }

        // Traverse roundabout ring in forward direction (OSM roundabout ways are always directed in travel direction)
        var visitedNodes = Set<Int64>([entryNode])
        var currentNode = firstRingEdge.endNode
        var exitCount = 0
        var lastExitPoint: GeoPoint?

        for _ in 0..<64 {
            if !visitedNodes.insert(currentNode).inserted { break }

            // Check if any usable non-roundabout outgoing drivable edge leaves `currentNode`
            let outgoing = graph.edges(at: currentNode).filter { edge in
                guard let way = graph.ways[edge.wayID], !isRoundaboutWay(way) else { return false }
                let direction: RoadDirection = edge.startNode == currentNode ? .forward : .backward
                guard way.allowsDriving(direction) else { return false }
                // Exclude non-public service roads / driveways from public exit counts
                if let hw = way.tags["highway"], ["service", "track", "footway", "cycleway", "path"].contains(hw) {
                    return false
                }
                return true
            }

            if let firstOut = outgoing.first {
                let nodePoint = firstOut.startNode == currentNode ? firstOut.start : firstOut.end
                // Merge split dual-carriageway exit stubs within 12 meters as a single logical exit
                let isDuplicateSplit = lastExitPoint.map { $0.distance(to: nodePoint) < 12 } ?? false
                if !isDuplicateSplit {
                    exitCount += 1
                    lastExitPoint = nodePoint
                }
            }

            if currentNode == targetNode {
                return exitCount > 0 ? exitCount : nil
            }

            // Advance along the next roundabout edge leaving `currentNode`
            guard let nextRing = graph.edges(at: currentNode).first(where: { edge in
                isRoundaboutWay(graph.ways[edge.wayID]) && edge.startNode == currentNode
            }) else { break }
            currentNode = nextRing.endNode
        }
        return nil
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
