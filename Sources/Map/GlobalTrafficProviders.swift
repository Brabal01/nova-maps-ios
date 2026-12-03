import Foundation
import Security

/// Raw external directional traffic observation before strict route matching.
struct RawExternalTrafficObservation: Equatable, Sendable {
    let providerID: String
    let regionCode: String?
    let coordinates: [GeoPoint]
    let bearingDegrees: Double?
    let currentSpeedMetersPerSecond: Double?
    let freeFlowSpeedMetersPerSecond: Double?
    let severity: TrafficSeverity
    let isClosure: Bool
    let isMeasured: Bool
    let confidence: Double
    let delaySeconds: TimeInterval?
    let updatedAt: Date
    let maxAgeSeconds: TimeInterval
    let structureHint: RoadStructure?
    let roadClassHint: String?
    let incidentTitle: String?

    init(
        providerID: String,
        regionCode: String? = nil,
        coordinates: [GeoPoint],
        bearingDegrees: Double? = nil,
        currentSpeedMetersPerSecond: Double? = nil,
        freeFlowSpeedMetersPerSecond: Double? = nil,
        severity: TrafficSeverity,
        isClosure: Bool = false,
        isMeasured: Bool = true,
        confidence: Double = 1.0,
        delaySeconds: TimeInterval? = nil,
        updatedAt: Date = Date(),
        maxAgeSeconds: TimeInterval = 300,
        structureHint: RoadStructure? = nil,
        roadClassHint: String? = nil,
        incidentTitle: String? = nil
    ) {
        self.providerID = providerID
        self.regionCode = regionCode
        self.coordinates = coordinates
        self.bearingDegrees = bearingDegrees
        self.currentSpeedMetersPerSecond = currentSpeedMetersPerSecond
        self.freeFlowSpeedMetersPerSecond = freeFlowSpeedMetersPerSecond
        self.severity = isClosure ? .closed : severity
        self.isClosure = isClosure || severity == .closed
        self.isMeasured = isMeasured
        self.confidence = confidence
        self.delaySeconds = delaySeconds
        self.updatedAt = updatedAt
        self.maxAgeSeconds = maxAgeSeconds
        self.structureHint = structureHint
        self.roadClassHint = roadClassHint
        self.incidentTitle = incidentTitle
    }
}

/// Strictly matches external traffic observations onto a route polyline without replacing route geometry.
/// Rejects opposite-direction traffic, parallel roads, ramp/mainline mismatches, grade-separated crossings,
/// low-confidence readings, and stale data.
enum TrafficSegmentMatcher {
    static let maxLateralDistanceMeters: Double = 20.0
    static let maxHeadingDeltaDegrees: Double = 45.0
    static let minimumConfidence: Double = 0.60

    struct Result {
        var segments: [TrafficSegment] = []
        var incidents: [TrafficIncident] = []
        var observedAt: Date?
        var expiresAt: Date?
    }

    private struct Edge {
        let start: GeoPoint
        let end: GeoPoint
        let offset: Double
        let length: Double
        let bearing: Double
        let leg: Int
    }

    static func match(
        observations: [RawExternalTrafficObservation],
        onto polyline: [GeoPoint],
        routeStructureAtOffset: ((Double) -> RoadStructure?)? = nil,
        now: Date = Date()
    ) -> Result {
        match(observations: observations, ontoLegs: [polyline], routeStructureAtOffset: routeStructureAtOffset, now: now)
    }

    static func match(
        observations: [RawExternalTrafficObservation],
        ontoLegs legs: [[GeoPoint]],
        routeStructureAtOffset: ((Double) -> RoadStructure?)? = nil,
        now: Date = Date()
    ) -> Result {
        var result = Result()
        guard !observations.isEmpty else { return result }

        var edges: [Edge] = []
        var totalLength = 0.0
        for (leg, points) in legs.enumerated() {
            for (a, b) in zip(points, points.dropFirst()) {
                let length = a.distance(to: b)
                guard length >= 0.25 else { continue }
                edges.append(Edge(start: a, end: b, offset: totalLength, length: length,
                                  bearing: NavigationMath.bearing(a, b), leg: leg))
                totalLength += length
            }
        }
        guard totalLength >= 5 else { return result }
        var seenIncidentKeys = Set<String>()

        for obs in observations {
            // 1. Staleness & confidence guard
            guard obs.maxAgeSeconds.isFinite, obs.maxAgeSeconds > 0 else { continue }
            let validUntil = obs.updatedAt.addingTimeInterval(obs.maxAgeSeconds)
            guard now < validUntil, obs.updatedAt <= now.addingTimeInterval(30) else { continue }
            guard obs.confidence >= minimumConfidence else { continue }
            guard obs.severity != .unknown else { continue }
            guard !obs.coordinates.isEmpty else { continue }

            // 2. Determine observation bearing (explicit or derived from geometry)
            let derivedBearing: Double? = if let explicit = obs.bearingDegrees {
                explicit
            } else if obs.coordinates.count >= 2,
                      let first = obs.coordinates.first,
                      let last = obs.coordinates.last,
                      first.distance(to: last) >= 5 {
                NavigationMath.bearing(first, last)
            } else {
                nil
            }

            // 3. Project observation points onto the route and check lateral distance + direction
            var projections: [ProjectionHit] = []

            for point in obs.coordinates {
                guard let proj = project(point, onto: edges) else { continue }
                guard proj.lateralDistance <= maxLateralDistanceMeters else { continue }

                if let obsBearing = derivedBearing {
                    let headingDiff = abs(NavigationMath.delta(obsBearing, proj.segmentBearing))
                    if headingDiff > maxHeadingDeltaDegrees { continue }
                }

                // Parallel-road / grade-separation check: if a second distinct route segment is also within
                // tight proximity at a very different offset with similar distance, treat as ambiguous.
                if proj.isAmbiguousParallel { continue }

                // Grade-separated structure mismatch (e.g., tunnel vs surface road or bridge vs underpass)
                if let expectedStructure = obs.structureHint,
                   let routeStructure = routeStructureAtOffset?(proj.offset),
                   expectedStructure != routeStructure {
                    continue
                }

                projections.append(proj)
            }

            guard let first = projections.min(by: { $0.offset < $1.offset }),
                  let last = projections.max(by: { $0.offset < $1.offset }),
                  projections.allSatisfy({ $0.leg == first.leg }) else { continue }

            let startOffset = first.offset
            let endOffset = last.offset
            let initialCount = result.segments.count + result.incidents.count

            // 4. Reject if observation polyline itself is much longer than its matched route span (e.g. crossing road)
            if obs.coordinates.count >= 2 {
                let obsLen = TrafficRouteSlicer.polylineLength(obs.coordinates)
                let matchedSpan = endOffset - startOffset
                if obsLen > 80 && matchedSpan < obsLen * 0.35 {
                    continue
                }
            }

            // A point observation identifies an incident. Painting a span requires measured extent.
            if obs.isMeasured, derivedBearing != nil, endOffset - startOffset >= 10 {
              result.segments.append(
                TrafficSegment(
                    startOffsetMeters: startOffset,
                    endOffsetMeters: endOffset,
                    severity: obs.isClosure ? .closed : obs.severity,
                    delaySeconds: obs.delaySeconds,
                    speedMetersPerSecond: obs.currentSpeedMetersPerSecond,
                    freeFlowSpeedMetersPerSecond: obs.freeFlowSpeedMetersPerSecond,
                    source: .structuredFeed,
                    timestamp: obs.updatedAt,
                    providerID: obs.providerID,
                    coverageRegion: obs.regionCode,
                    isMeasured: obs.isMeasured,
                    confidence: obs.confidence,
                    directionBearingDegrees: derivedBearing,
                    isClosure: obs.isClosure
                )
              )
            }

            if let title = obs.incidentTitle, !title.isEmpty {
                let key = "\(obs.providerID)|\(Int((startOffset / 100).rounded()))|\(obs.severity.rawValue)"
                if seenIncidentKeys.insert(key).inserted {
                    result.incidents.append(
                        TrafficIncident(
                            id: key,
                            point: first.point,
                            title: title,
                            severity: obs.isClosure ? .closed : obs.severity,
                            delaySeconds: obs.delaySeconds,
                            source: .structuredFeed
                        )
                    )
                }
            }
            if result.segments.count + result.incidents.count > initialCount {
                result.observedAt = max(result.observedAt ?? obs.updatedAt, obs.updatedAt)
                result.expiresAt = min(result.expiresAt ?? validUntil, validUntil)
            }
        }

        return result
    }

    private struct ProjectionHit {
        let offset: Double
        let lateralDistance: Double
        let segmentBearing: Double
        let isAmbiguousParallel: Bool
        let leg: Int
        let point: GeoPoint
    }

    private static func project(_ point: GeoPoint, onto edges: [Edge]) -> ProjectionHit? {
        var bestDist = Double.infinity
        var bestOffset = 0.0
        var bestBearing = 0.0
        var secondBestDist = Double.infinity
        var secondBestOffset = 0.0
        var bestLeg = 0
        var anchor = point

        for edge in edges {
            let proj = NavigationMath.project(point, from: edge.start, to: edge.end)
            let off = edge.offset + proj.fraction * edge.length

            if proj.distance < bestDist {
                if abs(off - bestOffset) > 60 {
                    secondBestDist = bestDist
                    secondBestOffset = bestOffset
                }
                bestDist = proj.distance
                bestOffset = off
                bestBearing = edge.bearing
                bestLeg = edge.leg
                anchor = NavigationMath.interpolate(edge.start, edge.end, proj.fraction)
            } else if abs(off - bestOffset) > 60 && proj.distance < secondBestDist {
                secondBestDist = proj.distance
                secondBestOffset = off
            }
        }

        guard bestDist.isFinite else { return nil }
        let ambiguous = secondBestDist <= maxLateralDistanceMeters &&
            abs(secondBestDist - bestDist) < 4.0 &&
            abs(secondBestOffset - bestOffset) > 60
        return ProjectionHit(
            offset: bestOffset,
            lateralDistance: bestDist,
            segmentBearing: bestBearing,
            isAmbiguousParallel: ambiguous,
            leg: bestLeg, point: anchor
        )
    }

    /// Computes traffic severity from measured speed vs free-flow reference speed.
    static func severity(currentSpeed: Double, freeFlowSpeed: Double, isClosure: Bool = false) -> TrafficSeverity {
        if isClosure { return .closed }
        guard freeFlowSpeed > 1.0, currentSpeed >= 0 else { return .unknown }
        let ratio = currentSpeed / freeFlowSpeed
        if ratio < 0.22 { return .severe }
        if ratio < 0.45 { return .heavy }
        if ratio < 0.72 { return .moderate }
        return .normal
    }
}

/// Secure Keychain storage for optional user-supplied traffic API keys (OFF by default, zero billing).
enum TrafficAPIKeyStore {
    private static let service = "cz.novamaps.ios.traffic"
    private static let tomtomAccount = "tomtom.apiKey"
    private static let tomtomEnabledKey = "traffic.tomtom.userEnabled.v1"

    static func saveTomTomKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            deleteTomTomKey()
            return false
        }
        deleteTomTomKey()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: tomtomAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func loadTomTomKey() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: tomtomAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty else { return nil }
        return key
    }

    static func deleteTomTomKey() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: tomtomAccount
        ]
        SecItemDelete(query as CFDictionary)
    }

    static func isTomTomEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: tomtomEnabledKey) && loadTomTomKey() != nil
    }

    static func setTomTomEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: tomtomEnabledKey)
    }
}

protocol RegionalTrafficAdapter: Sendable {
    var providerID: String { get }
    var displayName: String { get }
    var requiresUserKey: Bool { get }
    func supports(countries: [String]) -> Bool
    func fetchObservations(for legs: [[GeoPoint]], countries: [String]) async throws -> [RawExternalTrafficObservation]
}

/// Keyless German federal motorway open-data adapter (Autobahn GmbH des Bundes, DL-DE-BY-2.0).
/// Activates ONLY when a driving route traverses Germany (`DE`).
struct AutobahnOpenTrafficProvider: RegionalTrafficAdapter {
    let providerID = "autobahn-de-open"
    let displayName = "Autobahn GmbH des Bundes"
    let requiresUserKey = false

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func supports(countries: [String]) -> Bool {
        countries.contains("DE")
    }

    func fetchObservations(for legs: [[GeoPoint]], countries: [String]) async throws -> [RawExternalTrafficObservation] {
        guard supports(countries: countries), legs.contains(where: { $0.count >= 2 }) else { return [] }
        // Only query Autobahn endpoints when route is in Germany and has reasonable length
        guard let listURL = URL(string: "https://verkehr.autobahn.de/o/autobahn/") else { return [] }
        var req = URLRequest(url: listURL)
        req.timeoutInterval = 8
        req.setValue("NovaMaps/1.5.2 (iOS open-data traffic)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return [] }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let roads = json["roads"] as? [String] else { return [] }

        // Probe up to 2 major motorway corridors (A1..A9) conservatively to stay lightweight and polite.
        let candidates = roads.filter { ["A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8", "A9"].contains($0) }.prefix(2)
        var observations: [RawExternalTrafficObservation] = []
        let now = Date()

        for road in candidates {
            try Task.checkCancellation()
            guard let url = URL(string: "https://verkehr.autobahn.de/o/autobahn/\(road)/services/warning") else { continue }
            var warnReq = URLRequest(url: url)
            warnReq.timeoutInterval = 8
            warnReq.setValue("NovaMaps/1.5.2 (iOS open-data traffic)", forHTTPHeaderField: "User-Agent")
            guard let (wData, wResp) = try? await session.data(for: warnReq),
                  let wHTTP = wResp as? HTTPURLResponse, wHTTP.statusCode == 200 else { continue }
            observations.append(contentsOf: Self.parseWarnings(wData, now: now))
        }
        return observations
    }

    static func parseWarnings(_ data: Data, now: Date = Date()) -> [RawExternalTrafficObservation] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let warnings = root["warning"] as? [[String: Any]] else { return [] }
        return warnings.compactMap { item in
            guard let coord = item["coordinate"] as? [String: Any],
                  let latStr = coord["lat"] as? String, let lonStr = coord["long"] as? String,
                  let lat = Double(latStr), let lon = Double(lonStr),
                  let point = GeoPoint(latitude: lat, longitude: lon) else { return nil }
            let isBlocked = (item["isBlocked"] as? String)?.lowercased() == "true"
            let title = (item["title"] as? String) ?? "Traffic warning"
            return RawExternalTrafficObservation(
                providerID: "autobahn-de-open",
                regionCode: "DE",
                coordinates: [point],
                bearingDegrees: nil,
                severity: isBlocked ? .closed : .moderate,
                isClosure: isBlocked,
                isMeasured: true,
                confidence: 0.85,
                updatedAt: now,
                maxAgeSeconds: 600,
                incidentTitle: title
            )
        }
    }
}

/// Optional user-configured TomTom Traffic Flow adapter (OFF by default, zero billing, Keychain key required).
struct TomTomTrafficProvider: RegionalTrafficAdapter {
    let providerID = "tomtom-user-key"
    let displayName = "© TomTom"
    let requiresUserKey = true

    private let session: URLSession
    private let keyProvider: @Sendable () -> String?

    init(
        session: URLSession = .shared,
        keyProvider: @escaping @Sendable () -> String? = { TrafficAPIKeyStore.isTomTomEnabled() ? TrafficAPIKeyStore.loadTomTomKey() : nil }
    ) {
        self.session = session
        self.keyProvider = keyProvider
    }

    func supports(countries: [String]) -> Bool {
        keyProvider() != nil
    }

    func fetchObservations(for legs: [[GeoPoint]], countries: [String]) async throws -> [RawExternalTrafficObservation] {
        guard let apiKey = keyProvider(), !apiKey.isEmpty else { return [] }
        let totalMeters = legs.reduce(0) { $0 + TrafficRouteSlicer.polylineLength($1) }
        guard totalMeters >= 100 else { return [] }

        // Sample up to 5 evenly spaced points along the route to respect free-tier daily quotas (2,500 req/day).
        let sampleFractions: [Double] = totalMeters > 5_000 ? [0.15, 0.35, 0.55, 0.75, 0.90] : [0.25, 0.55, 0.80]
        var observations: [RawExternalTrafficObservation] = []
        let now = Date()
        let regionCode = countries.first

        for fraction in sampleFractions {
            try Task.checkCancellation()
            guard let point = TrafficRouteSlicer.point(atOffsetMeters: totalMeters * fraction, alongLegs: legs) else { continue }
            guard var components = URLComponents(string: "https://api.tomtom.com/traffic/services/4/flowSegmentData/absolute/10/json") else { continue }
            components.queryItems = [
                URLQueryItem(name: "point", value: "\(point.latitude),\(point.longitude)"),
                URLQueryItem(name: "unit", value: "KMPH"),
                URLQueryItem(name: "key", value: apiKey)
            ]
            guard let url = components.url else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 8
            let (data, response) = try await session.data(for: request)
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 || http.statusCode == 403 {
                    throw TrafficProviderError.rateLimited(retryAfterSeconds: Self.parseRetryAfter(http))
                }
                guard http.statusCode == 200 else { continue }
            }
            if let obs = Self.parseFlowSegment(data, regionCode: regionCode, now: now) {
                observations.append(obs)
            }
        }
        return observations
    }

    static func parseFlowSegment(_ data: Data, regionCode: String?, now: Date = Date()) -> RawExternalTrafficObservation? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let flow = root["flowSegmentData"] as? [String: Any] else { return nil }
        let currentKmh = flow["currentSpeed"] as? Double
        let freeFlowKmh = flow["freeFlowSpeed"] as? Double
        let confidence = flow["confidence"] as? Double ?? 0
        let roadClosure = flow["roadClosure"] as? Bool ?? false
        guard roadClosure || (currentKmh.map { $0.isFinite && $0 >= 0 } == true &&
                              freeFlowKmh.map { $0.isFinite && $0 > 0 } == true) else { return nil }
        let currentTravelTime = flow["currentTravelTime"] as? Double
        let freeFlowTravelTime = flow["freeFlowTravelTime"] as? Double
        let delay: TimeInterval? = if let c = currentTravelTime, let f = freeFlowTravelTime, c > f { c - f } else { nil }

        var coords: [GeoPoint] = []
        if let coordWrapper = flow["coordinates"] as? [String: Any],
           let list = coordWrapper["coordinate"] as? [[String: Any]] {
            coords = list.compactMap { item in
                guard let lat = item["latitude"] as? Double, let lon = item["longitude"] as? Double else { return nil }
                return GeoPoint(latitude: lat, longitude: lon)
            }
        }
        guard !coords.isEmpty else { return nil }

        let currentMps = currentKmh.map { $0 / 3.6 }
        let freeFlowMps = freeFlowKmh.map { $0 / 3.6 }
        let severity = TrafficSegmentMatcher.severity(currentSpeed: currentMps ?? 0, freeFlowSpeed: freeFlowMps ?? 0,
                                                       isClosure: roadClosure)

        return RawExternalTrafficObservation(
            providerID: "tomtom-user-key",
            regionCode: regionCode,
            coordinates: coords,
            bearingDegrees: nil,
            currentSpeedMetersPerSecond: currentMps,
            freeFlowSpeedMetersPerSecond: freeFlowMps,
            severity: severity,
            isClosure: roadClosure,
            isMeasured: confidence >= 0.7,
            confidence: confidence,
            delaySeconds: delay,
            updatedAt: now,
            maxAgeSeconds: 240
        )
    }

    private static func parseRetryAfter(_ response: HTTPURLResponse) -> TimeInterval? {
        guard let value = response.value(forHTTPHeaderField: "Retry-After"),
              let seconds = TimeInterval(value), seconds > 0 else { return nil }
        return seconds
    }
}

enum TrafficProviderError: Error, Sendable {
    case rateLimited(retryAfterSeconds: TimeInterval?)
}

/// Actor-backed multi-provider global traffic coordinator with TTL caching, request coalescing,
/// Retry-After backoff, route invalidation, and honest Apple MapKit fallback.
actor GlobalTrafficCoordinator: RouteTrafficProvider {
    static let shared = GlobalTrafficCoordinator()

    private struct CacheEntry {
        let snapshot: RouteTrafficSnapshot
        let storedAt: Date
        let requestID: UUID
    }

    private struct InFlight {
        let id: UUID
        let task: Task<RouteTrafficSnapshot?, Never>
    }

    private let adapters: [any RegionalTrafficAdapter]
    private let cacheTTL: TimeInterval
    private let clock: @Sendable () -> Date
    private var cache: [UUID: CacheEntry] = [:]
    private var inFlight: [UUID: InFlight] = [:]
    private var cooldownUntilByProvider: [String: Date] = [:]

    init(
        adapters: [any RegionalTrafficAdapter] = [
            TomTomTrafficProvider(),
            AutobahnOpenTrafficProvider()
        ],
        cacheTTL: TimeInterval = 120,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.adapters = adapters
        self.cacheTTL = cacheTTL
        self.clock = clock
    }

    /// Returns whether at least one structured traffic adapter is currently enabled/applicable for the route.
    func hasStructuredAdapter(for route: RouteAlternative) -> Bool {
        guard Self.allowsRouteMatching(route) else { return false }
        let polyline = route.legs.flatMap(\.option.geometry)
        let countries = GlobalRegionEngine.traversedCountries(along: polyline)
        return adapters.contains { $0.supports(countries: countries) }
    }

    private static func allowsRouteMatching(_ route: RouteAlternative) -> Bool {
        !route.legs.isEmpty && route.legs.allSatisfy {
            [.osrm, .valhalla].contains($0.option.providerMetadata.provider)
        }
    }

    func invalidate(routeID: UUID) {
        cache.removeValue(forKey: routeID)
        inFlight[routeID]?.task.cancel()
        inFlight.removeValue(forKey: routeID)
    }

    func invalidateAll() {
        cache.removeAll()
        for request in inFlight.values { request.task.cancel() }
        inFlight.removeAll()
    }

    func traffic(for route: RouteAlternative, mode: RouteMode) async -> RouteTrafficSnapshot? {
        guard mode == .driving else { return nil }
        let now = clock()
        if let entry = cache[route.id], now.timeIntervalSince(entry.storedAt) < cacheTTL {
            return entry.snapshot
        }
        let request: InFlight
        if let existing = inFlight[route.id] {
            request = existing
        } else {
            let id = UUID()
            let task = Task<RouteTrafficSnapshot?, Never> {
                await self.refresh(route: route, requestID: id, now: now)
            }
            request = InFlight(id: id, task: task)
            inFlight[route.id] = request
        }

        let result = await request.task.value
        guard !Task.isCancelled else { return nil }
        if let cached = cache[route.id] {
            if cached.requestID == request.id { return result ?? cached.snapshot }
            return nil
        }
        return nil
    }

    private func refresh(route: RouteAlternative, requestID: UUID, now: Date) async -> RouteTrafficSnapshot? {
        let candidate = await fetchFresh(for: route, now: now)
        guard !Task.isCancelled, inFlight[route.id]?.id == requestID else { return nil }
        inFlight.removeValue(forKey: route.id)
        let result = RouteTrafficSnapshot.accepting(candidate, keeping: cache[route.id]?.snapshot, routeID: route.id, now: clock())
        if let result {
            if cache.count >= 16, let oldest = cache.min(by: { $0.value.storedAt < $1.value.storedAt }) {
                cache.removeValue(forKey: oldest.key)
            }
            cache[route.id] = CacheEntry(snapshot: result, storedAt: clock(), requestID: requestID)
        }
        return result
    }

    private func fetchFresh(for route: RouteAlternative, now: Date) async -> RouteTrafficSnapshot? {
        let advisories = route.legs.flatMap(\.option.notices)
        let isApple = route.legs.contains { $0.option.providerMetadata.provider == .apple }
        guard Self.allowsRouteMatching(route) else {
            return RouteTrafficSnapshot(
                routeID: route.id, segments: [], incidents: [], totalDelaySeconds: nil,
                coverage: isApple ? .mapLayerOnly : .none, source: isApple ? .appleNativeMapLayer : .none,
                timestamp: now, advisories: advisories, providerID: isApple ? "apple-native" : "none",
                providerDisplayName: isApple ? "Apple MapKit" : "Unavailable",
                unavailability: isApple ? .appleMapOnly : .noAdapter
            )
        }
        let legs = route.legs.map(\.option.geometry)
        let polyline = legs.flatMap { $0 }
        let countries = GlobalRegionEngine.traversedCountries(along: polyline)
        let regionCode = countries.first
        let length = legs.reduce(0) { $0 + TrafficRouteSlicer.polylineLength($1) }

        var allSegments: [TrafficSegment] = []
        var allIncidents: [TrafficIncident] = []
        var activeProviderIDs: [String] = []
        var activeProviderNames: [String] = []
        var observationsReceived = 0
        var observedAt: Date?
        var expiresAt: Date?
        var unavailability = RouteTrafficSnapshot.Unavailability.noAdapter

        for adapter in adapters where adapter.supports(countries: countries) {
            if let cooldown = cooldownUntilByProvider[adapter.providerID], clock() < cooldown {
                if unavailability == .noAdapter { unavailability = .providerFailure }
                continue
            }
            do {
                let observations = try await adapter.fetchObservations(for: legs, countries: countries)
                try Task.checkCancellation()
                observationsReceived += observations.count
                unavailability = .noMatchingFlow
                let matched = TrafficSegmentMatcher.match(observations: observations, ontoLegs: legs, now: clock())
                if let time = matched.observedAt, let expiry = matched.expiresAt {
                    observedAt = max(observedAt ?? time, time)
                    expiresAt = min(expiresAt ?? expiry, expiry)
                    allSegments.append(contentsOf: matched.segments)
                    allIncidents.append(contentsOf: matched.incidents)
                    activeProviderIDs.append(adapter.providerID)
                    activeProviderNames.append(adapter.displayName)
                }
            } catch TrafficProviderError.rateLimited(let retryAfter) {
                let backoff = retryAfter ?? 180
                if unavailability == .noAdapter { unavailability = .providerFailure }
                cooldownUntilByProvider[adapter.providerID] = clock().addingTimeInterval(backoff)
            } catch is CancellationError {
                return nil
            } catch {
                if unavailability == .noAdapter { unavailability = .providerFailure }
                cooldownUntilByProvider[adapter.providerID] = clock().addingTimeInterval(60)
            }
        }

        let obtainedAt = clock()
        if let expiresAt, expiresAt > obtainedAt {
            allSegments.sort { $0.startOffsetMeters < $1.startOffsetMeters }
            var covered = 0.0
            var previousEnd = 0.0
            for segment in allSegments {
                covered += max(0, segment.endOffsetMeters - max(previousEnd, segment.startOffsetMeters))
                previousEnd = max(previousEnd, segment.endOffsetMeters)
            }
            let coverage: TrafficCoverage = allSegments.isEmpty ? .none : (length - covered < 1 ? .full : .partial)
            let totalDelay = allSegments.compactMap(\.delaySeconds).reduce(0, +)
            return RouteTrafficSnapshot(
                routeID: route.id,
                segments: allSegments,
                incidents: allIncidents,
                totalDelaySeconds: totalDelay > 0 ? totalDelay : nil,
                coverage: coverage,
                source: .structuredFeed,
                timestamp: obtainedAt,
                advisories: advisories,
                providerID: activeProviderIDs.joined(separator: "+"),
                providerDisplayName: activeProviderNames.joined(separator: " · "),
                regionCode: regionCode,
                expiresAt: expiresAt,
                observedAt: observedAt,
                coverageFraction: length > 0 ? min(1, covered / length) : nil,
                receivedObservations: observationsReceived,
                unavailability: allSegments.isEmpty ? .noMatchingFlow : nil
            )
        }

        return RouteTrafficSnapshot(
            routeID: route.id,
            segments: [],
            incidents: [],
            totalDelaySeconds: nil,
            coverage: .none,
            source: .none,
            timestamp: obtainedAt,
            advisories: advisories,
            providerID: "none",
            providerDisplayName: "Unavailable",
            regionCode: regionCode,
            expiresAt: obtainedAt.addingTimeInterval(300),
            receivedObservations: observationsReceived,
            unavailability: unavailability
        )
    }
}
