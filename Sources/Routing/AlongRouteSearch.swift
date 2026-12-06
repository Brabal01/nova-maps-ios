import Foundation
import MapKit
import Observation

enum RouteSpatial {
    struct Proximity: Equatable {
        let legIndex: Int
        let distance: Double
        let metersFromStart: Double
    }

    private struct Segment {
        let a: GeoPoint
        let b: GeoPoint
        let leg: Int
        let start: Double
        let length: Double
    }

    static func centers(for route: RouteAlternative, limit: Int = 6) -> [GeoPoint] {
        let segments = segments(for: route)
        guard let last = segments.last, limit > 0 else { return [] }
        let length = last.start + last.length
        let count = min(limit, max(1, Int(ceil(length / 3_000))))
        var index = 0
        return (0..<count).compactMap { step in
            let distance = length * (Double(step) + 0.5) / Double(count)
            while index < segments.count - 1, distance > segments[index].start + segments[index].length {
                index += 1
            }
            let segment = segments[index]
            let fraction = (distance - segment.start) / segment.length
            return GeoPoint(latitude: segment.a.latitude + (segment.b.latitude - segment.a.latitude) * fraction,
                            longitude: wrap(segment.a.longitude + wrap(segment.b.longitude - segment.a.longitude) * fraction))
        }
    }

    static func nearest(to point: GeoPoint, on route: RouteAlternative) -> Proximity? {
        nearest(to: point, on: segments(for: route))
    }

    static func filter(_ places: [PlaceResult], on route: RouteAlternative,
                       corridor: Double = 1_200) -> [AlongRoutePlace] {
        let geometry = segments(for: route)
        var seenIDs = Set<String>()
        var unique: [AlongRoutePlace] = []
        for place in places {
            guard let proximity = nearest(to: place.point, on: geometry), proximity.distance <= corridor else { continue }
            if let id = place.item.identifier?.rawValue {
                guard seenIDs.insert(id).inserted else { continue }
            } else if unique.contains(where: {
                $0.place.title.compare(place.title, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame &&
                    $0.place.point.distance(to: place.point) < 35
            }) {
                continue
            }
            unique.append(AlongRoutePlace(place: place, proximity: proximity))
        }
        let closest = unique.sorted { $0.proximity.distance < $1.proximity.distance }.prefix(24)
        return closest.sorted { $0.proximity.metersFromStart < $1.proximity.metersFromStart }
    }

    private static func segments(for route: RouteAlternative) -> [Segment] {
        var segments: [Segment] = []
        var cursor: Double = 0
        for leg in route.legs {
            let points = leg.option.geometry
            for (a, b) in zip(points, points.dropFirst()) {
                let length = a.distance(to: b)
                guard length > 0 else { continue }
                segments.append(Segment(a: a, b: b, leg: leg.index, start: cursor, length: length))
                cursor += length
            }
        }
        return segments
    }

    private static func nearest(to point: GeoPoint, on segments: [Segment]) -> Proximity? {
        var best: Proximity?
        let metersPerDegree = 111_195.0
        let longitudeScale = max(0.00001, cos(point.latitude * .pi / 180)) * metersPerDegree
        for segment in segments {
            let ax = wrap(segment.a.longitude - point.longitude) * longitudeScale
            let ay = (segment.a.latitude - point.latitude) * metersPerDegree
            let dx = wrap(segment.b.longitude - segment.a.longitude) * longitudeScale
            let dy = (segment.b.latitude - segment.a.latitude) * metersPerDegree
            let lengthSquared = dx * dx + dy * dy
            guard lengthSquared > 0 else { continue }
            let t = min(1, max(0, -(ax * dx + ay * dy) / lengthSquared))
            let distance = hypot(ax + t * dx, ay + t * dy)
            if let best, best.distance <= distance { continue }
            best = Proximity(legIndex: segment.leg, distance: distance, metersFromStart: segment.start + t * segment.length)
        }
        return best
    }

    private static func wrap(_ degrees: Double) -> Double {
        if degrees > 180 { return degrees - 360 }
        if degrees < -180 { return degrees + 360 }
        return degrees
    }
}

struct AlongRoutePlace: Identifiable {
    let place: PlaceResult
    let proximity: RouteSpatial.Proximity
    var id: UUID { place.id }
}

@MainActor
protocol NearbyRouteSearchProvider {
    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult]
}

@MainActor @Observable
final class AlongRouteSearchEngine {
    enum Status {
        case idle, loading, found, partial, unavailable
    }

    private struct CacheKey: Hashable {
        let routeID: UUID
        let category: PlaceCategory
    }

    private struct CacheEntry {
        let results: [AlongRoutePlace]
        let status: Status
        let storedAt: Date
        var lastAccessed: Date
    }

    @ObservationIgnored private let provider: any NearbyRouteSearchProvider
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var requestID = UUID()
    @ObservationIgnored private var cache: [CacheKey: CacheEntry] = [:]
    @ObservationIgnored private static let cacheTTL: TimeInterval = 180
    @ObservationIgnored private static let maxCacheEntries = 8

    private(set) var status: Status = .idle
    private(set) var results: [AlongRoutePlace] = []
    private(set) var category: PlaceCategory?

    init(provider: any NearbyRouteSearchProvider) {
        self.provider = provider
    }

    func find(_ category: PlaceCategory, along route: RouteAlternative) {
        reset()
        self.category = category
        let key = CacheKey(routeID: route.id, category: category)
        let now = Date()
        if var cached = cache[key], now.timeIntervalSince(cached.storedAt) < Self.cacheTTL {
            cached.lastAccessed = now
            cache[key] = cached
            self.results = cached.results
            self.status = cached.status
            return
        }

        status = .loading
        let id = requestID
        let centers = RouteSpatial.centers(for: route)
        request = Task { [weak self] in
            guard let self else { return }
            var places: [PlaceResult] = []
            var failures = 0
            let radius = min(6_500, max(1_800, route.distance / Double(max(centers.count, 1)) / 2))
            for center in centers {
                guard !Task.isCancelled, self.requestID == id else { return }
                do {
                    let batch = try await self.provider.nearby(category, center: center, radius: radius)
                    guard !Task.isCancelled, self.requestID == id else { return }
                    if !batch.isEmpty {
                        places += batch
                        // Emit early usable results progressively while remaining centers load.
                        let progressive = RouteSpatial.filter(places, on: route)
                        if !progressive.isEmpty {
                            self.results = progressive
                        }
                    }
                } catch is CancellationError {
                    return
                } catch {
                    failures += 1
                    if (error as? RoutingIssue) == .throttled { break }
                }
            }
            guard !Task.isCancelled, self.requestID == id else { return }
            let finalResults = RouteSpatial.filter(places, on: route)
            let finalStatus: Status = if centers.isEmpty || (failures > 0 && places.isEmpty) {
                .unavailable
            } else {
                failures > 0 ? .partial : .found
            }
            self.results = finalResults
            self.status = finalStatus
            if finalStatus == .found || finalStatus == .partial {
                self.storeInCache(key: key, results: finalResults, status: finalStatus)
            }
        }
    }

    private func storeInCache(key: CacheKey, results: [AlongRoutePlace], status: Status) {
        let now = Date()
        cache = cache.filter { now.timeIntervalSince($0.value.storedAt) < Self.cacheTTL }
        if cache.count >= Self.maxCacheEntries,
           let oldest = cache.min(by: { $0.value.lastAccessed < $1.value.lastAccessed })?.key {
            cache.removeValue(forKey: oldest)
        }
        cache[key] = CacheEntry(results: results, status: status, storedAt: now, lastAccessed: now)
    }

    /// Bounded nearby search used for Apple routes and for nearby/next-stop/destination scopes.
    /// No route geometry or sampled route points are transmitted.
    func findNearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) {
        reset()
        self.category = category
        status = .loading
        let id = requestID
        request = Task { [weak self] in
            guard let self else { return }
            do {
                let places = try await self.provider.nearby(category, center: center,
                                                            radius: max(500, min(8_000, radius)))
                guard !Task.isCancelled, self.requestID == id else { return }
                self.results = places
                    .sorted { $0.point.distance(to: center) < $1.point.distance(to: center) }
                    .prefix(24)
                    .map {
                        AlongRoutePlace(
                            place: $0,
                            proximity: RouteSpatial.Proximity(
                                legIndex: 0,
                                distance: $0.point.distance(to: center),
                                metersFromStart: 0
                            )
                        )
                    }
                self.status = .found
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, self.requestID == id else { return }
                self.status = .unavailable
            }
        }
    }

    func reset() {
        requestID = UUID()
        request?.cancel()
        request = nil
        category = nil
        results = []
        status = .idle
    }
}
