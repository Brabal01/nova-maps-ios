import Foundation
import Observation

struct RoadDrivingInfo: Equatable {
    struct UpcomingLimit: Equatable {
        let limit: RoadSpeedLimit
        let distance: Double
    }

    let origin: RoadOrigin
    let roadName: String?
    let structure: RoadStructure?
    let limit: RoadSpeedLimit?
    let upcoming: UpcomingLimit?
    let toll: Bool
    let overspeed: Bool
}

@MainActor @Observable
final class NavigationRoadIntelligence {
    enum Coverage: Equatable {
        case idle, loading, available, unavailable, stale
    }

    private(set) var details: RoadDrivingInfo?
    private(set) var coverage: Coverage = .idle
    @ObservationIgnored private let provider: any RoadIntelligenceProvider
    @ObservationIgnored private let regions = RoadRegionIndex()
    @ObservationIgnored private var recentRegion: (GeoPoint, String?)?
    @ObservationIgnored private var matcher = RoadNetworkMatcher()
    @ObservationIgnored private var alerts = RoadAlertCoordinator()
    @ObservationIgnored private var graph: RoadGraph?
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var pendingTile: RoadTile?
    @ObservationIgnored private var tryAfter = Date.distantPast
    @ObservationIgnored private var lastReliableFix: Date?
    @ObservationIgnored private var generation = UUID()

    init(provider: (any RoadIntelligenceProvider)? = nil) {
        self.provider = provider ?? OSMRoadDataProvider()
    }

    func receive(_ fix: NavigationFix, now: Date, options: NavigationSettings.RoadValues, guided: Bool) -> Bool {
        #if DEBUG
        let allowedSource = !fix.simulated || DebugRoadFixture.enabled
        #else
        let allowedSource = !fix.simulated
        #endif
        guard (options.enabled || fix.simulated), allowedSource, abs(now.timeIntervalSince(fix.time)) <= 4,
              (0.01...22).contains(fix.accuracy), let tile = RoadTile(at: fix.point) else {
            invalidateFix()
            return false
        }
        lastReliableFix = fix.time
        #if DEBUG
        if fix.simulated && graph?.tile != tile { graph = try? DebugRoadFixture.graph(tile: tile, now: now) }
        #endif
        guard let graph, graph.tile == tile, now.timeIntervalSince(graph.fetchedAt) < OSMRoadDataProvider.tileLifetime,
              now.timeIntervalSince(graph.osmBase) < OSMRoadDataProvider.sourceLifetime else {
            invalidateDetails()
            if !fix.simulated { requestTile(tile, now: now) }
            return false
        }
        coverage = .available
        guard let match = matcher.receive(fix, graph: graph, now: now), let way = graph.ways[match.edge.wayID] else {
            invalidateDetails()
            return false
        }
        let country: String?
        if let recentRegion, recentRegion.0.distance(to: match.position) < 400 {
            country = recentRegion.1
        } else {
            country = regions.country(at: match.position)
            recentRegion = (match.position, country)
        }
        let zone = RoadRegionIndex.timeZone(for: country)
        let limit = SpeedLimitResolver.resolve(way, direction: match.direction, at: fix.time, zone: zone)
        let reliableSpeed = fix.speed.flatMap { value -> Double? in
            guard (0...67).contains(value), let error = fix.speedAccuracy, (0...2.5).contains(error) else { return nil }
            return value
        }
        let alert = alerts.update(speed: options.warnOverspeed ? reliableSpeed : nil,
                                  limit: limit, tolerance: options.tolerance, now: now)
        let upcoming = options.upcomingLimit && !guided ? upcomingLimit(graph: graph, match: match, way: way,
                                                                       current: limit, at: fix.time, zone: zone) : nil
        let origin = RoadOrigin(wayID: way.id, fetchedAt: graph.fetchedAt, osmBase: graph.osmBase,
                                tile: graph.tile, direction: match.direction)
        let locale = Bundle.main.preferredLocalizations.first ?? "en"
        details = RoadDrivingInfo(origin: origin, roadName: way.displayName(language: locale), structure: way.structure(),
                                  limit: limit, upcoming: upcoming, toll: toll(on: way, direction: match.direction),
                                  overspeed: alerts.overspeed)
        return alert
    }

    func expire(now: Date) {
        if let lastReliableFix, now.timeIntervalSince(lastReliableFix) > 4 { invalidateFix() }
    }

    func invalidateFix() {
        lastReliableFix = nil
        matcher = RoadNetworkMatcher()
        invalidateDetails()
    }

    func stop() {
        invalidateFix()
        generation = UUID()
        request?.cancel()
        request = nil
        pendingTile = nil
        graph = nil
        recentRegion = nil
        tryAfter = .distantPast
        coverage = .idle
    }

    func cacheBytes() async -> Int { await provider.cachedBytes() }

    func clear() async {
        stop()
        tryAfter = .distantFuture
        await provider.clear()
        tryAfter = .distantPast
    }

    private func invalidateDetails() {
        details = nil
        alerts.clear()
    }

    private func requestTile(_ tile: RoadTile, now: Date) {
        if pendingTile == tile, request != nil { return }
        if pendingTile != tile {
            request?.cancel()
            request = nil
            generation = UUID()
            pendingTile = tile
            if tryAfter != .distantFuture { tryAfter = .distantPast }
        }
        guard now >= tryAfter else { return }
        let token = generation
        let provider = provider
        coverage = .loading
        request = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(650))
                let tileGraph = try await provider.load(tile)
                guard let self, self.generation == token, !Task.isCancelled else { return }
                self.graph = tileGraph
                self.coverage = .available
                self.request = nil
            } catch {
                guard let self, self.generation == token, !Task.isCancelled else { return }
                self.request = nil
                self.coverage = (error as? RoadDataError) == .stale ? .stale : .unavailable
                self.tryAfter = Date().addingTimeInterval(30)
            }
        }
    }

    private func upcomingLimit(graph: RoadGraph, match: RoadMatch, way: RoadWay, current: RoadSpeedLimit?,
                               at date: Date, zone: TimeZone?) -> RoadDrivingInfo.UpcomingLimit? {
        guard let current, current.numeric != nil, let corridor = way.tags["ref"] ?? way.tags["name"] else { return nil }
        var cursor = match
        var distance = (1 - cursor.travelFraction) * cursor.edge.start.distance(to: cursor.edge.end)
        for _ in 0..<32 {
            guard (0...250).contains(distance) else { return nil }
            let options = graph.forwardEdges(after: cursor)
            guard options.count == 1, let (next, direction) = options.first,
                  let nextWay = graph.ways[next.wayID], nextWay.tags["junction"] == nil,
                  nextWay.id == way.id || (nextWay.tags["ref"] ?? nextWay.tags["name"]) == corridor else { return nil }
            let entry = RoadMatch(edge: next, direction: direction, fraction: direction == .forward ? 0 : 1, distance: 0)
            guard graph.connected(cursor, entry),
                  let limit = SpeedLimitResolver.resolve(nextWay, direction: direction, at: date, zone: zone) else { return nil }
            if limit != current {
                guard distance >= 15, limit.numeric != nil,
                      !nextWay.tags.keys.contains(where: { $0.hasPrefix("maxspeed") && $0.contains(":conditional") }) else { return nil }
                return RoadDrivingInfo.UpcomingLimit(limit: limit, distance: distance)
            }
            cursor = entry
            distance += next.start.distance(to: next.end)
        }
        return nil
    }

    private func toll(on way: RoadWay, direction: RoadDirection) -> Bool {
        let suffix = direction.rawValue
        guard !way.tags.keys.contains(where: { $0.hasPrefix("toll") && $0.contains(":conditional") }) else { return false }
        return (way.tags["toll:motorcar:\(suffix)"] ?? way.tags["toll:motorcar"] ?? way.tags["toll:\(suffix)"] ?? way.tags["toll"]) == "yes"
    }
}

#if DEBUG
private enum DebugRoadFixture {
    static let enabled = ProcessInfo.processInfo.arguments.contains("--ui-test-road-intelligence")

    static func graph(tile: RoadTile, now: Date) throws -> RoadGraph {
        let timestamp = ISO8601DateFormatter().string(from: now)
        let json = """
        {
          "osm3s": {"timestamp_osm_base": "\(timestamp)"},
          "elements": [
            {"type":"way", "id":-1, "nodes":[-1,-2,-3],
             "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.592,"lon":17.249},{"lat":49.594,"lon":17.249}],
             "tags":{"highway":"residential","name":"Simulation road","maxspeed":"30"}}
          ]
        }
        """
        return try RoadGraph(data: Data(json.utf8), tile: tile, fetchedAt: now)
    }
}
#endif
