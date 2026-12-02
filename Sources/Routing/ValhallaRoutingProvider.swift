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
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        var trips = [decoded.trip]
        if let alternates = decoded.alternates {
            trips.append(contentsOf: alternates.map(\.trip))
        }
        return trips.compactMap { convert($0, mode: mode) }
    }

    private static func convert(_ trip: Trip, mode: RouteMode) -> LegOption? {
        guard let leg = trip.legs.first else { return nil }
        let points = PolylineCodec.decode(leg.shape, precision: 6)
        guard points.count >= 2 else { return nil }

        let steps: [RouteManeuver] = leg.maneuvers.map { maneuver in
            let startIdx = max(0, min(points.count - 1, maneuver.beginShapeIndex))
            let endIdx = max(startIdx, min(points.count - 1, maneuver.endShapeIndex))
            let stepGeometry: [GeoPoint] = startIdx < endIdx
                ? Array(points[startIdx...endIdx])
                : [points[startIdx]]
            let signpost = maneuver.sign.map { sign in
                RouteSignpost(
                    exitNumber: sign.exitNumberElements?.first?.text,
                    branchNames: sign.exitBranchElements?.map(\.text) ?? [],
                    towardNames: sign.exitTowardElements?.map(\.text) ?? [],
                    roadNumbers: sign.exitNameElements?.map(\.text) ?? []
                )
            }
            let roadName = maneuver.streetNames?.first ?? maneuver.beginStreetNames?.first
            let roadRef = signpost?.roadNumbers.first
            return RouteManeuver(
                instruction: maneuver.instruction,
                notice: nil,
                distance: max(0, maneuver.length * 1_000),
                geometry: stepGeometry,
                lanes: nil,
                source: .valhalla,
                structuredKind: mapManeuverType(maneuver.type),
                maneuverPoint: points[startIdx],
                shapeIndex: startIdx,
                exitNumber: maneuver.roundaboutExitCount,
                roadName: roadName,
                roadRef: roadRef,
                signpost: signpost,
                duration: maneuver.time
            )
        }

        let summaryName = leg.maneuvers.compactMap { $0.streetNames?.first }.first(where: { !$0.isEmpty }) ?? ""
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
        case 17: return .straight
        case 18, 19: return .rampOn
        case 20, 21: return .exit
        case 22: return .straight
        case 23: return .keepRight
        case 24: return .keepLeft
        case 25: return .merge
        case 26: return .roundaboutEnter
        case 27: return .roundaboutExit
        case 28, 29: return .ferry
        default: return .straight
        }
    }

    private struct Response: Decodable {
        let trip: Trip
        let alternates: [Alternate]?
    }

    private struct Alternate: Decodable {
        let trip: Trip
    }

    private struct Trip: Decodable {
        let legs: [Leg]
        let summary: Summary
    }

    private struct Summary: Decodable {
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

    private struct Leg: Decodable {
        let shape: String
        let maneuvers: [Maneuver]
    }

    private struct Maneuver: Decodable {
        let type: Int
        let instruction: String
        let streetNames: [String]?
        let beginStreetNames: [String]?
        let time: Double
        let length: Double
        let beginShapeIndex: Int
        let endShapeIndex: Int
        let roundaboutExitCount: Int?
        let sign: Sign?

        private enum CodingKeys: String, CodingKey {
            case type, instruction, time, length, sign
            case streetNames = "street_names"
            case beginStreetNames = "begin_street_names"
            case beginShapeIndex = "begin_shape_index"
            case endShapeIndex = "end_shape_index"
            case roundaboutExitCount = "roundabout_exit_count"
        }
    }

    private struct Sign: Decodable {
        struct Element: Decodable { let text: String }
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
}
