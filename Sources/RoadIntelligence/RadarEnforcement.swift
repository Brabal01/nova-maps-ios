import Foundation

/// A bounded geographic request. Radar acquisition uses viewport boxes and never a route geometry.
struct RadarBounds: Equatable, Codable, Hashable, Sendable {
    let south: Double
    let west: Double
    let north: Double
    let east: Double

    init?(south: Double, west: Double, north: Double, east: Double) {
        guard [south, west, north, east].allSatisfy({ $0.isFinite }),
              (-90...90).contains(south), (-90...90).contains(north),
              (-180...180).contains(west), (-180...180).contains(east),
              south < north, west < east else { return nil }
        self.south = south
        self.west = west
        self.north = north
        self.east = east
    }

    var overpass: String {
        [south, west, north, east].map {
            String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), $0)
        }.joined(separator: ",")
    }

    var center: GeoPoint? {
        GeoPoint(latitude: (south + north) / 2, longitude: (west + east) / 2)
    }

    var latitudeSpan: Double { north - south }
    var longitudeSpan: Double { east - west }

    var key: String {
        [south, west, north, east].map {
            String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), $0)
        }.joined(separator: "_")
    }

    func contains(_ point: GeoPoint) -> Bool {
        point.latitude >= south && point.latitude <= north
            && point.longitude >= west && point.longitude <= east
    }

    func covers(_ other: RadarBounds, tolerance: Double = 0.0005) -> Bool {
        south <= other.south + tolerance &&
            north >= other.north - tolerance &&
            west <= other.west + tolerance &&
            east >= other.east - tolerance
    }

    func intersects(_ other: RadarBounds) -> Bool {
        south <= other.north && north >= other.south &&
            west <= other.east && east >= other.west
    }
}

struct RadarViewport: Equatable, Sendable {
    let center: GeoPoint
    let latitudeSpan: Double
    let longitudeSpan: Double

    init(center: GeoPoint, latitudeSpan: Double, longitudeSpan: Double) {
        self.center = center
        self.latitudeSpan = latitudeSpan
        self.longitudeSpan = longitudeSpan
    }

    init?(center: GeoPoint, radiusMeters: Double) {
        guard radiusMeters.isFinite, radiusMeters > 0 else { return nil }
        let latitudeSpan = min(2.0, radiusMeters * 2 / 110_000)
        let longitudeSpan = latitudeSpan / max(0.15, cos(center.latitude * .pi / 180))
        self.init(center: center, latitudeSpan: latitudeSpan, longitudeSpan: longitudeSpan)
    }

    /// The largest area a single Overpass request may cover. Larger viewports keep the user's
    /// context but are acquired in a bounded central box, which prevents nationwide requests.
    static let maximumLatitudeSpan = 0.20
    static let maximumLongitudeSpan = 0.30
    static let minimumLatitudeSpan = 0.025
    static let minimumLongitudeSpan = 0.035

    /// Acquisition boxes are snapped outward onto a stable grid. A small pan therefore reuses
    /// the same cache key instead of issuing another Overpass request, which keeps the layer
    /// fast and reduces the load on the public service.
    static let quantizationStep = 0.01

    var isPartiallyBounded: Bool {
        latitudeSpan > Self.maximumLatitudeSpan * 1.05
            || longitudeSpan > Self.maximumLongitudeSpan * 1.05
            || crossesAntiMeridian
    }

    /// True when the viewport crosses the anti-meridian and cannot be expressed as one
    /// continuous acquisition box.
    var crossesAntiMeridian: Bool {
        let half = longitudeSpan / 2
        return center.longitude - half < -180 || center.longitude + half > 180
    }

    func requestBounds() -> RadarBounds? {
        let latSpan = min(max(latitudeSpan, Self.minimumLatitudeSpan), Self.maximumLatitudeSpan)
        let lonSpan = min(max(longitudeSpan, Self.minimumLongitudeSpan), Self.maximumLongitudeSpan)
        let step = Self.quantizationStep
        // Snap the box edges outward so the requested area still covers the whole viewport
        // while neighbouring viewports share one cache key.
        let south = ((center.latitude - latSpan / 2) / step).rounded(.down) * step
        let north = ((center.latitude + latSpan / 2) / step).rounded(.up) * step
        let west = ((center.longitude - lonSpan / 2) / step).rounded(.down) * step
        let east = ((center.longitude + lonSpan / 2) / step).rounded(.up) * step
        // A viewport across the anti-meridian is only partially covered. The box is clamped to
        // the valid longitude range and the layer reports the reduced coverage honestly.
        let clampedWest = min(180, max(-180, west))
        let clampedEast = min(180, max(-180, east))
        let clampedSouth = min(90, max(-90, south))
        let clampedNorth = min(90, max(-90, north))
        return RadarBounds(south: clampedSouth, west: clampedWest,
                           north: clampedNorth, east: clampedEast)
    }
}

/// A canonical map-level enforcement object. A marker proves that OSM maps a device or section
/// boundary; it never by itself proves that the device applies to the driver's carriageway.
struct RadarEnforcementMarker: Identifiable, Codable, Equatable, Sendable {
    enum Role: String, Codable, Sendable {
        case device
        case sectionStart
        case sectionEnd
    }

    enum Evidence: String, Codable, Sendable {
        case mappedNode
        case enforcementRelation
        case relationDevice
        case coincidentNodeAndRelation
        case sectionBoundary
    }

    let id: String
    let kind: SpeedCameraEncounter.Kind
    let role: Role
    let point: GeoPoint
    let limit: RoadSpeedLimit?
    let directionDegrees: Double?
    let directionRaw: String?
    let osmType: String
    let osmID: Int64
    let relationID: Int64?
    let sourceUpdatedAt: Date?
    let evidence: Evidence
    let sectionLength: Double?

    var title: String {
        switch role {
        case .sectionStart: return String(localized: "Average speed section start")
        case .sectionEnd: return String(localized: "Average speed section end")
        case .device: return kind.shortTitle
        }
    }

    var isSectionBoundary: Bool { role != .device }
}

struct RadarFetchResult: Sendable {
    let markers: [RadarEnforcementMarker]
    let osmBase: Date
    let fetchedAt: Date
    let receivedElements: Int
    let parsedCandidates: Int
    let deduplicatedCount: Int
    let rejectedCount: Int
    let source: String
}

enum RadarDataError: Error, Equatable {
    case busy
    case deferred
    case stale
    case invalidData
    case oversized
    case http(Int)
}

/// Documented OSM enforcement representations. `highway=speed_display` and generic surveillance
/// cameras are deliberately excluded: they are not proof of speed enforcement.
enum RadarOSMTagging {
    static let relationEnforcementValues = ["maxspeed", "average_speed", "traffic_signals", "red_light_camera"]

    static func kind(forEnforcement value: String?) -> SpeedCameraEncounter.Kind? {
        switch value {
        case "maxspeed": return .fixedSpeed
        case "traffic_signals", "red_light_camera": return .redLight
        case "average_speed": return .averageSpeed
        default: return nil
        }
    }

    static func kind(forCameraNode tags: [String: String]) -> SpeedCameraEncounter.Kind? {
        switch tags["enforcement"] {
        case "traffic_signals", "red_light_camera": return .redLight
        case "average_speed": return .averageSpeed
        case "maxspeed": return .fixedSpeed
        default:
            return tags["highway"] == "speed_camera" ? .fixedSpeed : nil
        }
    }

    /// Parses only numeric bearings and cardinal directions. `both`, `forward`, `backward` and an
    /// absent tag stay unresolved and are never treated as carriageway proof.
    static func direction(_ raw: String?) -> (degrees: Double?, raw: String?) {
        guard let raw else { return (nil, nil) }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return (nil, nil) }
        if let number = Double(value.replacingOccurrences(of: ",", with: ".")),
           number.isFinite, (0..<360).contains(number) {
            return (number, nil)
        }
        let cardinal: [String: Double] = [
            "N": 0, "NNE": 22.5, "NE": 45, "ENE": 67.5,
            "E": 90, "ESE": 112.5, "SE": 135, "SSE": 157.5,
            "S": 180, "SSW": 202.5, "SW": 225, "WSW": 247.5,
            "W": 270, "WNW": 292.5, "NW": 315, "NNW": 337.5
        ]
        if let degrees = cardinal[value.uppercased()] { return (degrees, nil) }
        return (nil, value)
    }

    static func limit(_ tags: [String: String]) -> RoadSpeedLimit? {
        guard !tags.keys.contains(where: { $0.hasPrefix("maxspeed") && $0.contains(":conditional") }),
              let raw = tags["maxspeed"] else { return nil }
        let parsed = RoadSpeedLimit(raw)
        return parsed.numeric == nil ? nil : parsed
    }
}

enum RadarOverpassQuery {
    static let version = 1
    static let maxBytes = 4 * 1_024 * 1_024

    static func query(_ bounds: RadarBounds) -> String {
        let bbox = bounds.overpass
        return """
        [out:json][timeout:20][maxsize:33554432];
        (
          node["highway"="speed_camera"](\(bbox));
          node["enforcement"~"^(maxspeed|average_speed|traffic_signals|red_light_camera)$"](\(bbox));
          relation["type"="enforcement"]["enforcement"~"^(maxspeed|average_speed|traffic_signals|red_light_camera)$"](\(bbox));
        );
        out body;
        >;
        out geom;
        """
    }
}

struct RadarRequest: Hashable, Sendable {
    let bounds: RadarBounds

    var cacheKey: String { "q\(RadarOverpassQuery.version)_\(bounds.key)" }
}

protocol RadarDataProviding: Sendable {
    func load(_ request: RadarRequest) async throws -> RadarFetchResult
    func cachedBytes() async -> Int
    func clear() async
    func nextAllowedRequestDate() async -> Date?
    /// A cached batch for the request that is still inside its freshness window, without any
    /// network access. The map layer uses it to paint immediately on a cold start instead of
    /// waiting for the network.
    func cachedResult(for request: RadarRequest) async -> RadarFetchResult?
}

extension RadarDataProviding {
    func nextAllowedRequestDate() async -> Date? { nil }
    func cachedResult(for request: RadarRequest) async -> RadarFetchResult? { nil }
}

private struct RadarOSMReply: Decodable, Sendable {
    struct Metadata: Decodable, Sendable {
        let timestamp_osm_base: String
    }

    struct Coordinate: Decodable, Sendable {
        let lat: Double
        let lon: Double
    }

    struct Member: Decodable, Sendable {
        let type: String
        let ref: Int64
        let role: String
    }

    struct Element: Decodable, Sendable {
        let type: String
        let id: Int64
        let lat: Double?
        let lon: Double?
        let tags: [String: String]?
        let members: [Member]?
        let geometry: [Coordinate?]?
    }

    let osm3s: Metadata
    let elements: [Element]
    let remark: String?
}

/// Converts a bounded Overpass response into canonical, deduplicated map markers. All emitted
/// coordinates come from the reply. Missing coordinates, unsupported enforcement types and
/// incomplete relations are counted as rejected rather than guessed.
enum RadarOverpassParser {
    static func parse(_ data: Data, bounds: RadarBounds, now: Date) throws -> RadarFetchResult {
        guard data.count <= RadarOverpassQuery.maxBytes else { throw RadarDataError.oversized }
        let reply = try JSONDecoder().decode(RadarOSMReply.self, from: data)
        guard reply.remark == nil,
              let osmBase = ISO8601DateFormatter().date(from: reply.osm3s.timestamp_osm_base),
              osmBase <= now.addingTimeInterval(300),
              reply.elements.count <= 30_000 else { throw RadarDataError.invalidData }

        var nodes: [Int64: RadarOSMReply.Element] = [:]
        var ways: [Int64: RadarOSMReply.Element] = [:]
        var relations: [RadarOSMReply.Element] = []
        for element in reply.elements {
            switch element.type {
            case "node": nodes[element.id] = element
            case "way": ways[element.id] = element
            case "relation": relations.append(element)
            default: continue
            }
        }

        var markers: [String: RadarEnforcementMarker] = [:]
        var rejected = 0
        var parsedCandidates = 0

        for node in nodes.values where node.tags?["highway"] == "speed_camera" {
            guard let tags = node.tags,
                  let point = point(node),
                  bounds.contains(point) || isMemberDevice(node.id, relations: relations),
                  let kind = RadarOSMTagging.kind(forCameraNode: tags) else {
                rejected += 1
                continue
            }
            parsedCandidates += 1
            let direction = RadarOSMTagging.direction(tags["direction"])
            let marker = RadarEnforcementMarker(
                id: "node-\(node.id)", kind: kind, role: .device, point: point,
                limit: RadarOSMTagging.limit(tags), directionDegrees: direction.degrees,
                directionRaw: direction.raw, osmType: "node", osmID: node.id,
                relationID: nil, sourceUpdatedAt: osmBase, evidence: .mappedNode, sectionLength: nil
            )
            markers[marker.id] = marker
        }

        for relation in relations {
            guard let tags = relation.tags,
                  tags["type"] == "enforcement",
                  !tags.keys.contains(where: { $0.contains(":conditional") || $0 == "disused" || $0 == "abandoned" }),
                  let kind = RadarOSMTagging.kind(forEnforcement: tags["enforcement"]),
                  let members = relation.members else {
                rejected += 1
                continue
            }
            parsedCandidates += 1
            let devices = members.filter { $0.role == "device" }
            let from = members.first { $0.role == "from" && $0.type == "node" }.flatMap { nodes[$0.ref] }
            let to = members.first { $0.role == "to" && $0.type == "node" }.flatMap { nodes[$0.ref] }
            let relationLimit = RadarOSMTagging.limit(tags)
            let relationDirection = RadarOSMTagging.direction(tags["direction"])

            if kind == .averageSpeed {
                let sectionLength = polylineLength(
                    members.filter { $0.role == "section" && $0.type == "way" }
                        .compactMap { ways[$0.ref] }
                )
                if let start = from.flatMap(point) {
                    addSectionMarker(&markers, id: "rel-\(relation.id)-start", kind: kind,
                                     role: .sectionStart, point: start, limit: relationLimit,
                                     direction: relationDirection, relation: relation,
                                     osmBase: osmBase, length: sectionLength)
                }
                if let end = to.flatMap(point) {
                    addSectionMarker(&markers, id: "rel-\(relation.id)-end", kind: kind,
                                     role: .sectionEnd, point: end, limit: relationLimit,
                                     direction: relationDirection, relation: relation,
                                     osmBase: osmBase, length: sectionLength)
                }
                // Some incomplete sections still map a device node. Keep the mapped device visible
                // as a section boundary rather than inventing a complete section.
                if from == nil || to == nil {
                    for device in devices {
                        guard let node = nodes[device.ref], let point = point(node) else { continue }
                        addSectionMarker(&markers, id: "rel-\(relation.id)-device-\(device.ref)",
                                         kind: kind, role: from == nil ? .sectionStart : .sectionEnd,
                                         point: point, limit: relationLimit, direction: relationDirection,
                                         relation: relation, osmBase: osmBase, length: sectionLength)
                    }
                }
                continue
            }

            var emittedDevice = false
            for device in devices {
                let devicePoint: GeoPoint?
                let deviceType: String
                if device.type == "node" {
                    devicePoint = nodes[device.ref].flatMap(point)
                    deviceType = "node"
                } else if device.type == "way" {
                    devicePoint = ways[device.ref].flatMap(centroid)
                    deviceType = "way"
                } else {
                    devicePoint = nil
                    deviceType = device.type
                }
                guard let devicePoint else {
                    rejected += 1
                    continue
                }
                emittedDevice = true
                let id = device.type == "node" ? "node-\(device.ref)" : "rel-\(relation.id)-device-\(device.ref)"
                let direction = relationDirection.degrees != nil
                    ? relationDirection
                    : RadarOSMTagging.direction(nodes[device.ref]?.tags?["direction"])
                let candidate = RadarEnforcementMarker(
                    id: id, kind: kind, role: .device, point: devicePoint,
                    limit: relationLimit ?? nodes[device.ref].flatMap { RadarOSMTagging.limit($0.tags ?? [:]) },
                    directionDegrees: direction.degrees, directionRaw: direction.raw,
                    osmType: deviceType, osmID: device.ref, relationID: relation.id,
                    sourceUpdatedAt: osmBase, evidence: .relationDevice, sectionLength: nil
                )
                merge(candidate, into: &markers)
            }
            if !emittedDevice { rejected += 1 }
        }

        var final = markers.values.sorted { $0.id < $1.id }
        var deduplicated = 0
        // A standalone mapped node and a relation device with the same node identity are one
        // physical object. Merge metadata while keeping independently mapped nodes separate.
        let grouped = Dictionary(grouping: final, by: { $0.id })
        if grouped.count != final.count {
            deduplicated += final.count - grouped.count
            final = grouped.compactMap { $0.value.first }
        }

        return RadarFetchResult(
            markers: final,
            osmBase: osmBase,
            fetchedAt: now,
            receivedElements: reply.elements.count,
            parsedCandidates: parsedCandidates,
            deduplicatedCount: deduplicated,
            rejectedCount: rejected,
            source: "OpenStreetMap Overpass"
        )
    }

    private static func addSectionMarker(
        _ markers: inout [String: RadarEnforcementMarker],
        id: String,
        kind: SpeedCameraEncounter.Kind,
        role: RadarEnforcementMarker.Role,
        point: GeoPoint,
        limit: RoadSpeedLimit?,
        direction: (degrees: Double?, raw: String?),
        relation: RadarOSMReply.Element,
        osmBase: Date,
        length: Double?
    ) {
        let marker = RadarEnforcementMarker(
            id: id, kind: kind, role: role, point: point, limit: limit,
            directionDegrees: direction.degrees, directionRaw: direction.raw,
            osmType: "relation", osmID: relation.id, relationID: relation.id,
            sourceUpdatedAt: osmBase, evidence: .sectionBoundary, sectionLength: length
        )
        merge(marker, into: &markers)
    }

    private static func merge(_ incoming: RadarEnforcementMarker,
                              into markers: inout [String: RadarEnforcementMarker]) {
        guard let existing = markers[incoming.id] else {
            markers[incoming.id] = incoming
            return
        }
        let kind: SpeedCameraEncounter.Kind
        if existing.kind != incoming.kind,
           [existing.kind, incoming.kind].allSatisfy({ $0 == .fixedSpeed || $0 == .redLight }) {
            kind = .combinedSpeedAndRedLight
        } else {
            kind = existing.kind == .fixedSpeed ? incoming.kind : existing.kind
        }
        let merged = RadarEnforcementMarker(
            id: existing.id, kind: kind, role: existing.role, point: existing.point,
            limit: existing.limit ?? incoming.limit,
            directionDegrees: existing.directionDegrees ?? incoming.directionDegrees,
            directionRaw: existing.directionRaw ?? incoming.directionRaw,
            osmType: existing.osmType, osmID: existing.osmID,
            relationID: existing.relationID ?? incoming.relationID,
            sourceUpdatedAt: max(existing.sourceUpdatedAt ?? .distantPast, incoming.sourceUpdatedAt ?? .distantPast),
            evidence: existing.evidence == incoming.evidence ? existing.evidence : .coincidentNodeAndRelation,
            sectionLength: existing.sectionLength ?? incoming.sectionLength
        )
        markers[incoming.id] = merged
    }

    private static func point(_ element: RadarOSMReply.Element) -> GeoPoint? {
        guard let lat = element.lat, let lon = element.lon else { return nil }
        return GeoPoint(latitude: lat, longitude: lon)
    }

    private static func polylineLength(_ ways: [RadarOSMReply.Element]) -> Double? {
        let points = ways.flatMap { way -> [GeoPoint] in
            (way.geometry ?? []).compactMap { coordinate in
                guard let coordinate else { return nil }
                return GeoPoint(latitude: coordinate.lat, longitude: coordinate.lon)
            }
        }
        guard points.count >= 2 else { return nil }
        return zip(points, points.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
    }

    private static func centroid(_ way: RadarOSMReply.Element) -> GeoPoint? {
        guard let geometry = way.geometry else { return nil }
        let points = geometry.compactMap { coordinate -> GeoPoint? in
            guard let coordinate else { return nil }
            return GeoPoint(latitude: coordinate.lat, longitude: coordinate.lon)
        }
        guard let first = points.first else { return nil }
        if points.count == 1 { return first }
        var lat = 0.0
        var lon = 0.0
        for point in points {
            lat += point.latitude
            lon += point.longitude
        }
        return GeoPoint(latitude: lat / Double(points.count), longitude: lon / Double(points.count))
    }

    private static func isMemberDevice(_ id: Int64, relations: [RadarOSMReply.Element]) -> Bool {
        relations.contains { relation in
            relation.members?.contains { $0.role == "device" && $0.ref == id } == true
        }
    }
}

private struct RadarCacheRecord: Codable, Sendable {
    let markers: [RadarEnforcementMarker]
    let osmBase: Date
    let fetchedAt: Date
    let receivedElements: Int
    let parsedCandidates: Int
    let deduplicatedCount: Int
    let rejectedCount: Int
    let source: String

    init(_ result: RadarFetchResult) {
        markers = result.markers
        osmBase = result.osmBase
        fetchedAt = result.fetchedAt
        receivedElements = result.receivedElements
        parsedCandidates = result.parsedCandidates
        deduplicatedCount = result.deduplicatedCount
        rejectedCount = result.rejectedCount
        source = result.source
    }

    var result: RadarFetchResult {
        RadarFetchResult(markers: markers, osmBase: osmBase, fetchedAt: fetchedAt,
                         receivedElements: receivedElements, parsedCandidates: parsedCandidates,
                         deduplicatedCount: deduplicatedCount, rejectedCount: rejectedCount,
                         source: source)
    }
}

struct RadarOverpassClient: Sendable {
    private final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    static let endpoint = URL(string: "https://overpass-api.de/api/interpreter")!
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 45
        configuration.httpMaximumConnectionsPerHost = 1
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        session = URLSession(configuration: configuration)
    }

    func fetch(_ bounds: RadarBounds) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("NovaMaps/3.0 radar (+https://github.com/Brabal01/nova-maps-ios)",
                         forHTTPHeaderField: "User-Agent")
        let encoded = RadarOverpassQuery.query(bounds)
            .addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        request.httpBody = Data("data=\(encoded)".utf8)
        let (bytes, response) = try await session.bytes(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw RadarDataError.invalidData }
        guard http.statusCode == 200 else { return (Data(), http) }
        guard response.expectedContentLength <= RadarOverpassQuery.maxBytes else { throw RadarDataError.oversized }
        var data = Data()
        for try await byte in bytes {
            guard data.count < RadarOverpassQuery.maxBytes else { throw RadarDataError.oversized }
            data.append(byte)
        }
        return (data, http)
    }
}

/// Canonical radar repository. It owns the bounded viewport cache, provider pacing, cancellation
/// checks and source freshness. The road-graph enforcement index remains the directed navigation
/// evidence; both consume the same documented OSM objects and stable node/relation identities.
actor RadarRepository: RadarDataProviding {
    typealias Transport = @Sendable (RadarBounds) async throws -> (Data, HTTPURLResponse)
    static let memoryLifetime: TimeInterval = 6 * 3_600
    static let diskLifetime: TimeInterval = 48 * 3_600
    static let sourceLifetime: TimeInterval = 7 * 86_400

    private let transport: Transport
    private let clock: @Sendable () -> Date
    private let cache: RadarCache
    private var memory: [String: (result: RadarFetchResult, lastAccessed: Date)] = [:]
    private var nextRequest = Date.distantPast
    private var busy = false
    private var failureCount = 0
    private var recentRequests: [Date] = []
    private var generation = UUID()

    init(directory: URL? = nil, transport: Transport? = nil,
         clock: @escaping @Sendable () -> Date = { Date() }) {
        let root = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("RadarEnforcement-v1", isDirectory: true)
        cache = RadarCache(directory: root)
        let client = RadarOverpassClient()
        self.transport = transport ?? { bounds in try await client.fetch(bounds) }
        self.clock = clock
    }

    func load(_ request: RadarRequest) async throws -> RadarFetchResult {
        try Task.checkCancellation()
        let now = clock()
        cache.prune(now: now)
        if let entry = memory[request.cacheKey],
           now.timeIntervalSince(entry.result.fetchedAt) < Self.memoryLifetime,
           now.timeIntervalSince(entry.result.osmBase) < Self.sourceLifetime {
            memory[request.cacheKey] = (entry.result, now)
            return entry.result
        }
        if let record = cache.read(request), now.timeIntervalSince(record.fetchedAt) < Self.diskLifetime,
           now.timeIntervalSince(record.osmBase) < Self.sourceLifetime {
            storeInMemory(key: request.cacheKey, result: record.result, now: now)
            return record.result
        }
        guard !busy else { throw RadarDataError.busy }
        recentRequests.removeAll { now.timeIntervalSince($0) >= 3_600 }
        guard now >= nextRequest, recentRequests.count < 60 else {
            throw recentRequests.count >= 60 ? RadarDataError.deferred : RadarDataError.busy
        }
        busy = true
        recentRequests.append(now)
        nextRequest = now.addingTimeInterval(20)
        let token = generation
        defer { busy = false }
        var retryAfter: Date?
        do {
            let (data, response) = try await transport(request.bounds)
            try Task.checkCancellation()
            guard token == generation else { throw CancellationError() }
            guard response.statusCode == 200 else {
                if [429, 503, 504].contains(response.statusCode) {
                    retryAfter = OverpassRetry.date(response.value(forHTTPHeaderField: "Retry-After"), now: clock())
                }
                throw RadarDataError.http(response.statusCode)
            }
            let result = try RadarOverpassParser.parse(data, bounds: request.bounds, now: clock())
            guard clock().timeIntervalSince(result.osmBase) < Self.sourceLifetime else {
                throw RadarDataError.stale
            }
            failureCount = 0
            storeInMemory(key: request.cacheKey, result: result, now: clock())
            cache.write(RadarCacheRecord(result), request: request)
            return result
        } catch {
            if let retryAfter { nextRequest = max(nextRequest, retryAfter) }
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            failureCount = min(7, failureCount + 1)
            nextRequest = max(nextRequest, clock().addingTimeInterval(20 * pow(2, Double(failureCount - 1))))
            throw error
        }
    }

    func cachedBytes() async -> Int {
        cache.prune(now: clock())
        return cache.files().reduce(0) { $0 + $1.bytes }
    }

    /// Returns an already stored batch for the request without touching the network.
    /// The disk cache is versioned through the request key (schema version, source and
    /// quantized bounds), so a stale schema never produces a hit.
    func cachedResult(for request: RadarRequest) async -> RadarFetchResult? {
        let now = clock()
        if let entry = memory[request.cacheKey],
           now.timeIntervalSince(entry.result.fetchedAt) < Self.memoryLifetime,
           now.timeIntervalSince(entry.result.osmBase) < Self.sourceLifetime {
            return entry.result
        }
        if let record = cache.read(request),
           now.timeIntervalSince(record.fetchedAt) < Self.diskLifetime,
           now.timeIntervalSince(record.osmBase) < Self.sourceLifetime {
            storeInMemory(key: request.cacheKey, result: record.result, now: now)
            return record.result
        }
        return nil
    }

    func nextAllowedRequestDate() async -> Date? {
        let now = clock()
        return nextRequest > now ? nextRequest : nil
    }

    func clear() async {
        generation = UUID()
        memory.removeAll()
        for file in cache.files() { try? FileManager.default.removeItem(at: file.url) }
    }

    private func storeInMemory(key: String, result: RadarFetchResult, now: Date) {
        memory[key] = (result, now)
        while memory.count > 24 {
            if let oldest = memory.min(by: { $0.value.lastAccessed < $1.value.lastAccessed })?.key {
                memory.removeValue(forKey: oldest)
            } else {
                break
            }
        }
    }
}

private enum OverpassRetry {
    static func date(_ value: String?, now: Date) -> Date? {
        guard let value else { return nil }
        if let seconds = Double(value), seconds.isFinite, seconds >= 0 {
            return now.addingTimeInterval(min(seconds, 3_600))
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
        return formatter.date(from: value)
    }
}

private struct RadarCache: Sendable {
    let directory: URL?
    private let maximumSize = 8 * 1_024 * 1_024
    private let maximumCount = 24
    private let retention: TimeInterval = 7 * 86_400

    func read(_ request: RadarRequest) -> RadarCacheRecord? {
        guard let url = file(request),
              let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= maximumSize,
              let data = try? Data(contentsOf: url),
              let record = try? PropertyListDecoder().decode(RadarCacheRecord.self, from: data) else {
            return nil
        }
        return record
    }

    func write(_ record: RadarCacheRecord, request: RadarRequest) {
        guard let directory, let url = file(request) else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try PropertyListEncoder().encode(record)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            try FileManager.default.setAttributes([.modificationDate: record.fetchedAt], ofItemAtPath: url.path)
        } catch {
            // The map can continue with the in-memory result.
        }
    }

    func files() -> [(url: URL, modified: Date, bytes: Int)] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        guard let directory,
              let urls = try? FileManager.default.contentsOfDirectory(at: directory,
                                                                      includingPropertiesForKeys: Array(keys),
                                                                      options: [.skipsHiddenFiles]) else { return [] }
        return urls.compactMap { url in
            guard url.pathExtension == "plist",
                  let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true,
                  let size = values.fileSize,
                  let modified = values.contentModificationDate else { return nil }
            return (url, modified, size)
        }.sorted { $0.modified > $1.modified }
    }

    func prune(now: Date) {
        var total = 0
        for (index, item) in files().enumerated() {
            total += item.bytes
            if total > maximumSize || index >= maximumCount || now.timeIntervalSince(item.modified) >= retention {
                try? FileManager.default.removeItem(at: item.url)
            }
        }
    }

    private func file(_ request: RadarRequest) -> URL? {
        directory?.appendingPathComponent("\(request.cacheKey).plist")
    }
}
