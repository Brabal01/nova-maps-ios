import Foundation
import OSLog

@MainActor
final class ValhallaRoutingProvider: RoutingProvider {
    private let endpoint: URL
    private let session: URLSession
    private var cache: [CacheKey: (timestamp: Date, options: [LegOption])] = [:]
    private let cacheTTL: TimeInterval = 45

    private struct CacheKey: Hashable {
        let startLat: Int
        let startLon: Int
        let endLat: Int
        let endLon: Int
        let mode: RouteMode
        let avoidHighways: Bool
        let avoidTolls: Bool
        let avoidFerries: Bool
        let wantsAlternatives: Bool
        let headingBucket: Int?
        let language: String
    }

    init(endpoint: URL = URL(string: "https://valhalla1.openstreetmap.de/route")!, session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    func options(for leg: LegRequest) async throws -> [LegOption] {
        guard let costing = Self.costing(for: leg.mode) else { throw RoutingIssue.unsupportedMode }
        let language = Self.preferredLanguage()
        let key = CacheKey(
            startLat: Int((leg.start.latitude * 10_000).rounded()),
            startLon: Int((leg.start.longitude * 10_000).rounded()),
            endLat: Int((leg.end.latitude * 10_000).rounded()),
            endLon: Int((leg.end.longitude * 10_000).rounded()),
            mode: leg.mode,
            avoidHighways: leg.preferences.avoidHighways,
            avoidTolls: leg.preferences.avoidTolls,
            avoidFerries: leg.preferences.avoidFerries,
            wantsAlternatives: leg.wantsAlternatives,
            headingBucket: leg.heading.map { Int(($0 / 15).rounded()) },
            language: language
        )
        if let cached = cache[key], Date().timeIntervalSince(cached.timestamp) <= cacheTTL {
            return cached.options
        }

        let body = try Self.makeRequestBody(for: leg, costing: costing, language: language)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("NovaMaps-iOS/1.4 (routing)", forHTTPHeaderField: "User-Agent")

        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 { throw RoutingIssue.throttled }
                if !(200...299).contains(http.statusCode) {
                    throw http.statusCode == 400 ? RoutingIssue.noRoute : RoutingIssue.unavailable
                }
            }
            let parsed = try Self.decode(data, mode: leg.mode)
            guard !parsed.isEmpty else { throw RoutingIssue.noRoute }
            cache[key] = (Date(), parsed)
            if cache.count > 40 { cache.removeAll() }
            return parsed
        } catch is CancellationError {
            throw CancellationError()
        } catch let issue as RoutingIssue {
            throw issue
        } catch {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && [
                NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost
            ].contains(ns.code) { throw RoutingIssue.offline }
            Diagnostics.map.error("Valhalla routing failed, code \(ns.code, privacy: .public)")
            throw RoutingIssue.unavailable
        }
    }

    static func costing(for mode: RouteMode) -> String? {
        switch mode {
        case .driving: "auto"
        case .walking: "pedestrian"
        case .cycling: "bicycle"
        case .transit: nil
        }
    }

    static func preferredLanguage() -> String {
        let code = Bundle.main.preferredLocalizations.first ?? Locale.current.language.languageCode?.identifier ?? "en"
        return code.hasPrefix("cs") ? "cs-CZ" : "en-US"
    }

    static func makeRequestBody(for leg: LegRequest, costing: String, language: String) throws -> Data {
        var origin: [String: Any] = ["lat": leg.start.latitude, "lon": leg.start.longitude]
        if let heading = leg.heading, heading.isFinite, (0..<360).contains(heading) {
            origin["heading"] = Int(heading.rounded())
            origin["heading_tolerance"] = 45
        }
        let destination: [String: Any] = ["lat": leg.end.latitude, "lon": leg.end.longitude]
        var payload: [String: Any] = [
            "locations": [origin, destination],
            "costing": costing,
            "directions_options": [
                "units": "kilometers",
                "language": language
            ]
        ]
        // `turn_lanes` is a top-level route option (not a directions_options member). The
        // response is deployment-dependent; a missing lanes array is not an error.
        if leg.mode == .driving { payload["turn_lanes"] = true }
        if leg.wantsAlternatives {
            payload["alternates"] = 2
        }
        var costingOptions: [String: Any] = [:]
        if leg.mode == .driving {
            if leg.preferences.avoidHighways { costingOptions["use_highways"] = 0.0 }
            if leg.preferences.avoidTolls { costingOptions["use_tolls"] = 0.0 }
            if leg.preferences.avoidFerries { costingOptions["use_ferry"] = 0.0 }
        } else if leg.preferences.avoidFerries {
            costingOptions["use_ferry"] = 0.0
        }
        if !costingOptions.isEmpty {
            payload["costing_options"] = [costing: costingOptions]
        }
        return try JSONSerialization.data(withJSONObject: payload)
    }

    static func decode(_ data: Data, mode: RouteMode) throws -> [LegOption] {
        let decoded = try JSONDecoder().decode(ValhallaResponse.self, from: data)
        var trips = [decoded.trip]
        if let alternates = decoded.alternates {
            trips.append(contentsOf: alternates.map(\.trip))
        }
        return trips.compactMap { convert($0, mode: mode) }
    }

    private static func convert(_ trip: ValhallaTrip, mode: RouteMode) -> LegOption? {
        guard let leg = trip.legs.first else { return nil }
        let points = PolylineCodec.decode(leg.shape, precision: 6)
        guard points.count >= 2 else { return nil }

        let steps: [RouteManeuver] = leg.maneuvers.map { maneuver in
            let startIdx = max(0, min(points.count - 1, maneuver.beginShapeIndex))
            let endIdx = max(startIdx, min(points.count - 1, maneuver.endShapeIndex))
            let stepGeometry: [GeoPoint] = startIdx < endIdx
                ? Array(points[startIdx...endIdx])
                : [points[startIdx]]
            let providerExitNumbers = Set((maneuver.sign?.exitNumberElements ?? [])
                .map(\.text)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty })
            let context = RoadReferenceParser.Context(
                maneuverType: maneuver.type,
                isHighway: maneuver.highway == true,
                instruction: maneuver.instruction,
                exitNumbers: providerExitNumbers
            )
            let currentRoad = RoadReferenceParser.splitStreetNames(
                maneuver.streetNames ?? [], context: context
            )
            let approachRoad = RoadReferenceParser.splitStreetNames(
                maneuver.beginStreetNames ?? [], context: context
            )
            let signpost = maneuver.sign.map { sign in
                let exitNumbers = (sign.exitNumberElements ?? [])
                    .map(\.text)
                    .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                let branchTexts = (sign.exitBranchElements ?? [])
                    .map(\.text)
                    .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                let branchReferences = branchTexts.compactMap { text in
                    RoadReferenceParser.parse(text, context: context)
                }
                let branchNames = branchTexts.filter { text in
                    !branchReferences.contains { RoadLabel.areEquivalent($0.raw, text) }
                }
                return RouteSignpost(
                    exitNumber: exitNumbers.first,
                    branchNames: branchNames,
                    towardNames: (sign.exitTowardElements ?? []).map(\.text),
                    roadNumbers: branchReferences.map(\.display),
                    interchangeNames: (sign.exitNameElements ?? []).map(\.text),
                    exitNumbers: exitNumbers,
                    roadReferences: branchReferences,
                    source: .valhalla
                )
            }
            return RouteManeuver(
                instruction: maneuver.instruction,
                notice: nil,
                distance: max(0, maneuver.length * 1_000),
                geometry: stepGeometry,
                lanes: parseLanes(maneuver.lanes),
                source: .valhalla,
                structuredKind: mapManeuverType(maneuver.type),
                maneuverPoint: points[startIdx],
                shapeIndex: startIdx,
                exitNumber: maneuver.roundaboutExitCount,
                roadName: currentRoad.names.first,
                roadRef: currentRoad.references.first?.display,
                signpost: signpost,
                duration: maneuver.time,
                roadAliases: currentRoad.aliases,
                roadReferences: currentRoad.references,
                beginRoadName: approachRoad.names.first,
                beginRoadRef: approachRoad.references.first?.display,
                beginRoadReference: approachRoad.references.first,
                isHighway: maneuver.highway,
                isToll: maneuver.toll
            )
        }

        let summaryName = leg.maneuvers.compactMap { maneuver -> String? in
            let split = RoadReferenceParser.splitStreetNames(
                maneuver.streetNames ?? [],
                context: RoadReferenceParser.Context(
                    maneuverType: maneuver.type,
                    isHighway: maneuver.highway == true,
                    instruction: maneuver.instruction
                )
            )
            return split.names.first ?? split.references.first?.display
        }.first(where: { !$0.isEmpty }) ?? ""
        return LegOption(
            name: summaryName,
            distance: max(0, trip.summary.length * 1_000),
            duration: max(0, trip.summary.time),
            geometry: points,
            steps: steps,
            notices: [],
            tolls: mode == .driving ? (trip.summary.hasToll.map(RouteFact.init(appleValue:)) ?? .unavailable) : .unavailable,
            highways: mode == .driving ? (trip.summary.hasHighway.map(RouteFact.init(appleValue:)) ?? .unavailable) : .unavailable,
            providerMetadata: RouteProviderMetadata(
                provider: .valhalla,
                fallbackFrom: nil,
                dataQuality: .structured,
                attribution: RoutingProviderKind.valhalla.attribution
            )
        )
    }

    /// Decodes the documented Valhalla lane bitmasks. `directions` is layout/permitted
    /// movement, `valid` is a provider recommendation and `active` is the provider-preferred
    /// lane. Directions alone never become a recommendation.
    static func parseLanes(_ raw: [ValhallaLane]?) -> LaneGuidance? {
        guard let raw, !raw.isEmpty else { return nil }
        let parsed: [LaneGuidance.Lane] = raw.map { item in
            var allowed = directions(from: item.directions)
            let preferred = directions(from: item.active)
            let valid = directions(from: item.valid)
            if allowed.isEmpty {
                allowed = unique(preferred + valid)
            }
            if allowed.isEmpty { allowed = [.unknown] }

            let preferredSet = Set(preferred)
            let validSet = Set(valid)
            let hasPreferred = !preferred.isEmpty
            let hasValid = !valid.isEmpty
            let evidence = allowed.map { direction -> LaneGuidance.DirectionEvidence in
                if direction == .unknown { return .init(direction, .unknown) }
                if hasPreferred && preferredSet.contains(direction) {
                    return .init(direction, .preferred)
                }
                if hasValid && validSet.contains(direction) {
                    return .init(direction, .recommended)
                }
                return .init(direction, .compatible)
            }
            return LaneGuidance.Lane(
                allowed: allowed,
                recommended: hasPreferred || hasValid,
                isPreferred: hasPreferred,
                evidenceByDirection: evidence
            )
        }
        guard !parsed.isEmpty else { return nil }
        return LaneGuidance(
            lanesInTravelOrder: parsed,
            approachBearingDegrees: nil,
            appliesBeforeMeters: 350,
            source: "Valhalla",
            confidence: 0.95,
            sourceKind: .valhalla
        )
    }

    private static func unique(_ values: [LaneGuidance.Direction]) -> [LaneGuidance.Direction] {
        var result: [LaneGuidance.Direction] = []
        for value in values where !result.contains(value) {
            result.append(value)
        }
        return result
    }

    private static func directions(from mask: Int?) -> [LaneGuidance.Direction] {
        guard let mask, mask > 0 else { return [] }
        let mapping: [(Int, LaneGuidance.Direction)] = [
            (2, .straight), (4, .sharpLeft), (8, .left), (16, .slightLeft),
            (32, .slightRight), (64, .right), (128, .sharpRight), (256, .uTurn),
            (512, .mergeLeft), (1024, .mergeRight), (1, .unknown)
        ]
        return mapping.compactMap { (bit, direction) in
            mask & bit != 0 ? direction : nil
        }
    }

    static func mapManeuverType(_ type: Int) -> StructuredManeuverKind {
        switch type {
        case 1, 2, 3: return .depart
        case 4, 5, 6: return .destination
        case 7, 8: return .straight
        case 9: return .slightRight
        case 10: return .right
        case 11: return .sharpRight
        case 12, 13: return .uTurn
        case 14: return .sharpLeft
        case 15: return .left
        case 16: return .slightLeft
        case 17: return .rampStraight
        case 18, 19: return .rampOn
        case 20, 21: return .exit
        case 22: return .straight
        case 23: return .keepRight
        case 24: return .keepLeft
        case 25: return .merge
        case 26: return .roundaboutEnter
        case 27: return .roundaboutExit
        case 28, 29: return .ferry
        case 37, 38: return .merge
        default: return .unknown
        }
    }
}

private struct ValhallaResponse: Decodable {
    let trip: ValhallaTrip
    let alternates: [ValhallaAlternate]?
}

private struct ValhallaAlternate: Decodable {
    let trip: ValhallaTrip
}

private struct ValhallaTrip: Decodable {
    let legs: [ValhallaLeg]
    let summary: ValhallaSummary
}

private struct ValhallaSummary: Decodable {
    let length: Double
    let time: Double
    let hasToll: Bool?
    let hasHighway: Bool?

    private enum CodingKeys: String, CodingKey {
        case length, time
        case hasToll = "has_toll"
        case hasHighway = "has_highway"
    }
}

private struct ValhallaLeg: Decodable {
    let shape: String
    let maneuvers: [ValhallaManeuver]
}

private struct ValhallaManeuver: Decodable {
    let type: Int
    let instruction: String
    let streetNames: [String]?
    let beginStreetNames: [String]?
    let time: Double
    let length: Double
    let beginShapeIndex: Int
    let endShapeIndex: Int
    let roundaboutExitCount: Int?
    let highway: Bool?
    let toll: Bool?
    let sign: ValhallaSign?
    let lanes: [ValhallaLane]?

    private enum CodingKeys: String, CodingKey {
        case type, instruction, time, length, sign, highway, toll, lanes
        case streetNames = "street_names"
        case beginStreetNames = "begin_street_names"
        case beginShapeIndex = "begin_shape_index"
        case endShapeIndex = "end_shape_index"
        case roundaboutExitCount = "roundabout_exit_count"
    }
}

struct ValhallaLane: Decodable, Equatable {
    let directions: Int?
    let valid: Int?
    let active: Int?

    init(directions: Int?, valid: Int? = nil, active: Int? = nil) {
        self.directions = directions
        self.valid = valid
        self.active = active
    }
}

private struct ValhallaSign: Decodable {
    struct Element: Decodable {
        let text: String
        let consecutiveCount: Int?

        private enum CodingKeys: String, CodingKey {
            case text
            case consecutiveCount = "consecutive_count"
        }
    }
    let exitNumberElements: [Element]?
    let exitBranchElements: [Element]?
    let exitTowardElements: [Element]?
    let exitNameElements: [Element]?

    private enum CodingKeys: String, CodingKey {
        case exitNumberElements = "exit_number_elements"
        case exitBranchElements = "exit_branch_elements"
        case exitTowardElements = "exit_toward_elements"
        case exitNameElements = "exit_name_elements"
    }
}
