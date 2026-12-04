import Foundation

/// A resolved, route-generation-bound preview entry. It carries the validated maneuver with its
/// instruction, location, lane guidance, signboard, roundabout information and road references.
/// The camera target is attached lazily and cached separately so a swipe never rebuilds the route.
struct ManeuverPreviewSnapshot: Identifiable, Equatable, Sendable {
    let maneuver: NavigationManeuver

    var id: UUID { maneuver.id }
}

/// Bounded local index for Maneuver Preview 4.0.
///
/// The complete upcoming sequence is rebuilt only when the route, the active leg/current maneuver,
/// the coarse offset (when no current maneuver exists) or the road topology changes. Ordinary GPS,
/// traffic, lane, signboard and SwiftUI updates reuse the resolved snapshots. Camera targets are
/// computed from existing geometry and held in a small bounded cache.
@MainActor
final class ManeuverPreviewIndex {
    struct Key: Equatable {
        let routeID: UUID
        let legIndex: Int
        let currentManeuverID: UUID?
        let offsetBucket: Int
        let topologyStamp: Double
        let roadEnabled: Bool
    }

    struct Metrics: Equatable, Sendable {
        var rebuilds = 0
        var targetHits = 0
        var targetMisses = 0
        var cachedTargets = 0
        var lastRebuildMilliseconds: Double = 0
    }

    private(set) var maneuvers: [NavigationManeuver] = []
    private(set) var metrics = Metrics()

    private var geometry: RouteGeometryIndex?
    private var key: Key?
    private var indexByID: [UUID: Int] = [:]
    private var targets: [UUID: ManeuverPreviewCameraTarget] = [:]
    private var targetOrder: [UUID] = []
    static let maximumCachedTargetsForTesting = 12
    private let maximumCachedTargets = ManeuverPreviewIndex.maximumCachedTargetsForTesting
    private let precomputedTargets = 4

    var count: Int { maneuvers.count }

    func reset() {
        maneuvers = []
        geometry = nil
        key = nil
        indexByID.removeAll(keepingCapacity: true)
        targets.removeAll(keepingCapacity: true)
        targetOrder.removeAll(keepingCapacity: true)
        metrics.cachedTargets = 0
    }

    /// Rebuilds the index only when its identity changes. Returns true when a rebuild happened.
    @discardableResult
    func update(routeID: UUID,
                geometry: RouteGeometryIndex,
                legIndex: Int,
                currentOffset: Double,
                currentManeuverID: UUID?,
                topologyStamp: Double,
                roadEnabled: Bool,
                present: (NavigationManeuver) -> NavigationManeuver) -> Bool {
        let offsetBucket = currentManeuverID == nil ? Int(max(0, currentOffset) / 25) : 0
        let newKey = Key(routeID: routeID, legIndex: legIndex,
                         currentManeuverID: currentManeuverID,
                         offsetBucket: offsetBucket,
                         topologyStamp: topologyStamp,
                         roadEnabled: roadEnabled)
        guard newKey != key else { return false }

        let started = Date()
        let raw = ManeuverPreviewController.upcomingManeuvers(
            from: geometry,
            legIndex: legIndex,
            currentOffset: currentOffset,
            currentManeuverID: currentManeuverID
        )
        maneuvers = raw.map(present)
        indexByID.removeAll(keepingCapacity: true)
        for (index, maneuver) in maneuvers.enumerated() {
            indexByID[maneuver.id] = index
        }
        targets.removeAll(keepingCapacity: true)
        targetOrder.removeAll(keepingCapacity: true)
        self.geometry = geometry
        key = newKey
        metrics.rebuilds += 1
        metrics.lastRebuildMilliseconds = Date().timeIntervalSince(started) * 1_000
        metrics.cachedTargets = 0

        for maneuver in maneuvers.prefix(precomputedTargets) {
            _ = target(for: maneuver.id)
        }
        return true
    }

    func maneuver(for id: UUID) -> NavigationManeuver? {
        guard let index = indexByID[id], maneuvers.indices.contains(index) else { return nil }
        return maneuvers[index]
    }

    func index(of id: UUID) -> Int? { indexByID[id] }

    /// Computes the target once per maneuver and keeps only a small window in memory.
    func target(for id: UUID) -> ManeuverPreviewCameraTarget? {
        if let cached = targets[id] {
            metrics.targetHits += 1
            return cached
        }
        guard let index = indexByID[id], maneuvers.indices.contains(index), let geometry else {
            return nil
        }
        metrics.targetMisses += 1
        let target = ManeuverPreviewController.cameraTarget(for: maneuvers[index], geometry: geometry)
        targets[id] = target
        targetOrder.append(id)
        if targetOrder.count > maximumCachedTargets {
            let evicted = targetOrder.removeFirst()
            targets.removeValue(forKey: evicted)
        }
        metrics.cachedTargets = targets.count
        return target
    }

    /// Warms the selected maneuver and the next few entries after a swipe.
    func prepare(around id: UUID, count: Int = 4) {
        guard let start = indexByID[id], maneuvers.indices.contains(start) else { return }
        let end = min(maneuvers.count, start + max(1, count))
        for index in start..<end {
            _ = target(for: maneuvers[index].id)
        }
    }
}
