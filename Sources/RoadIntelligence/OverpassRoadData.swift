import Foundation

protocol RoadIntelligenceProvider: Sendable {
    func load(_ tile: RoadTile) async throws -> RoadGraph
    func cachedBytes() async -> Int
    func clear() async
}

enum RoadDataError: Error, Equatable {
    case busy, deferred, stale, invalidData, oversized, http(Int)
}

struct OverpassClient: Sendable {
    static let queryVersion = 3
    static let maxBytes = 4 * 1_024 * 1_024
    static let endpoint = URL(string: "https://overpass-api.de/api/interpreter")!

    private final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                        completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 35
        config.httpMaximumConnectionsPerHost = 1
        config.urlCache = nil
        config.httpCookieStorage = nil
        session = URLSession(configuration: config)
    }

    static func query(_ tile: RoadTile) -> String {
        let base = """
        [out:json][timeout:20][maxsize:33554432];
        way[highway~"^(motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|service|track|road|motorway_link|trunk_link|primary_link|secondary_link|tertiary_link)$"](\(tile.bounds.overpass))->.roads;
        .roads out body geom;
        rel(bw.roads)[type=restriction]; out body;
        node(w.roads)(\(tile.bounds.overpass))->.roadNodes;
        (node.roadNodes[highway=traffic_signals];
         node.roadNodes[highway=stop];
         node.roadNodes[highway=give_way];
         node.roadNodes[highway=mini_roundabout];
         node.roadNodes[railway=level_crossing];); out body;
        """
        guard tile.includesEnforcement else { return base }
        return base + """

        node[highway=speed_camera](\(tile.bounds.overpass))->.speedCameras;
        .speedCameras out body;
        (
          rel(bn.roadNodes)[type=enforcement][enforcement~"^(maxspeed|average_speed|traffic_signals|red_light_camera)$"];
          rel(bn.speedCameras)[type=enforcement][enforcement~"^(maxspeed|average_speed|traffic_signals|red_light_camera)$"];
          rel(bw.roads)[type=enforcement][enforcement=average_speed];
        )->.enforcement;
        .enforcement out body;
        node(r.enforcement:"device"); out body;
        node(r.enforcement:"from"); out body;
        node(r.enforcement:"to"); out body;
        way(r.enforcement:"section"); out geom;
        """
    }

    func fetch(_ tile: RoadTile) async throws -> (Data, HTTPURLResponse) {
        try await fetch(query: Self.query(tile))
    }

    func fetch(query: String) async throws -> (Data, HTTPURLResponse) {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else {
            throw RoadDataError.invalidData
        }
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("NovaMaps/3.0 road data (+https://github.com/Brabal01/nova-maps-ios)",
                         forHTTPHeaderField: "User-Agent")
        request.httpBody = Data("data=\(encoded)".utf8)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (bytes, response) = try await session.bytes(for: request, delegate: NoRedirect())
        guard let http = response as? HTTPURLResponse else { throw RoadDataError.invalidData }
        guard http.statusCode == 200 else { return (Data(), http) }
        guard response.expectedContentLength <= Self.maxBytes else { throw RoadDataError.oversized }
        var data = Data()
        for try await byte in bytes {
            guard data.count < Self.maxBytes else { throw RoadDataError.oversized }
            data.append(byte)
        }
        return (data, http)
    }

    static func retryAfter(_ value: String?, now: Date) -> Date? {
        guard let value else { return nil }
        if let seconds = Double(value), seconds.isFinite, seconds >= 0 {
            return now.addingTimeInterval(min(seconds, Date.distantFuture.timeIntervalSince(now)))
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
        return formatter.date(from: value)
    }
}

/// The session coordinator coalesces tile changes. The actor owns the shared network pacing and disk cache.
actor OSMRoadDataProvider: RoadIntelligenceProvider {
    typealias Transport = @Sendable (RoadTile) async throws -> (Data, HTTPURLResponse)
    static let tileLifetime: TimeInterval = 48 * 3_600
    static let sourceLifetime: TimeInterval = 72 * 3_600
    private let transport: Transport
    private let clock: @Sendable () -> Date
    private let cache: RoadDataCache
    private var nextRequest = Date.distantPast
    private var busy = false
    private var failureCount = 0
    private var recentRequests: [Date] = []
    private var cacheGeneration = UUID()

    init(directory: URL? = nil, transport: Transport? = nil,
         clock: @escaping @Sendable () -> Date = { Date() }) {
        let root = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("OSMRoadTiles-v1", isDirectory: true)
        cache = RoadDataCache(directory: root)
        let client = OverpassClient()
        self.transport = transport ?? { tile in try await client.fetch(tile) }
        self.clock = clock
    }

    func load(_ tile: RoadTile) async throws -> RoadGraph {
        try Task.checkCancellation()
        let now = clock()
        cache.prune(now: now)
        let entry = cache.read(tile)
        if let entry {
            if now.timeIntervalSince(entry.fetchedAt) < Self.tileLifetime {
                if let graph = try? RoadGraph(data: entry.body, tile: tile, fetchedAt: entry.fetchedAt) {
                    if now.timeIntervalSince(graph.osmBase) < Self.sourceLifetime { return graph }
                } else {
                    // Self-heal corrupted cached tile payload instead of failing repeatedly until TTL.
                    cache.remove(tile)
                }
            }
        }
        guard !busy else { throw RoadDataError.busy }
        recentRequests.removeAll { now.timeIntervalSince($0) >= 3_600 }
        guard now >= nextRequest, recentRequests.count < 60 else {
            throw entry == nil ? RoadDataError.deferred : RoadDataError.stale
        }
        busy = true
        recentRequests.append(now)
        nextRequest = now.addingTimeInterval(20)
        let generation = cacheGeneration
        defer { busy = false }
        var serverRetry: Date?
        do {
            let (body, response) = try await transport(tile)
            try Task.checkCancellation()
            guard generation == cacheGeneration else { throw CancellationError() }
            guard response.statusCode == 200 else {
                if [429, 503, 504].contains(response.statusCode) {
                    serverRetry = OverpassClient.retryAfter(response.value(forHTTPHeaderField: "Retry-After"), now: clock())
                }
                throw RoadDataError.http(response.statusCode)
            }
            guard body.count <= OverpassClient.maxBytes else { throw RoadDataError.oversized }
            let fetchedAt = clock()
            let graph = try RoadGraph(data: body, tile: tile, fetchedAt: fetchedAt)
            guard fetchedAt.timeIntervalSince(graph.osmBase) < Self.sourceLifetime else { throw RoadDataError.stale }
            failureCount = 0
            cache.write(.init(body: body, fetchedAt: fetchedAt), tile: tile)
            cache.prune(now: fetchedAt)
            return graph
        } catch {
            // Honor a server cooldown even if a concurrent clear or cancellation invalidated the tile.
            if let serverRetry { nextRequest = max(nextRequest, serverRetry) }
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            failureCount = min(7, failureCount + 1)
            nextRequest = max(nextRequest, clock().addingTimeInterval(20 * pow(2, Double(failureCount - 1))))
            if entry != nil { throw RoadDataError.stale }
            throw error
        }
    }

    func cachedBytes() -> Int {
        cache.prune(now: clock())
        return cache.files().reduce(0) { $0 + $1.bytes }
    }

    func clear() {
        cacheGeneration = UUID()
        for file in cache.files() { try? FileManager.default.removeItem(at: file.url) }
    }
}

private struct RoadDataCache: Sendable {
    struct Entry: Codable {
        let body: Data
        let fetchedAt: Date
    }

    let directory: URL?
    private let maximumSize = 24 * 1_024 * 1_024
    private let maximumCount = 32
    private let retention: TimeInterval = 7 * 86_400

    func read(_ tile: RoadTile) -> Entry? {
        guard let url = file(tile),
              let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= maximumSize,
              let data = try? Data(contentsOf: url) else { return nil }
        guard let decoded = try? PropertyListDecoder().decode(Entry.self, from: data) else {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        return decoded
    }

    func remove(_ tile: RoadTile) {
        guard let url = file(tile) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    func write(_ entry: Entry, tile: RoadTile) {
        guard let directory, let url = file(tile) else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try PropertyListEncoder().encode(entry)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            try FileManager.default.setAttributes([.modificationDate: entry.fetchedAt], ofItemAtPath: url.path)
        } catch {
            // A device can continue with the in-memory graph when caching is unavailable.
        }
    }

    func files() -> [(url: URL, modified: Date, bytes: Int)] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        guard let directory,
              let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys),
                                                                      options: [.skipsHiddenFiles]) else { return [] }
        return urls.compactMap { url in
            guard url.pathExtension == "plist", let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true, let size = values.fileSize,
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

    private func file(_ tile: RoadTile) -> URL? {
        directory?.appendingPathComponent("\(tile.key)_q\(OverpassClient.queryVersion).plist")
    }
}
