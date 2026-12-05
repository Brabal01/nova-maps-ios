import Foundation
import OSLog

@MainActor
final class OSRMRoutingProvider: RoutingProvider {
    private let baseURL: URL
    private let session: URLSession
    private var cache: [CacheKey: (timestamp: Date, options: [LegOption])] = [:]
    private let cacheTTL: TimeInterval = 45

    private struct CacheKey: Hashable {
        let startLat: Int
        let startLon: Int
        let endLat: Int
        let endLon: Int
        let mode: RouteMode
        let wantsAlternatives: Bool
        let headingBucket: Int?
    }

    init(baseURL: URL = URL(string: "https://router.project-osrm.org/route/v1")!, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func options(for leg: LegRequest) async throws -> [LegOption] {
        guard let profile = Self.profile(for: leg.mode) else { throw RoutingIssue.unsupportedMode }
        let key = CacheKey(
            startLat: Int((leg.start.latitude * 10_000).rounded()),
            startLon: Int((leg.start.longitude * 10_000).rounded()),
            endLat: Int((leg.end.latitude * 10_000).rounded()),
            endLon: Int((leg.end.longitude * 10_000).rounded()),
            mode: leg.mode,
            wantsAlternatives: leg.wantsAlternatives,
            headingBucket: leg.heading.map { Int(($0 / 15).rounded()) }
        )
        if let cached = cache[key], Date().timeIntervalSince(cached.timestamp) <= cacheTTL {
            return cached.options
        }

        let url = try Self.makeURL(baseURL: baseURL, profile: profile, leg: leg)
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("NovaMaps-iOS/1.4 (routing)", forHTTPHeaderField: "User-Agent")

        do {
            try Task.checkCancellation()
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 { throw RoutingIssue.throttled }
                if !(200...299).contains(http.statusCode) { throw RoutingIssue.unavailable }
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
            Diagnostics.map.error("OSRM routing failed, code \(ns.code, privacy: .public)")
            throw RoutingIssue.unavailable
        }
    }

    static func profile(for mode: RouteMode) -> String? {
        // The configured deployment serves a driving graph regardless of the path profile.
        RoutingProviderKind.osrm.capabilities.supportedModes.contains(mode) ? "driving" : nil
    }

    static func makeURL(baseURL: URL, profile: String, leg: LegRequest) throws -> URL {
        let coords = "\(leg.start.longitude),\(leg.start.latitude);\(leg.end.longitude),\(leg.end.latitude)"
        let pathURL = baseURL.appendingPathComponent(profile).appendingPathComponent(coords)
        guard var components = URLComponents(url: pathURL, resolvingAgainstBaseURL: false) else {
            throw RoutingIssue.unavailable
        }
        var items = [
            URLQueryItem(name: "overview", value: "full"),
            URLQueryItem(name: "geometries", value: "polyline6"),
            URLQueryItem(name: "steps", value: "true"),
            URLQueryItem(name: "alternatives", value: leg.wantsAlternatives ? "true" : "false")
        ]
        if let heading = leg.heading, heading.isFinite, (0..<360).contains(heading) {
            items.append(URLQueryItem(name: "bearings", value: "\(Int(heading.rounded())),45;"))
        }
        components.queryItems = items
        guard let url = components.url else { throw RoutingIssue.unavailable }
        return url
    }

    static func decode(_ data: Data, mode: RouteMode) throws -> [LegOption] {
        let decoded = try JSONDecoder().decode(OSRMResponse.self, from: data)
        guard decoded.code.lowercased() == "ok" else { throw RoutingIssue.noRoute }
        return decoded.routes.compactMap { convert($0, mode: mode) }
    }

    private static func convert(_ route: OSRMRoute, mode: RouteMode) -> LegOption? {
        guard let leg = route.legs.first else { return nil }
        let points = PolylineCodec.decode(route.geometry, precision: 6)
        guard points.count >= 2 else { return nil }

        let steps: [RouteManeuver] = leg.steps.map { step in
            let stepPoints = PolylineCodec.decode(step.geometry, precision: 6)
            let maneuverLocation: GeoPoint? = step.maneuver.location.count >= 2
                ? GeoPoint(latitude: step.maneuver.location[1], longitude: step.maneuver.location[0])
                : stepPoints.first
            let kind = mapKind(type: step.maneuver.type, modifier: step.maneuver.modifier)
            let roadName = step.name.isEmpty ? nil : step.name
            let roadRef = step.ref?.isEmpty == false ? step.ref : nil
            let instruction = formatInstruction(kind: kind, roadName: roadName, exitNumber: step.maneuver.exit)
            let lanes = parseLanes(from: step.intersections, maneuver: step.maneuver)
            let signpost = parseSignpost(destinations: step.destinations, ref: roadRef, exits: step.exits)
            return RouteManeuver(
                instruction: instruction,
                notice: nil,
                distance: max(0, step.distance),
                geometry: stepPoints.isEmpty ? (maneuverLocation.map { [$0] } ?? []) : stepPoints,
                lanes: lanes,
                source: .osrm,
                structuredKind: kind,
                maneuverPoint: maneuverLocation,
                shapeIndex: nil,
                exitNumber: step.maneuver.exit,
                roadName: roadName,
                roadRef: roadRef,
                signpost: signpost,
                duration: step.duration
            )
        }

        let title = (leg.summary.flatMap { $0.isEmpty ? nil : $0 }) ?? (steps.compactMap(\.roadName).first ?? "")
        return LegOption(
            name: title,
            distance: max(0, route.distance),
            duration: max(0, route.duration),
            geometry: points,
            steps: steps,
            notices: [],
            tolls: .unavailable,
            highways: .unavailable,
            providerMetadata: RouteProviderMetadata(
                provider: .osrm,
                fallbackFrom: nil,
                dataQuality: .structured,
                attribution: RoutingProviderKind.osrm.attribution
            )
        )
    }

    private static func mapKind(type: String, modifier: String?) -> StructuredManeuverKind {
        switch type {
        case "depart": return .depart
        case "arrive": return .destination
        case "roundabout", "rotary", "roundabout turn": return .roundaboutEnter
        case "exit roundabout", "exit rotary": return .roundaboutExit
        case "merge": return .merge
        case "on ramp": return .rampOn
        case "off ramp": return .exit
        case "fork":
            if modifier?.contains("left") == true { return .keepLeft }
            if modifier?.contains("right") == true { return .keepRight }
            return .straight
        case "end of road", "turn", "new name", "continue":
            switch modifier {
            case "left": return .left
            case "right": return .right
            case "slight left": return .slightLeft
            case "slight right": return .slightRight
            case "sharp left": return .sharpLeft
            case "sharp right": return .sharpRight
            case "uturn": return .uTurn
            default: return .straight
            }
        default:
            return .straight
        }
    }

    private static func formatInstruction(kind: StructuredManeuverKind, roadName: String?, exitNumber: Int?) -> String {
        let base: String
        switch kind {
        case .unknown: base = String(localized: "Continue")
        case .depart: base = String(localized: "Head out")
        case .straight: base = String(localized: "Continue straight")
        case .left: base = String(localized: "Turn left")
        case .right: base = String(localized: "Turn right")
        case .slightLeft: base = String(localized: "Bear left")
        case .slightRight: base = String(localized: "Bear right")
        case .sharpLeft: base = String(localized: "Turn sharp left")
        case .sharpRight: base = String(localized: "Turn sharp right")
        case .keepLeft: base = String(localized: "Keep left")
        case .keepRight: base = String(localized: "Keep right")
        case .merge: base = String(localized: "Merge")
        case .rampStraight, .rampOn: base = String(localized: "Take the ramp")
        case .rampOff, .exit: base = String(localized: "Take the exit")
        case .uTurn: base = String(localized: "Make a U-turn")
        case .roundaboutEnter, .roundaboutExit:
            if let exitNumber, exitNumber > 0 {
                base = String(localized: "At the roundabout, take exit \(exitNumber)")
            } else {
                base = String(localized: "Enter the roundabout")
            }
        case .ferry: base = String(localized: "Board the ferry")
        case .waypoint: base = String(localized: "You reached a stop.")
        case .destination: base = String(localized: "You have arrived.")
        }
        guard let roadName, !roadName.isEmpty, kind != .destination, kind != .waypoint else { return base }
        return "\(base) — \(roadName)"
    }

    private static func parseLanes(from intersections: [OSRMIntersection]?, maneuver: OSRMManeuver) -> LaneGuidance? {
        guard let lanes = intersections?.first?.lanes, !lanes.isEmpty else { return nil }
        let movement = maneuver.modifier.map(mapLaneDirection)
        let parsed: [LaneGuidance.Lane] = lanes.map { lane in
            let directions = lane.indications.isEmpty ? [.unknown] : lane.indications.map(mapLaneDirection)
            let recommended = lane.valid == true
            let evidence = directions.map { direction -> LaneGuidance.DirectionEvidence in
                guard direction != .unknown else { return .init(direction, .unknown) }
                let matchesManeuver = movement == direction
                return .init(direction, recommended && (directions.count == 1 || matchesManeuver)
                             ? .recommended : .compatible)
            }
            return LaneGuidance.Lane(
                allowed: directions,
                recommended: recommended,
                evidenceByDirection: evidence
            )
        }
        guard !parsed.isEmpty else { return nil }
        return LaneGuidance(
            lanesInTravelOrder: parsed,
            approachBearingDegrees: maneuver.bearingBefore,
            appliesBeforeMeters: 250,
            source: "OSRM",
            confidence: 0.9,
            sourceKind: .osrm
        )
    }

    private static func mapLaneDirection(_ indication: String) -> LaneGuidance.Direction {
        switch indication {
        case "left": return .left
        case "sharp left": return .sharpLeft
        case "slight left": return .slightLeft
        case "straight": return .straight
        // `none` means no dedicated indication is mapped. It is not a straight arrow.
        case "none": return .unknown
        case "slight right": return .slightRight
        case "right": return .right
        case "sharp right": return .sharpRight
        case "uturn": return .uTurn
        default: return .unknown
        }
    }

    private static func parseSignpost(destinations: String?, ref: String?, exits: String?) -> RouteSignpost? {
        let toward = destinations?.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } ?? []
        let roads = ref?.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } ?? []
        let exitNumber = exits?.isEmpty == false ? exits : nil
        guard exitNumber != nil || !toward.isEmpty || !roads.isEmpty else { return nil }
        return RouteSignpost(exitNumber: exitNumber, branchNames: [], towardNames: toward,
                             roadNumbers: roads, source: .osrm)
    }
}

private struct OSRMResponse: Decodable {
    let code: String
    let routes: [OSRMRoute]
}

private struct OSRMRoute: Decodable {
    let geometry: String
    let distance: Double
    let duration: Double
    let legs: [OSRMLeg]
}

private struct OSRMLeg: Decodable {
    let summary: String?
    let steps: [OSRMStep]
}

private struct OSRMStep: Decodable {
    let geometry: String
    let distance: Double
    let duration: Double
    let name: String
    let ref: String?
    let destinations: String?
    let exits: String?
    let maneuver: OSRMManeuver
    let intersections: [OSRMIntersection]?
}

private struct OSRMManeuver: Decodable {
    let type: String
    let modifier: String?
    let location: [Double]
    let bearingBefore: Double?
    let bearingAfter: Double?
    let exit: Int?

    private enum CodingKeys: String, CodingKey {
        case type, modifier, location, exit
        case bearingBefore = "bearing_before"
        case bearingAfter = "bearing_after"
    }
}

private struct OSRMIntersection: Decodable {
    let lanes: [OSRMLane]?
}

private struct OSRMLane: Decodable {
    let indications: [String]
    let valid: Bool?

    private enum CodingKeys: String, CodingKey {
        case indications, valid
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        indications = try container.decodeIfPresent([String].self, forKey: .indications) ?? []
        // OSRM deployments have emitted `valid` as both a boolean and a string. A missing or
        // malformed value must not fail the whole route; it means "no provider recommendation".
        if let value = try? container.decode(Bool.self, forKey: .valid) {
            valid = value
        } else if let value = try? container.decode(String.self, forKey: .valid) {
            switch value.lowercased() {
            case "true", "1", "yes": valid = true
            case "false", "0", "no": valid = false
            default: valid = nil
            }
        } else if let value = try? container.decode(Int.self, forKey: .valid) {
            valid = value == 1 ? true : (value == 0 ? false : nil)
        } else {
            valid = nil
        }
    }
}
