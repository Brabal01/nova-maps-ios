import CoreLocation
import MapKit
import UIKit

enum SearchCameraStrategy: String, Equatable, Encodable, Sendable {
    case keepCurrent
    case focusPoint
    case fitLocalCluster
    case fitExplicitLocality
    case fitRegionOrCountry
}

struct SearchCameraDecision: Equatable, Sendable {
    let id: UUID
    let strategy: SearchCameraStrategy
    let reason: String
    let targetPoints: [GeoPoint]
    let minimumSpanMeters: Double
    let maximumSpanMeters: Double?
    let focusPoint: GeoPoint?
    let autoSelectSingleResult: Bool

    init(
        id: UUID = UUID(),
        strategy: SearchCameraStrategy,
        reason: String,
        targetPoints: [GeoPoint] = [],
        minimumSpanMeters: Double = 500,
        maximumSpanMeters: Double? = nil,
        focusPoint: GeoPoint? = nil,
        autoSelectSingleResult: Bool = false
    ) {
        self.id = id
        self.strategy = strategy
        self.reason = reason
        self.targetPoints = targetPoints
        self.minimumSpanMeters = minimumSpanMeters
        self.maximumSpanMeters = maximumSpanMeters
        self.focusPoint = focusPoint
        self.autoSelectSingleResult = autoSelectSingleResult
    }
}

/// Separates full search results from locally relevant results and camera framing targets.
/// Distant results are NEVER deleted from `allResults`.
struct SearchSpatialPartition {
    let allResults: [PlaceResult]
    let inAreaResults: [PlaceResult]
    let nearbyResults: [PlaceResult]
    let distantResults: [PlaceResult]
    let cameraTargets: [PlaceResult]
    let clusters: [[PlaceResult]]
    let filteredOutlierCount: Int

    var hasDistantOutliers: Bool {
        !distantResults.isEmpty && (!inAreaResults.isEmpty || !nearbyResults.isEmpty)
    }

    var localCount: Int {
        inAreaResults.count + nearbyResults.count
    }
}

/// Outlier Detection 2.0 & geographical cluster analyzer.
/// Works for 1, 2, or N results, border towns, global chains, and across the International Date Line.
enum SearchSpatialAnalyzer {
    /// Maximum automatic local radius (meters) for local categories/chains so a continent-zoomed map
    /// never becomes an artificial giant cap.
    static let defaultLocalRadiusMeters: Double = 22_000
    static let maxLocalClusterRadiusMeters: Double = 35_000
    static let countryScaleLatitudeDelta: CLLocationDegrees = 0.45

    static func partition(
        results: [PlaceResult],
        parsed: ParsedSearchQuery,
        viewport: MKCoordinateRegion,
        userLocation: GeoPoint?
    ) -> SearchSpatialPartition {
        guard !results.isEmpty else {
            return SearchSpatialPartition(
                allResults: [], inAreaResults: [], nearbyResults: [],
                distantResults: [], cameraTargets: [], clusters: [], filteredOutlierCount: 0
            )
        }

        let contextAnchor = resolveContextAnchor(viewport: viewport, userLocation: userLocation)
        let clusterRadius: Double = switch parsed.intent {
        case .regionOrCountry: 450_000
        case .city: 35_000
        case .categoryInCity, .chainInCity: 28_000
        default: 22_000
        }
        let clusters = buildClusters(results, linkDistanceMeters: clusterRadius)

        // Classify results relative to the active viewport & local context.
        let isWideViewport = viewport.span.latitudeDelta > countryScaleLatitudeDelta
        var inArea: [PlaceResult] = []
        var nearby: [PlaceResult] = []
        var distant: [PlaceResult] = []

        for place in results {
            let distToAnchor = contextAnchor.map { place.point.distance(to: $0) } ?? 0
            let insideViewport = !isWideViewport && contains(place.point, in: viewport, marginFactor: 1.05)
            if insideViewport {
                inArea.append(place)
            } else if distToAnchor <= maxLocalClusterRadiusMeters {
                nearby.append(place)
            } else {
                distant.append(place)
            }
        }

        // Choose camera targets according to search intent without ever removing items from `allResults`.
        let cameraTargets: [PlaceResult]
        switch parsed.intent {
        case .visibleArea:
            cameraTargets = inArea.isEmpty ? nearby : inArea

        case .localCategory, .localChain:
            let localCandidates = inArea + nearby
            if !localCandidates.isEmpty {
                // Keep only the local cluster closest to the active context anchor (rejects foreign outliers even with 2 results!).
                let localClusters = buildClusters(localCandidates, linkDistanceMeters: defaultLocalRadiusMeters)
                let chosen = selectBestLocalCluster(localClusters, anchor: contextAnchor)
                cameraTargets = trimOutliers(chosen, maxRadiusMeters: defaultLocalRadiusMeters)
            } else {
                // Zero local results: do NOT force camera to a distant country.
                cameraTargets = []
            }

        case .categoryInCity, .chainInCity:
            if let locality = parsed.explicitLocality {
                let matching = results.filter { matchesLocality($0, root: locality) }
                if !matching.isEmpty {
                    let matchedClusters = buildClusters(matching, linkDistanceMeters: 28_000)
                    cameraTargets = matchedClusters.max(by: { $0.count < $1.count }) ?? matching
                } else {
                    cameraTargets = clusters.first ?? Array(results.prefix(15))
                }
            } else {
                cameraTargets = clusters.first ?? Array(results.prefix(15))
            }

        case .coordinates, .specificAddress, .specificPlace, .distantExplicit:
            cameraTargets = results.first.map { [$0] } ?? []

        case .city:
            if let top = results.first {
                let sameCity = results.filter { $0.point.distance(to: top.point) <= 35_000 }
                cameraTargets = sameCity.isEmpty ? [top] : sameCity
            } else {
                cameraTargets = []
            }

        case .regionOrCountry:
            cameraTargets = Array(results.prefix(25))
        }

        let targetIDs = Set(cameraTargets.map(\.id))
        let filteredOutliers: Int
        if parsed.intent.isLocalBiased {
            let distantIDs = Set(distant.map(\.id))
            let localTargetCount = cameraTargets.filter { !distantIDs.contains($0.id) }.count
            filteredOutliers = distant.count + max(0, (inArea.count + nearby.count) - localTargetCount)
        } else {
            filteredOutliers = results.filter { !targetIDs.contains($0.id) }.count
        }

        return SearchSpatialPartition(
            allResults: results,
            inAreaResults: inArea,
            nearbyResults: nearby,
            distantResults: distant,
            cameraTargets: cameraTargets,
            clusters: clusters,
            filteredOutlierCount: max(0, filteredOutliers)
        )
    }

    /// Resolves the geographic context anchor:
    /// - Respects manual map pan (`viewport.center`) when user is browsing another city (e.g. viewing Prague while physically in Olomouc).
    /// - Uses `userLocation` only when it is inside the current viewport AND the viewport is zoomed out to country/continent scale.
    static func resolveContextAnchor(viewport: MKCoordinateRegion, userLocation: GeoPoint?) -> GeoPoint? {
        let viewportCenter = GeoPoint(coordinate: viewport.center)
        let isWideViewport = viewport.span.latitudeDelta > countryScaleLatitudeDelta
        if isWideViewport, let userLocation, contains(userLocation, in: viewport, marginFactor: 1.0) {
            return userLocation
        }
        return viewportCenter ?? userLocation
    }

    /// The anchor for the result ranking.
    ///
    /// The ranking follows the user's position whenever it is inside the viewport, so a cached
    /// result is re-ranked for a moved user instead of keeping the provider order. The camera
    /// keeps the viewport centre, so the map never jumps while the user moves.
    static func rankingAnchor(viewport: MKCoordinateRegion, userLocation: GeoPoint?) -> GeoPoint? {
        if let userLocation, contains(userLocation, in: viewport, marginFactor: 1.0) {
            return userLocation
        }
        return resolveContextAnchor(viewport: viewport, userLocation: userLocation)
    }

    /// Distance-based single-linkage clustering safe across the International Date Line.
    static func buildClusters(_ results: [PlaceResult], linkDistanceMeters: Double) -> [[PlaceResult]] {
        guard !results.isEmpty else { return [] }
        var visited = Array(repeating: false, count: results.count)
        var clusters: [[PlaceResult]] = []

        for i in results.indices where !visited[i] {
            var cluster: [PlaceResult] = []
            var queue: [Int] = [i]
            visited[i] = true
            var head = 0
            while head < queue.count {
                let current = queue[head]
                head += 1
                cluster.append(results[current])
                for j in results.indices where !visited[j] {
                    if results[current].point.distance(to: results[j].point) <= linkDistanceMeters {
                        visited[j] = true
                        queue.append(j)
                    }
                }
            }
            clusters.append(cluster)
        }
        return clusters
    }

    /// Rejects distant outliers even for 2-point sets relative to an anchor, using medoid/anchor distance.
    static func filterOutlierPoints(
        _ points: [GeoPoint],
        contextAnchor: GeoPoint? = nil,
        maxRadiusMeters: Double = defaultLocalRadiusMeters
    ) -> [GeoPoint] {
        let ranked = Array(points.prefix(40))
        guard ranked.count >= 2 else { return ranked }

        // If we have an explicit context anchor (viewport/user), reject points far beyond local radius when local points exist.
        if let anchor = contextAnchor {
            let local = ranked.filter { anchor.distance(to: $0) <= maxRadiusMeters }
            if !local.isEmpty {
                return local
            }
        }

        // For exactly 2 points with no anchor: if they are wildly separated (> maxRadiusMeters * 2),
        // prefer the highest-ranked (first) result so 2 far-apart results NEVER zoom out to Europe!
        if ranked.count == 2 {
            let separation = ranked[0].distance(to: ranked[1])
            return separation > maxRadiusMeters * 2 ? [ranked[0]] : ranked
        }

        // For 3+ points: pick the largest tight geographic cluster (or highest-ranked cluster on tie).
        var visited = Array(repeating: false, count: ranked.count)
        var bestCluster: [GeoPoint] = []
        for i in ranked.indices where !visited[i] {
            var cluster: [GeoPoint] = []
            var queue = [i]
            visited[i] = true
            var head = 0
            while head < queue.count {
                let idx = queue[head]
                head += 1
                cluster.append(ranked[idx])
                for j in ranked.indices where !visited[j] {
                    if ranked[idx].distance(to: ranked[j]) <= maxRadiusMeters {
                        visited[j] = true
                        queue.append(j)
                    }
                }
            }
            if cluster.count > bestCluster.count {
                bestCluster = cluster
            }
        }
        return bestCluster.isEmpty ? [ranked[0]] : bestCluster
    }

    static func contains(_ point: GeoPoint, in region: MKCoordinateRegion, marginFactor: Double = 1.0) -> Bool {
        let halfLat = max(0.0001, region.span.latitudeDelta * 0.5 * marginFactor)
        let halfLon = max(0.0001, region.span.longitudeDelta * 0.5 * marginFactor)
        let lonDiff = abs((point.longitude - region.center.longitude).truncatingRemainder(dividingBy: 360))
        let wrappedLon = min(lonDiff, 360 - lonDiff)
        return abs(point.latitude - region.center.latitude) <= halfLat && wrappedLon <= halfLon
    }

    private static func selectBestLocalCluster(_ clusters: [[PlaceResult]], anchor: GeoPoint?) -> [PlaceResult] {
        guard !clusters.isEmpty else { return [] }
        guard let anchor else {
            return clusters.max(by: { $0.count < $1.count }) ?? clusters[0]
        }
        return clusters.max { lhs, rhs in
            let lMinDist = lhs.map { $0.point.distance(to: anchor) }.min() ?? .infinity
            let rMinDist = rhs.map { $0.point.distance(to: anchor) }.min() ?? .infinity
            let lScore = Double(min(lhs.count, 10)) * 3_500 - lMinDist
            let rScore = Double(min(rhs.count, 10)) * 3_500 - rMinDist
            return lScore < rScore
        } ?? clusters[0]
    }

    private static func trimOutliers(_ places: [PlaceResult], maxRadiusMeters: Double) -> [PlaceResult] {
        guard places.count >= 2 else { return places }
        let medoid = places.min { a, b in
            places.reduce(0) { $0 + a.point.distance(to: $1.point) } <
                places.reduce(0) { $0 + b.point.distance(to: $1.point) }
        } ?? places[0]
        let trimmed = places.filter { medoid.point.distance(to: $0.point) <= maxRadiusMeters }
        return trimmed.isEmpty ? [places[0]] : trimmed
    }

    private static func matchesLocality(_ place: PlaceResult, root: String) -> Bool {
        let haystacks = [
            place.item.placemark.locality,
            place.item.placemark.subAdministrativeArea,
            place.item.placemark.administrativeArea,
            place.shortAddress,
            place.subtitle,
            place.title
        ].compactMap { $0 }.map(SearchIntentParser.normalize)
        return haystacks.contains { $0.contains(root) }
    }
}

/// Coordinates intelligent, intent-aware map camera transitions for Search Experience 3.0.
enum SearchCameraController {
    static func planCamera(
        partition: SearchSpatialPartition,
        parsed: ParsedSearchQuery,
        currentRegion: MKCoordinateRegion,
        movedWhileSearching: Bool,
        inVisibleAreaSearch: Bool
    ) -> SearchCameraDecision {
        if movedWhileSearching {
            return SearchCameraDecision(strategy: .keepCurrent, reason: "manualPanDuringLoad")
        }
        if inVisibleAreaSearch || parsed.intent == .visibleArea {
            return SearchCameraDecision(strategy: .keepCurrent, reason: "searchThisArea")
        }
        guard !partition.allResults.isEmpty else {
            return SearchCameraDecision(strategy: .keepCurrent, reason: "noResults")
        }

        let isWideViewport = currentRegion.span.latitudeDelta > SearchSpatialAnalyzer.countryScaleLatitudeDelta

        switch parsed.intent {
        case .coordinates, .specificAddress:
            guard let target = partition.cameraTargets.first ?? partition.allResults.first else {
                return SearchCameraDecision(strategy: .keepCurrent, reason: "noTarget")
            }
            return SearchCameraDecision(
                strategy: .focusPoint,
                reason: parsed.intent == .coordinates ? "coordinatesFocus" : "addressFocus",
                targetPoints: [target.point],
                minimumSpanMeters: 480,
                maximumSpanMeters: 900,
                focusPoint: target.point,
                autoSelectSingleResult: true
            )

        case .specificPlace, .distantExplicit:
            guard let target = partition.cameraTargets.first ?? partition.allResults.first else {
                return SearchCameraDecision(strategy: .keepCurrent, reason: "noTarget")
            }
            // If there are multiple distant clusters with ambiguous match and no strong top match, keep camera.
            let isStrongTop = SearchIntentParser.isStrongTitleMatch(target.title, query: parsed.normalizedQuery)
                || partition.allResults.count == 1
                || partition.inAreaResults.contains(where: { $0.id == target.id })
            if !isStrongTop && partition.clusters.count > 1 && partition.inAreaResults.isEmpty {
                return SearchCameraDecision(strategy: .keepCurrent, reason: "ambiguousClusters")
            }
            return SearchCameraDecision(
                strategy: .focusPoint,
                reason: parsed.intent == .distantExplicit ? "explicitDistantPlace" : "specificPlaceFocus",
                targetPoints: [target.point],
                minimumSpanMeters: 520,
                maximumSpanMeters: 1_200,
                focusPoint: target.point,
                autoSelectSingleResult: partition.allResults.count == 1 || isStrongTop
            )

        case .localCategory, .localChain:
            guard !partition.cameraTargets.isEmpty else {
                // Zero local results (only distant outliers): keep current camera!
                return SearchCameraDecision(strategy: .keepCurrent, reason: "noLocalMatchPreservedCamera")
            }
            // Q2 rule: If relevant local results are ALREADY comfortably visible inside the current city/local viewport,
            // do NOT change the user's zoom!
            if !isWideViewport {
                let visibleTargets = partition.cameraTargets.filter {
                    SearchSpatialAnalyzer.contains($0.point, in: currentRegion, marginFactor: 0.85)
                }
                if visibleTargets.count >= min(2, partition.cameraTargets.count) {
                    return SearchCameraDecision(
                        strategy: .keepCurrent,
                        reason: "alreadyVisibleInViewport",
                        targetPoints: partition.cameraTargets.map(\.point)
                    )
                }
            }
            return SearchCameraDecision(
                strategy: .fitLocalCluster,
                reason: isWideViewport ? "localClusterFromWideViewport" : "fitLocalCluster",
                targetPoints: partition.cameraTargets.map(\.point),
                minimumSpanMeters: 900,
                maximumSpanMeters: SearchSpatialAnalyzer.defaultLocalRadiusMeters,
                focusPoint: nil,
                autoSelectSingleResult: false
            )

        case .categoryInCity, .chainInCity:
            guard !partition.cameraTargets.isEmpty else {
                return SearchCameraDecision(strategy: .keepCurrent, reason: "noCityMatch")
            }
            return SearchCameraDecision(
                strategy: .fitExplicitLocality,
                reason: "explicitCitySearch",
                targetPoints: partition.cameraTargets.map(\.point),
                minimumSpanMeters: 1_400,
                maximumSpanMeters: 35_000,
                focusPoint: nil,
                autoSelectSingleResult: false
            )

        case .city:
            let points = partition.cameraTargets.map(\.point)
            guard !points.isEmpty else {
                return SearchCameraDecision(strategy: .keepCurrent, reason: "noCityPoints")
            }
            return SearchCameraDecision(
                strategy: .fitExplicitLocality,
                reason: "citySearch",
                targetPoints: points,
                minimumSpanMeters: 4_500,
                maximumSpanMeters: 45_000,
                focusPoint: points.first,
                autoSelectSingleResult: false
            )

        case .regionOrCountry:
            let points = partition.cameraTargets.map(\.point)
            guard !points.isEmpty else {
                return SearchCameraDecision(strategy: .keepCurrent, reason: "noRegionPoints")
            }
            return SearchCameraDecision(
                strategy: .fitRegionOrCountry,
                reason: "regionOrCountrySearch",
                targetPoints: points,
                minimumSpanMeters: 40_000,
                maximumSpanMeters: nil,
                focusPoint: nil,
                autoSelectSingleResult: false
            )

        case .visibleArea:
            return SearchCameraDecision(strategy: .keepCurrent, reason: "searchThisArea")
        }
    }

    @MainActor
    static func apply(_ decision: SearchCameraDecision, to map: MKMapView, animated: Bool = true,
                      maximumSpanOverrideMeters: Double? = nil) {
        guard decision.strategy != .keepCurrent else { return }
        guard map.bounds.width > 80, map.bounds.height > 80 else { return }
        let coords = decision.targetPoints.isEmpty ? (decision.focusPoint.map { [$0] } ?? []) : decision.targetPoints
        guard let first = coords.first else { return }

        let mapPoints = coords.map { MKMapPoint($0.coordinate) }.filter { $0.x.isFinite && $0.y.isFinite }
        guard let origin = mapPoints.first else { return }

        let circumference = MKMapRect.world.size.width
        let xs = mapPoints.map { point -> Double in
            let offset = point.x - origin.x
            if offset > circumference / 2 { return point.x - circumference }
            if offset < -circumference / 2 { return point.x + circumference }
            return point.x
        }
        let ys = mapPoints.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return }

        let rawRect = MKMapRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))

        let top = max(map.layoutMargins.top + map.safeAreaInsets.top + 20,
                      min(96, max(map.safeAreaInsets.top + 16, map.bounds.height * 0.14)))
        let trailing = min(76, map.bounds.width * 0.18)
        let bottom = max(map.layoutMargins.bottom + map.safeAreaInsets.bottom + 24,
                         min(72, map.bounds.height * 0.22))
        let padding = MapGeometrySafety.safeEdgePadding(
            top: top, left: 24, bottom: bottom, right: trailing, bounds: map.bounds.size
        )

        // `setVisibleMapRect(_:edgePadding:)` fits the rect into the *padded* viewport, so the span the
        // user actually sees is larger than the rect by this factor. With the results panel settled the
        // bottom padding dominates and the factor approaches ~1.9×, which previously multiplied every
        // `maximumSpanMeters` cap. Pre-compensating makes the cap apply to the rendered viewport.
        let inflation = Self.edgePaddingInflation(bounds: map.bounds.size, padding: padding)
        let allowedMaximum = maximumSpanOverrideMeters ?? decision.maximumSpanMeters

        guard let safeRect = MapGeometrySafety.safeMapRect(
            rawRect,
            minimumMeters: decision.minimumSpanMeters / inflation,
            maximumMeters: allowedMaximum.map { $0 / inflation },
            atLatitude: first.latitude
        ) else { return }

        map.setVisibleMapRect(
            safeRect,
            edgePadding: padding,
            animated: animated && !UIAccessibility.isReduceMotionEnabled
        )
    }

    /// One-shot pan-only correction for results that are technically inside the map but hidden
    /// behind the results sheet (or above the top chrome). Zoom, heading and pitch are preserved.
    /// Returns `true` only when the camera was actually moved.
    @MainActor
    static func revealSearchResults(
        points: [GeoPoint],
        selected: GeoPoint?,
        on map: MKMapView,
        animated: Bool
    ) -> Bool {
        guard map.bounds.width > 80, map.bounds.height > 80, !points.isEmpty else { return false }
        let usable = SearchMapMarkerLayout.usableMapRect(
            viewportSize: map.bounds.size,
            topInset: map.layoutMargins.top + map.safeAreaInsets.top + 8,
            bottomInset: map.layoutMargins.bottom + map.safeAreaInsets.bottom + 8
        )
        guard usable.height > 80 else { return false }

        let screens = points.map { map.convert($0.coordinate, toPointTo: map) }
        if let selected {
            let selectedScreen = map.convert(selected.coordinate, toPointTo: map)
            if usable.contains(selectedScreen) { return false }
        } else if screens.contains(where: { usable.contains($0) }) {
            return false
        }

        let usableCenter = CGPoint(x: usable.midX, y: usable.midY)
        let targetScreen: CGPoint
        if let selected {
            targetScreen = map.convert(selected.coordinate, toPointTo: map)
        } else {
            // Prefer an already on-screen marker closest to the unobstructed centre. Results that
            // are entirely off-screen must not drag the camera to a distant country/outlier.
            let onScreen = screens.filter { map.bounds.insetBy(dx: -24, dy: -24).contains($0) }
            guard let anchor = onScreen.min(by: {
                hypot(Double($0.x - usableCenter.x), Double($0.y - usableCenter.y)) <
                    hypot(Double($1.x - usableCenter.x), Double($1.y - usableCenter.y))
            }) else { return false }
            targetScreen = anchor
        }
        guard targetScreen.x.isFinite, targetScreen.y.isFinite else { return false }

        let targetCoordinate = map.convert(targetScreen, toCoordinateFrom: map)
        let desiredCoordinate = map.convert(usableCenter, toCoordinateFrom: map)
        let targetPoint = MKMapPoint(targetCoordinate)
        let desiredPoint = MKMapPoint(desiredCoordinate)
        let camera = map.camera
        let currentPoint = MKMapPoint(camera.centerCoordinate)
        let shifted = MKMapPoint(x: currentPoint.x + (targetPoint.x - desiredPoint.x),
                                 y: currentPoint.y + (targetPoint.y - desiredPoint.y))
        guard shifted.x.isFinite, shifted.y.isFinite else { return false }
        let coordinate = shifted.coordinate
        guard coordinate.latitude.isFinite, coordinate.longitude.isFinite,
              abs(coordinate.latitude) < 85, abs(coordinate.longitude) < 180 else { return false }
        camera.centerCoordinate = coordinate
        map.setCamera(camera, animated: animated && !UIAccessibility.isReduceMotionEnabled)
        return true
    }

    /// How much larger the rendered span is than the requested `MKMapRect`, given MapKit's edge
    /// padding. `1` means the rect is drawn 1:1; `1.86` means the user sees 86% more map than asked.
    static func edgePaddingInflation(bounds: CGSize, padding: UIEdgeInsets) -> Double {
        guard bounds.width > 0, bounds.height > 0,
              bounds.width.isFinite, bounds.height.isFinite else { return 1 }
        let usableWidth = max(1, bounds.width - padding.left - padding.right)
        let usableHeight = max(1, bounds.height - padding.top - padding.bottom)
        let factor = max(bounds.width / usableWidth, bounds.height / usableHeight)
        return factor.isFinite ? max(1, factor) : 1
    }
}
