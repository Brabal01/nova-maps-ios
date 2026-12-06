import MapKit
import OSLog
import UIKit

struct RouteMapMarker: Equatable {
    enum Kind: Equatable {
        case start, finish, stop(Int), candidate, nearby(UUID), roadCamera, transitStop
        case transitPlace(TransitStopSummary)
        case routeBubble(routeID: UUID, duration: String, subtitle: String?, isSelected: Bool)
        case trafficIncident(severity: TrafficSeverity, delayText: String?)
        case maneuverStreetLabel(name: String, roadRef: String?)
        case roadObject(RoadObject.Kind, passed: Bool)
        case enforcement(id: String, kind: SpeedCameraEncounter.Kind, role: SpeedEnforcementMarker.Role, passed: Bool)
        case radar(RadarEnforcementMarker)
        case maneuverPreview(kind: NavigationManeuver.Kind, exitNumber: Int?)
        case parkedCar
    }

    let point: GeoPoint
    let title: String
    let kind: Kind
}

extension RouteMapMarker.Kind {
    var isRadar: Bool {
        if case .radar = self { return true }
        return false
    }

    var isTransitPlace: Bool {
        if case .transitPlace = self { return true }
        return false
    }
}

struct RouteMapContent: Equatable {
    struct Path: Equatable {
        enum Style: Equatable {
            case selected, driving, selectedTrafficCorridor, alternative, partial, traveled, walking, cycling, transit(hexColor: String?)
            /// Native overlay covering the inner route width on a measured congestion segment.
            case trafficBand(severity: TrafficSeverity)

            var zRank: Int {
                switch self {
                case .alternative: 0
                case .partial, .selected, .driving, .selectedTrafficCorridor, .cycling, .walking, .transit: 1
                case .trafficBand: 2
                case .traveled: 3
                }
            }
        }

        let id: UUID
        let geometry: [[GeoPoint]]
        let style: Style
    }

    var paths: [Path] = []
    var markers: [RouteMapMarker] = []
    var drivingPaint: [UUID: [DrivingRoutePaint]] = [:]
}

extension RouteMapContent {
    /// Converts the traffic paint into ordinary, stable native overlay paths: one per congestion
    /// band plus the traveled prefix. Geometry is rebuilt only when the paint actually changes,
    /// because every band keeps a deterministic ID derived from the route, leg and segment.
    mutating func appendDrivingBands(routeID: UUID, paints: [DrivingRoutePaint]) {
        for (legIndex, paint) in paints.enumerated() {
            for slice in paint.congestion where slice.points.count >= 2 {
                paths.append(Path(
                    id: Self.stableBandID("band|\(routeID.uuidString)|\(legIndex)|\(slice.id.uuidString)"),
                    geometry: [slice.points],
                    style: .trafficBand(severity: slice.severity)
                ))
            }
            if paint.traveled.count >= 2 {
                paths.append(Path(
                    id: Self.stableBandID("traveled|\(routeID.uuidString)|\(legIndex)"),
                    geometry: [paint.traveled],
                    style: .traveled
                ))
            }
        }
    }

    private static func stableBandID(_ seed: String) -> UUID {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        var bytes = [UInt8](repeating: 0, count: 16)
        for index in 0..<8 {
            bytes[index] = UInt8((hash >> (index * 8)) & 0xFF)
            bytes[index + 8] = UInt8(((hash &* 0x9E3779B97F4A7C15) >> (index * 8)) & 0xFF)
        }
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

struct RouteRenderDiagnostics: Equatable, Encodable, Sendable {
    var geometryPointCount: Int = 0
    var activeOverlayCount: Int = 0
    var registeredOverlayCount: Int = 0
    var renderersCreated: Int = 0
    var missingRendererHits: Int = 0
    var invalidGeometrySegments: Int = 0
    var duplicateIDConflicts: Int = 0
    var desyncRepairs: Int = 0
    var activeProvider: String = "none"
    var renderState: String = "idle"
    var trafficRenderState: String = "disabled"
    var trafficSource: String = "none"
    var trafficSegmentCount: Int = 0
    var roadObjectAnnotationCount: Int = 0
    var lastRemovalReason: String? = nil
    var lastReplacementReason: String? = nil
    var lastUpdated: TimeInterval = 0
}

/// Centralized route styling specification ensuring uniform full-width traffic segments,
/// continuous solid walking routes, and consistent contrast across standard/satellite/hybrid basemaps.
enum RouteStyleSpec {
    static let drivingFillWidth: CGFloat = 8.5
    static let drivingBandWidth: CGFloat = 9.5
    static let drivingCasingWidth: CGFloat = 13.0
    static let translucentCorridorOuterWidth: CGFloat = 13.0
    static let translucentCorridorFillWidth: CGFloat = 8.5
    static let walkingFillWidth: CGFloat = 7.5
    static let walkingCasingWidth: CGFloat = 11.0
    static let cyclingFillWidth: CGFloat = 7.5
    static let cyclingCasingWidth: CGFloat = 11.5
    static let transitFillWidth: CGFloat = 7.5
    static let transitCasingWidth: CGFloat = 11.5
    static let alternativeFillWidth: CGFloat = 6.0
    static let alternativeCasingWidth: CGFloat = 9.5

    static let drivingBlue = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.141, green: 0.847, blue: 0.980, alpha: 1.0) // #24D8FA cyan in dark mode (Ref 08)
            : UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1.0) // #0648F6 rich blue in light mode (Ref 02/03)
    }
    static let drivingCasingBlue = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.722, green: 0.957, blue: 1.000, alpha: 0.80) // pale cyan glow casing
            : UIColor(red: 0.008, green: 0.184, blue: 0.659, alpha: 0.90)
    }
    static let drivingTranslucentFallbackBlue = UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 0.64)
    static let walkingCyan = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.141, green: 0.847, blue: 0.980, alpha: 1.0) // #24D8FA luminous cyan in dark mode
            : UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1.0) // #0648F6 solid Aurora blue in light mode
    }
    static let walkingCasingCyan = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.722, green: 0.957, blue: 1.000, alpha: 0.78)
            : UIColor(red: 0.008, green: 0.184, blue: 0.659, alpha: 0.86)
    }
    static let cyclingEmerald = UIColor(red: 0.06, green: 0.72, blue: 0.50, alpha: 1.0)
    static let cyclingCasingEmerald = UIColor(red: 0.02, green: 0.42, blue: 0.30, alpha: 0.65)
    static let transitMint = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.196, green: 0.961, blue: 0.816, alpha: 1.0) // #32F5D0 (Ref 04)
            : UIColor(red: 0.000, green: 0.490, blue: 0.396, alpha: 1.0) // #007D65
    }
}

// V6.4.1: the previous `TranslucentTrafficCorridorRenderer` and `SegmentedDrivingRouteRenderer`
// custom `draw(_:zoomScale:in:)` implementations were removed from the application target after
// physical-device breadcrumbs stopped at `route.renderer.create.driving`. Every driving/corridor
// route is now drawn exclusively by MapKit's own `MKPolylineRenderer` over separate casing and
// fill polylines, so no route code path allocates a transparency layer or a custom CGContext.

final class RouteMarkerAnnotation: NSObject, MKAnnotation {
    let descriptor: RouteMapMarker
    let coordinate: CLLocationCoordinate2D
    let title: String?

    init(_ descriptor: RouteMapMarker) {
        self.descriptor = descriptor
        coordinate = descriptor.point.coordinate
        title = descriptor.title
        super.init()
    }
}

@MainActor
final class RouteOverlayManager {
    private struct DrawnLine {
        let path: RouteMapContent.Path
        let line: MKPolyline
        let isCasing: Bool
        let legIndex: Int
    }

    private var content = RouteMapContent()
    private var lines: [DrawnLine] = []
    private var lineRegistry: [ObjectIdentifier: DrawnLine] = [:]
    private var annotations: [RouteMarkerAnnotation] = []
    private var lastMapStyle: MapStyle = .standard
    private var drivingPaint: [UUID: [DrivingRoutePaint]] = [:]
    private(set) var diagnostics = RouteRenderDiagnostics()
    private(set) var updateReconciliations = 0

    var overlayAccessibilitySummary: String {
        guard diagnostics.activeOverlayCount > 0 else { return "none" }
        return "visible:\(diagnostics.activeOverlayCount):renderers:\(diagnostics.renderersCreated):missing:\(diagnostics.missingRendererHits)"
    }

    func update(on map: MKMapView, content newContent: RouteMapContent,
                mapStyle: MapStyle = .standard, provider: RoutingProviderKind? = nil,
                trafficState: TrafficRenderState = .disabled,
                trafficSource: TrafficDataSource = .none,
                reason: String? = nil) {
        let styleChanged = mapStyle != lastMapStyle
        let providerMatches = provider == nil || diagnostics.activeProvider == provider?.rawValue
        let trafficMatches = diagnostics.trafficRenderState == trafficState.rawValue &&
            diagnostics.trafficSource == trafficSource.rawValue
        // Fast-path no-op: when route paths, markers, style, and traffic metadata are unchanged,
        // avoid per-tick MKMapView overlay/annotation scans. Desync recovery runs on config/foreground changes.
        if !styleChanged && reason == nil && providerMatches && trafficMatches && content == newContent {
            return
        }

        let signpostID = NovaSignposts.map.makeSignpostID()
        let interval = NovaSignposts.map.beginInterval("RouteOverlayUpdate", id: signpostID)
        defer { NovaSignposts.map.endInterval("RouteOverlayUpdate", interval) }
        updateReconciliations += 1

        lastMapStyle = mapStyle

        if let provider {
            diagnostics.activeProvider = provider.rawValue
        }
        diagnostics.trafficRenderState = trafficState.rawValue
        diagnostics.trafficSource = trafficSource.rawValue

        let pathsChanged = content.paths != newContent.paths
        let hasDesync = (pathsChanged || styleChanged || reason != nil) ? detectDesync(on: map) : false
        drivingPaint = newContent.drivingPaint

        if pathsChanged || styleChanged || hasDesync {
            let effectiveReason: String
            if hasDesync {
                diagnostics.desyncRepairs += 1
                effectiveReason = "desync-repair"
            } else if styleChanged {
                effectiveReason = "map-style-change"
            } else if let reason {
                effectiveReason = reason
            } else if newContent.paths.isEmpty && !content.paths.isEmpty {
                effectiveReason = "cleared"
            } else {
                effectiveReason = "route-update"
            }
            reconcilePaths(on: map, newPaths: newContent.paths, forceRebuild: styleChanged || hasDesync, reason: effectiveReason)
        }

        if content.markers != newContent.markers {
            var reusable = Dictionary(grouping: annotations) { $0.descriptor.point }
            var added: [RouteMarkerAnnotation] = []
            annotations = newContent.markers.map { marker in
                if let index = reusable[marker.point]?.firstIndex(where: { $0.descriptor == marker }),
                   let existing = reusable[marker.point]?.remove(at: index) {
                    return existing
                }
                let annotation = RouteMarkerAnnotation(marker)
                added.append(annotation)
                return annotation
            }
            map.removeAnnotations(reusable.values.flatMap { $0 })
            map.addAnnotations(added)
            diagnostics.roadObjectAnnotationCount = newContent.markers.count { marker in
                if case .roadObject = marker.kind { return true }
                return false
            }
        }

        content = newContent
        refreshDiagnostics(on: map, paths: newContent.paths)
    }

    /// Verifies that every registered polyline and annotation is still present on MKMapView
    /// (e.g. after basemap change, 2D/3D toggle, trait change, or foreground return — audit F-015).
    func verifySynchronization(on map: MKMapView) {
        if !content.paths.isEmpty && detectDesync(on: map) {
            diagnostics.desyncRepairs += 1
            reconcilePaths(on: map, newPaths: content.paths, forceRebuild: true, reason: "foreground-or-config-resync")
            refreshDiagnostics(on: map, paths: content.paths)
        }
        if !annotations.isEmpty {
            let liveAnnotations = Set(map.annotations.map { ObjectIdentifier($0 as AnyObject) })
            let missing = annotations.filter { !liveAnnotations.contains(ObjectIdentifier($0)) }
            if !missing.isEmpty {
                diagnostics.desyncRepairs += 1
                map.addAnnotations(missing)
            }
        }
    }

    private func detectDesync(on map: MKMapView) -> Bool {
        guard !lines.isEmpty else { return false }
        let liveIDs = Set(map.overlays.map { ObjectIdentifier($0 as AnyObject) })
        return lines.contains { !liveIDs.contains(ObjectIdentifier($0.line)) }
    }

    /// Deterministically deduplicates paths with conflicting IDs so duplicate inputs never crash (audit F-014).
    private func deduplicatePaths(_ paths: [RouteMapContent.Path]) -> [RouteMapContent.Path] {
        var uniqueByID: [UUID: RouteMapContent.Path] = [:]
        var order: [UUID] = []
        order.reserveCapacity(paths.count)
        var conflicts = 0
        for path in paths {
            if let existing = uniqueByID[path.id] {
                conflicts += 1
                if path.style.zRank >= existing.style.zRank {
                    uniqueByID[path.id] = path
                }
            } else {
                uniqueByID[path.id] = path
                order.append(path.id)
            }
        }
        if conflicts > 0 {
            diagnostics.duplicateIDConflicts += conflicts
            Diagnostics.map.error("RouteOverlayManager resolved \(conflicts, privacy: .public) duplicate overlay ID conflict(s).")
        }
        return order.compactMap { uniqueByID[$0] }
    }

    /// Registers all overlay metadata BEFORE calling `map.addOverlays` so synchronous `renderer(for:)` lookups
    /// always succeed on the first MapKit callback. Preserves deterministic z-ordering (alternatives < active < traveled).
    private func reconcilePaths(on map: MKMapView, newPaths: [RouteMapContent.Path],
                                forceRebuild: Bool, reason: String) {
        let dedupedNew = deduplicatePaths(newPaths)
        let dedupedOld = deduplicatePaths(content.paths)
        let orderedNew = dedupedNew.sorted { $0.style.zRank < $1.style.zRank }
        let newByID = Dictionary(orderedNew.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        let oldByID = Dictionary(dedupedOld.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })

        // Determine if incremental diff preserves strict z-order; if an added lower-rank overlay would sit above
        // a retained higher-rank overlay (e.g. alternative switched), rebuild cleanly in deterministic z-order.
        let retainedCandidatePaths = forceRebuild ? [] : lines.compactMap { entry -> RouteMapContent.Path? in
            guard let matching = newByID[entry.path.id], matching == entry.path else { return nil }
            return entry.path
        }
        let maxRetainedRank = retainedCandidatePaths.map(\.style.zRank).max() ?? -1
        let minAddedRank = orderedNew
            .filter { forceRebuild || oldByID[$0.id] != $0 }
            .map(\.style.zRank)
            .min() ?? Int.max
        let requiresOrderedRebuild = forceRebuild || minAddedRank < maxRetainedRank

        var retained: [DrawnLine] = []
        var toRemove: [MKPolyline] = []

        if requiresOrderedRebuild {
            toRemove = lines.map(\.line)
        } else {
            for entry in lines {
                if let matching = newByID[entry.path.id], matching == entry.path {
                    retained.append(entry)
                } else {
                    toRemove.append(entry.line)
                }
            }
        }

        var added: [DrawnLine] = []
        var invalidSegments = 0
        for path in orderedNew {
            if !requiresOrderedRebuild && oldByID[path.id] == path { continue }
            for (legIndex, rawSegment) in path.geometry.enumerated() {
                let sanitized = Self.sanitize(rawSegment)
                if sanitized.count < 2 {
                    invalidSegments += 1
                    continue
                }
                let coordinates = sanitized.map(\.coordinate)
                if needsCasing(path.style) {
                    let casing = MKPolyline(coordinates: coordinates, count: coordinates.count)
                    added.append(DrawnLine(path: path, line: casing, isCasing: true, legIndex: legIndex))
                }
                let fill = MKPolyline(coordinates: coordinates, count: coordinates.count)
                added.append(DrawnLine(path: path, line: fill, isCasing: false, legIndex: legIndex))
            }
        }
        diagnostics.invalidGeometrySegments += invalidSegments

        if !toRemove.isEmpty {
            diagnostics.lastRemovalReason = reason
        }
        if !added.isEmpty {
            diagnostics.lastReplacementReason = reason
        }

        // CRITICAL P0 FIX: Update lines and O(1) lineRegistry BEFORE mutating MKMapView overlays,
        // because MKMapView.addOverlays synchronously requests delegate.mapView(_:rendererFor:)!
        let nextLines = retained + added
        lines = nextLines
        var nextRegistry: [ObjectIdentifier: DrawnLine] = [:]
        nextRegistry.reserveCapacity(nextLines.count)
        for entry in nextLines {
            nextRegistry[ObjectIdentifier(entry.line)] = entry
        }
        lineRegistry = nextRegistry

        if !toRemove.isEmpty {
            map.removeOverlays(toRemove)
        }
        if !added.isEmpty {
            CrashBreadcrumbs.mark("route.overlay.add.begin")
            map.addOverlays(added.map(\.line), level: .aboveRoads)
            CrashBreadcrumbs.mark("route.overlay.add.end")
        }
    }

    private func refreshDiagnostics(on map: MKMapView, paths: [RouteMapContent.Path]) {
        diagnostics.geometryPointCount = paths.reduce(0) { total, path in
            total + path.geometry.reduce(0) { $0 + $1.count }
        }
        diagnostics.registeredOverlayCount = lineRegistry.count
        diagnostics.trafficSegmentCount = drivingPaint.values.flatMap { $0 }.reduce(0) { $0 + $1.congestion.count }
        let registeredIDs = Set(lineRegistry.keys)
        diagnostics.activeOverlayCount = map.overlays.reduce(0) { count, overlay in
            count + (registeredIDs.contains(ObjectIdentifier(overlay as AnyObject)) ? 1 : 0)
        }
        if paths.isEmpty {
            diagnostics.renderState = "idle"
        } else if diagnostics.activeOverlayCount == diagnostics.registeredOverlayCount && diagnostics.activeOverlayCount > 0 {
            diagnostics.renderState = "rendered"
        } else if diagnostics.registeredOverlayCount == 0 {
            diagnostics.renderState = "empty-geometry"
        } else {
            diagnostics.renderState = "desync"
        }
        diagnostics.lastUpdated = Date().timeIntervalSince1970.rounded()
    }

    private static func sanitize(_ segment: [GeoPoint]) -> [GeoPoint] {
        var result: [GeoPoint] = []
        result.reserveCapacity(segment.count)
        for point in segment {
            guard point.latitude.isFinite, point.longitude.isFinite,
                  abs(point.latitude) <= 90, abs(point.longitude) <= 180 else { continue }
            if let last = result.last, last.distance(to: point) < 0.1 { continue }
            result.append(point)
        }
        return result
    }

    private func needsCasing(_ style: RouteMapContent.Path.Style) -> Bool {
        switch style {
        case .selected, .driving, .selectedTrafficCorridor, .alternative, .cycling, .walking, .transit:
            return true
        case .partial, .traveled, .trafficBand:
            return false
        }
    }

    func renderer(for overlay: any MKOverlay) -> MKOverlayRenderer? {
        let key = ObjectIdentifier(overlay as AnyObject)
        guard let line = lineRegistry[key] else {
            if overlay is MKPolyline {
                diagnostics.missingRendererHits += 1
                Diagnostics.map.error("RouteOverlayManager missed renderer lookup for polyline overlay.")
            }
            return nil
        }

        let imageryContrast = lastMapStyle != .standard

        CrashBreadcrumbs.mark("route.renderer.native.begin")

        // V6.4.1 P0: every route style is drawn by MapKit's native `MKPolylineRenderer`.
        // The casing and the fill are separate registered polylines, so no custom `draw` is used.
        switch line.path.style {
        case .driving:
            CrashBreadcrumbs.mark(line.isCasing ? "route.renderer.native.casing" : "route.renderer.native.fill")
            let renderer = MKPolylineRenderer(polyline: line.line)
            renderer.lineCap = .round
            renderer.lineJoin = .round
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.82)
                    : RouteStyleSpec.drivingCasingBlue
                renderer.lineWidth = RouteStyleSpec.drivingCasingWidth
            } else {
                renderer.strokeColor = RouteStyleSpec.drivingBlue
                renderer.lineWidth = RouteStyleSpec.drivingFillWidth
            }
            diagnostics.renderersCreated += 1
            CrashBreadcrumbs.mark("route.renderer.native.end")
            return renderer
        case .selectedTrafficCorridor:
            CrashBreadcrumbs.mark(line.isCasing ? "route.renderer.native.casing" : "route.renderer.native.fill")
            let renderer = MKPolylineRenderer(polyline: line.line)
            renderer.lineCap = .round
            renderer.lineJoin = .round
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.90)
                    : RouteStyleSpec.drivingCasingBlue
                renderer.lineWidth = RouteStyleSpec.translucentCorridorOuterWidth
            } else {
                renderer.strokeColor = RouteStyleSpec.drivingTranslucentFallbackBlue
                renderer.lineWidth = RouteStyleSpec.translucentCorridorFillWidth
            }
            diagnostics.renderersCreated += 1
            CrashBreadcrumbs.mark("route.renderer.native.end")
            return renderer
        default:
            break
        }

        let renderer = MKPolylineRenderer(polyline: line.line)
        renderer.lineCap = .round
        renderer.lineJoin = .round

        switch line.path.style {
        case .selected:
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.82)
                    : RouteStyleSpec.drivingCasingBlue
                renderer.lineWidth = imageryContrast ? 13.5 : RouteStyleSpec.drivingCasingWidth
            } else {
                renderer.strokeColor = RouteStyleSpec.drivingBlue
                renderer.lineWidth = RouteStyleSpec.drivingFillWidth
            }
        case .driving, .selectedTrafficCorridor:
            break
        case .cycling:
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.78)
                    : RouteStyleSpec.cyclingCasingEmerald
                renderer.lineWidth = RouteStyleSpec.cyclingCasingWidth
            } else {
                renderer.strokeColor = RouteStyleSpec.cyclingEmerald
                renderer.lineWidth = RouteStyleSpec.cyclingFillWidth
            }
        case .alternative:
            renderer.lineDashPattern = [10, 7]
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.black.withAlphaComponent(0.55)
                    : NovaPalette.alternativeCasing
                renderer.lineWidth = RouteStyleSpec.alternativeCasingWidth
            } else {
                renderer.strokeColor = imageryContrast
                    ? UIColor(red: 0.78, green: 0.74, blue: 1.0, alpha: 0.92)
                    : NovaPalette.alternative
                renderer.lineWidth = RouteStyleSpec.alternativeFillWidth
            }
        case .partial:
            renderer.strokeColor = RouteStyleSpec.drivingBlue.withAlphaComponent(0.9)
            renderer.lineWidth = 5.5
            renderer.lineDashPattern = [8, 6]
        case .walking:
            // Continuous solid blue pedestrian polyline (shared by active walking and transit walking legs).
            renderer.lineDashPattern = nil
            renderer.lineCap = .round
            renderer.lineJoin = .round
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.88)
                    : RouteStyleSpec.walkingCasingCyan
                renderer.lineWidth = imageryContrast ? 12.0 : RouteStyleSpec.walkingCasingWidth
            } else {
                renderer.strokeColor = RouteStyleSpec.walkingCyan
                renderer.lineWidth = RouteStyleSpec.walkingFillWidth
            }
        case .traveled:
            // Full inner route width so traveled traffic segments are cleanly replaced by gray without colored fringes.
            renderer.strokeColor = UIColor { traits in
                traits.userInterfaceStyle == .dark ? .systemGray2 : .systemGray3
            }
            renderer.lineWidth = RouteStyleSpec.drivingBandWidth
        case let .trafficBand(severity):
            // One native overlay per measured congestion band. A hair wider than the blue fill and
            // butt-capped so the color covers the fill edge-to-edge without bleeding past the segment.
            renderer.strokeColor = severity.overlayColor
            renderer.lineWidth = RouteStyleSpec.drivingBandWidth
            renderer.lineCap = .butt
            renderer.lineJoin = .round
        case let .transit(hexColor):
            let color = hexColor.flatMap(Self.color(fromHex:)) ?? RouteStyleSpec.transitMint
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.75)
                    : color.withAlphaComponent(0.42)
                renderer.lineWidth = RouteStyleSpec.transitCasingWidth
            } else {
                renderer.strokeColor = color
                renderer.lineWidth = RouteStyleSpec.transitFillWidth
            }
        }
        diagnostics.renderersCreated += 1
        return renderer
    }

    private func paint(for line: DrawnLine, in layers: [UUID: [DrivingRoutePaint]]) -> DrivingRoutePaint? {
        guard let paints = layers[line.path.id], paints.indices.contains(line.legIndex) else { return nil }
        return paints[line.legIndex]
    }


    nonisolated static func color(fromHex raw: String) -> UIColor? {
        let cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }

    func view(for cluster: MKClusterAnnotation, in map: MKMapView) -> MKAnnotationView? {
        let radar = cluster.memberAnnotations.allSatisfy { ($0 as? RouteMarkerAnnotation)?.descriptor.kind.isRadar == true }
        let transit = cluster.memberAnnotations.allSatisfy { ($0 as? RouteMarkerAnnotation)?.descriptor.kind.isTransitPlace == true }
        guard radar || transit else { return nil }
        let reuse = radar ? "NovaRadarCluster" : "NovaTransitCluster"
        let marker = map.dequeueReusableAnnotationView(withIdentifier: reuse) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: cluster, reuseIdentifier: reuse)
        marker.annotation = cluster
        marker.markerTintColor = radar ? .systemOrange : .systemTeal
        marker.glyphImage = nil
        marker.glyphText = "\(cluster.memberAnnotations.count)"
        marker.clusteringIdentifier = nil
        marker.displayPriority = .required
        marker.titleVisibility = .hidden
        marker.accessibilityLabel = radar
            ? String(localized: "\(cluster.memberAnnotations.count) mapped cameras")
            : String(localized: "\(cluster.memberAnnotations.count) transit stops")
        marker.accessibilityIdentifier = radar ? "radarCluster" : "transitCluster"
        return marker
    }

    func view(for annotation: RouteMarkerAnnotation, in map: MKMapView) -> MKAnnotationView {
        if case let .routeBubble(_, duration, subtitle, isSelected) = annotation.descriptor.kind {
            let reuse = "NovaRouteBubble"
            let bubble = map.dequeueReusableAnnotationView(withIdentifier: reuse) as? RouteBubbleAnnotationView
                ?? RouteBubbleAnnotationView(annotation: annotation, reuseIdentifier: reuse)
            bubble.annotation = annotation
            bubble.configure(duration: duration, subtitle: subtitle, selected: isSelected)
            bubble.accessibilityLabel = subtitle.map { "\(duration), \($0)" } ?? duration
            bubble.accessibilityIdentifier = "routeMapBubble"
            return bubble
        }
        if case let .maneuverStreetLabel(name, roadRef) = annotation.descriptor.kind {
            let reuse = "NovaStreetLabel"
            let labelView = map.dequeueReusableAnnotationView(withIdentifier: reuse) as? StreetLabelAnnotationView
                ?? StreetLabelAnnotationView(annotation: annotation, reuseIdentifier: reuse)
            labelView.annotation = annotation
            labelView.configure(name: name, roadRef: roadRef)
            labelView.accessibilityLabel = RoadLabel.secondaryRef(name: name, ref: roadRef)
                .map { "\($0), \(name)" } ?? name
            labelView.accessibilityIdentifier = "maneuverStreetMapLabel"
            return labelView
        }
        if case let .roadObject(kind, passed) = annotation.descriptor.kind {
            let reuse = "NovaRoadObject"
            let objView = map.dequeueReusableAnnotationView(withIdentifier: reuse) as? RoadObjectAnnotationView
                ?? RoadObjectAnnotationView(annotation: annotation, reuseIdentifier: reuse)
            objView.annotation = annotation
            objView.configure(kind: kind, passed: passed)
            objView.accessibilityLabel = kind.title
            objView.accessibilityIdentifier = "roadObjectMarker"
            return objView
        }
        let reuse = "NovaRoutePin"
        let marker = map.dequeueReusableAnnotationView(withIdentifier: reuse) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: reuse)
        marker.annotation = annotation
        marker.glyphText = nil
        marker.glyphImage = nil
        marker.displayPriority = .required
        marker.titleVisibility = .adaptive
        marker.alpha = 1
        marker.markerTintColor = .systemBlue
        marker.clusteringIdentifier = nil
        switch annotation.descriptor.kind {
        case .start:
            marker.glyphImage = UIImage(systemName: "location.fill")
        case .finish:
            marker.markerTintColor = .systemRed
            marker.glyphImage = UIImage(systemName: "flag.checkered")
        case let .stop(index):
            marker.glyphText = index.formatted()
        case .candidate:
            marker.markerTintColor = .systemOrange
            marker.glyphImage = UIImage(systemName: "scope")
        case .roadCamera:
            marker.markerTintColor = .systemOrange
            marker.glyphImage = UIImage(systemName: "camera.fill")
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .hidden
        case let .enforcement(_, kind, role, passed):
            switch kind {
            case .fixedSpeed:
                marker.markerTintColor = .systemOrange
                marker.glyphImage = UIImage(systemName: "camera.fill")
            case .redLight:
                marker.markerTintColor = .systemRed
                marker.glyphImage = UIImage(systemName: "trafficlight")
            case .averageSpeed:
                marker.markerTintColor = .systemPurple
                marker.glyphImage = UIImage(systemName: role == .sectionEnd ? "flag.checkered" : "gauge.with.dots.needle.50percent")
            case .mobileEnforcement:
                marker.markerTintColor = .systemYellow
                marker.glyphImage = UIImage(systemName: "camera.metering.center.weighted")
            case .combinedSpeedAndRedLight:
                marker.markerTintColor = .systemRed
                marker.glyphImage = UIImage(systemName: "exclamationmark.camera.fill")
            }
            marker.alpha = passed ? 0.52 : 1
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .adaptive
        case let .radar(radar):
            marker.markerTintColor = RadarMarkerStyle.tint(for: radar.kind)
            marker.glyphImage = UIImage(systemName: RadarMarkerStyle.symbol(for: radar))
            marker.clusteringIdentifier = "nova-radar"
            marker.collisionMode = .circle
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .adaptive
            marker.alpha = 1
            marker.accessibilityLabel = radar.title
            marker.accessibilityIdentifier = "radarMarker"
            marker.accessibilityTraits = .button
        case let .transitPlace(stop):
            marker.markerTintColor = TransitMarkerStyle.tint(for: stop.primaryMode)
            marker.glyphImage = UIImage(systemName: stop.primaryMode.symbol)
            marker.clusteringIdentifier = "nova-transit"
            marker.collisionMode = .circle
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .adaptive
            marker.alpha = 1
            marker.accessibilityLabel = "\(stop.name), \(stop.modeSummary)"
            marker.accessibilityIdentifier = "transitStopMarker"
            marker.accessibilityTraits = .button
        case .nearby:
            marker.markerTintColor = .systemTeal
            marker.glyphImage = UIImage(systemName: "mappin")
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .hidden
        case .transitStop:
            marker.markerTintColor = .systemIndigo
            marker.glyphImage = UIImage(systemName: "tram.fill")
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .adaptive
        case let .trafficIncident(severity, delayText):
            marker.markerTintColor = severity.overlayColor
            marker.glyphImage = UIImage(systemName: severity.symbolName)
            marker.displayPriority = .required
            marker.titleVisibility = delayText != nil ? .visible : .adaptive
        case let .maneuverPreview(kind, exitNumber):
            marker.markerTintColor = RouteStyleSpec.drivingBlue
            if kind == .roundabout, let exitNumber, exitNumber > 0 {
                marker.glyphText = "\(exitNumber)"
            } else {
                marker.glyphImage = UIImage(systemName: kind.symbol)
            }
            marker.displayPriority = .required
            marker.zPriority = .max
            marker.titleVisibility = .hidden
        case .parkedCar:
            marker.markerTintColor = .systemIndigo
            marker.glyphImage = UIImage(systemName: "car.fill")
            marker.displayPriority = .defaultHigh
            marker.titleVisibility = .adaptive
        case .routeBubble, .maneuverStreetLabel, .roadObject, .enforcement, .radar, .transitPlace:
            break
        }
        marker.accessibilityLabel = annotation.title
        return marker
    }

    func alternate(at tap: CGPoint, in map: MKMapView) -> UUID? {
        var selectedDistance = CGFloat.infinity
        var alternatives: [UUID: CGFloat] = [:]
        for entry in lines where !entry.isCasing {
            let distance = distanceToLine(at: tap, line: entry.line, map: map)
            switch entry.path.style {
            case .selected, .driving, .selectedTrafficCorridor, .cycling, .transit, .walking:
                selectedDistance = min(selectedDistance, distance)
            case .alternative:
                alternatives[entry.path.id] = min(alternatives[entry.path.id] ?? .infinity, distance)
            case .partial, .traveled, .trafficBand: break
            }
        }
        let nearby = alternatives.sorted { $0.value < $1.value }
        guard let closest = nearby.first, closest.value <= 20, closest.value + 5 < selectedDistance else { return nil }
        if nearby.count > 1, nearby[1].value - closest.value < 4 { return nil }
        return closest.key
    }

    private func distanceToLine(at tap: CGPoint, line: MKPolyline, map: MKMapView) -> CGFloat {
        let points = line.points()
        guard line.pointCount > 1 else { return .infinity }
        var previous = map.convert(points[0].coordinate, toPointTo: map)
        var nearest = CGFloat.infinity
        for index in 1..<line.pointCount {
            let current = map.convert(points[index].coordinate, toPointTo: map)
            defer { previous = current }
            let dx = current.x - previous.x
            let dy = current.y - previous.y
            let length = dx * dx + dy * dy
            guard length.isFinite, length > 0 else { continue }
            let t = min(1, max(0, ((tap.x - previous.x) * dx + (tap.y - previous.y) * dy) / length))
            nearest = min(nearest, hypot(previous.x + t * dx - tap.x, previous.y + t * dy - tap.y))
        }
        return nearest
    }
}

@MainActor
enum RouteCameraController {
    static func apply(_ request: RouteCameraRequest, to map: MKMapView, animated: Bool = true) {
        fit(request.points, to: map, minimumMeters: request.maneuver ? 290 : 170, animated: animated)
    }

    static func focus(_ point: GeoPoint, on map: MKMapView, animated: Bool = true) {
        fit([point], to: map, minimumMeters: 560, animated: animated)
    }

    private static func fit(_ coordinates: [GeoPoint], to map: MKMapView, minimumMeters: Double, animated: Bool) {
        guard let first = coordinates.first, map.bounds.width > 80, map.bounds.height > 80 else { return }
        let points = coordinates.map { MKMapPoint($0.coordinate) }.filter { $0.x.isFinite && $0.y.isFinite }
        guard let origin = points.first else { return }
        let circumference = MKMapRect.world.size.width
        let xs = points.map { point -> Double in
            let offset = point.x - origin.x
            if offset > circumference / 2 { return point.x - circumference }
            if offset < -circumference / 2 { return point.x + circumference }
            return point.x
        }
        let ys = points.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return }
        let rawRect = MKMapRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
        guard let safeRect = MapGeometrySafety.safeMapRect(rawRect, minimumMeters: minimumMeters, atLatitude: first.latitude) else {
            return
        }
        let top = max(map.layoutMargins.top + 18, min(76, max(map.safeAreaInsets.top, map.bounds.height * 0.14)))
        let trailing = min(84, map.bounds.width * 0.20)
        let bottom = max(map.layoutMargins.bottom + map.safeAreaInsets.bottom + 18,
                         min(68, map.bounds.height * 0.22))
        let padding = MapGeometrySafety.safeEdgePadding(
            top: top, left: 24, bottom: bottom, right: trailing, bounds: map.bounds.size
        )
        CrashBreadcrumbs.mark("route.camera.apply.begin")
        map.setVisibleMapRect(safeRect, edgePadding: padding,
                              animated: animated && !UIAccessibility.isReduceMotionEnabled)
        CrashBreadcrumbs.mark("route.camera.apply.end")
    }
}

@MainActor
final class RouteBubbleAnnotationView: MKAnnotationView {
    private let pill = UIView()
    private let stack = UIStackView()
    private let durationLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let pointer = CAShapeLayer()
    private var isSelectedBubble = false

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        canShowCallout = false
        displayPriority = .required
        collisionMode = .rectangle
        isAccessibilityElement = true
        accessibilityTraits = .button

        pill.layer.cornerCurve = .continuous
        pill.layer.cornerRadius = 13
        pill.layer.shadowColor = UIColor.black.cgColor
        pill.layer.shadowOpacity = 0.20
        pill.layer.shadowRadius = 6
        pill.layer.shadowOffset = CGSize(width: 0, height: 2)
        pill.translatesAutoresizingMaskIntoConstraints = false

        durationLabel.font = .systemFont(ofSize: 13, weight: .bold)
        durationLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        subtitleLabel.font = .systemFont(ofSize: 10.5, weight: .semibold)
        subtitleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(durationLabel)
        stack.addArrangedSubview(subtitleLabel)

        pill.addSubview(stack)
        addSubview(pill)
        layer.addSublayer(pointer)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: pill.topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -5),
            stack.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -10),
            pill.topAnchor.constraint(equalTo: topAnchor),
            pill.leadingAnchor.constraint(equalTo: leadingAnchor),
            pill.trailingAnchor.constraint(equalTo: trailingAnchor),
            pill.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
        ])
    }

    func configure(duration: String, subtitle: String?, selected: Bool) {
        isSelectedBubble = selected
        durationLabel.text = duration
        if let subtitle, !subtitle.isEmpty {
            subtitleLabel.text = subtitle
            subtitleLabel.isHidden = false
        } else {
            subtitleLabel.isHidden = true
        }
        applyColors()
        setNeedsLayout()
        layoutIfNeeded()
        let fitted = systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        bounds = CGRect(origin: .zero, size: fitted)
        centerOffset = CGPoint(x: 0, y: -fitted.height / 2)
        displayPriority = selected ? .required : .defaultHigh
        zPriority = selected ? .max : .defaultUnselected
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let midX = bounds.midX
        let bottomY = bounds.maxY
        let path = UIBezierPath()
        path.move(to: CGPoint(x: midX - 6, y: bottomY - 7))
        path.addLine(to: CGPoint(x: midX + 6, y: bottomY - 7))
        path.addLine(to: CGPoint(x: midX, y: bottomY))
        path.close()
        pointer.path = path.cgPath
        applyColors()
    }

    private func applyColors() {
        let activeBlue = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
        if isSelectedBubble {
            pill.backgroundColor = activeBlue
            pill.layer.borderWidth = 1.2
            pill.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
            durationLabel.textColor = .white
            subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.88)
            pointer.fillColor = activeBlue.cgColor
        } else {
            let bg = traitCollection.userInterfaceStyle == .dark
                ? UIColor(red: 0.16, green: 0.17, blue: 0.20, alpha: 0.96)
                : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.97)
            pill.backgroundColor = bg
            pill.layer.borderWidth = 1.0
            pill.layer.borderColor = (traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.16)
                : UIColor.black.withAlphaComponent(0.10)).cgColor
            durationLabel.textColor = .label
            subtitleLabel.textColor = .secondaryLabel
            pointer.fillColor = bg.cgColor
        }
    }
}

/// Compact collision-aware contextual street label displayed on the map near an upcoming maneuver.
@MainActor
final class StreetLabelAnnotationView: MKAnnotationView {
    private let pill = UIView()
    private let stack = UIStackView()
    private let refBadge = UILabel()
    private let nameLabel = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        canShowCallout = false
        displayPriority = .defaultHigh
        collisionMode = .rectangle
        isAccessibilityElement = true

        pill.layer.cornerCurve = .continuous
        pill.layer.cornerRadius = 10
        pill.layer.shadowColor = UIColor.black.cgColor
        pill.layer.shadowOpacity = 0.22
        pill.layer.shadowRadius = 5
        pill.layer.shadowOffset = CGSize(width: 0, height: 2)
        pill.translatesAutoresizingMaskIntoConstraints = false

        refBadge.font = .systemFont(ofSize: 10.5, weight: .black)
        refBadge.textColor = .black
        refBadge.backgroundColor = UIColor(red: 0.99, green: 0.82, blue: 0.14, alpha: 1.0)
        refBadge.layer.cornerRadius = 4
        refBadge.layer.masksToBounds = true
        refBadge.textAlignment = .center

        nameLabel.font = .systemFont(ofSize: 12, weight: .bold)
        nameLabel.lineBreakMode = .byTruncatingTail

        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(refBadge)
        stack.addArrangedSubview(nameLabel)

        pill.addSubview(stack)
        addSubview(pill)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: pill.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -8),
            pill.topAnchor.constraint(equalTo: topAnchor),
            pill.leadingAnchor.constraint(equalTo: leadingAnchor),
            pill.trailingAnchor.constraint(equalTo: trailingAnchor),
            pill.bottomAnchor.constraint(equalTo: bottomAnchor),
            pill.widthAnchor.constraint(lessThanOrEqualToConstant: 190)
        ])
    }

    func configure(name: String, roadRef: String?) {
        nameLabel.text = name
        if let badge = RoadLabel.secondaryRef(name: name, ref: roadRef) {
            refBadge.text = " \(badge) "
            refBadge.isHidden = false
        } else {
            refBadge.isHidden = true
        }
        applyColors()
        setNeedsLayout()
        layoutIfNeeded()
        let fitted = systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        bounds = CGRect(origin: .zero, size: fitted)
        centerOffset = CGPoint(x: 0, y: -fitted.height * 0.7)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyColors()
    }

    private func applyColors() {
        let dark = traitCollection.userInterfaceStyle == .dark
        pill.backgroundColor = dark
            ? UIColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 0.94)
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.95)
        pill.layer.borderWidth = 1.0
        pill.layer.borderColor = (dark ? UIColor.white.withAlphaComponent(0.18) : UIColor.black.withAlphaComponent(0.12)).cgColor
        nameLabel.textColor = .label
    }
}

/// Compact map annotation for verified road objects (traffic signals, railway crossings, STOP signs).
/// Traffic signal icon represents physical existence only — never live signal phase.
@MainActor
final class RoadObjectAnnotationView: MKAnnotationView {
    private let badge = UIView()
    private let iconView = UIImageView()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        canShowCallout = false
        displayPriority = .defaultHigh
        collisionMode = .circle
        isAccessibilityElement = true

        frame = CGRect(x: 0, y: 0, width: 26, height: 26)
        badge.frame = bounds
        badge.layer.cornerRadius = 13
        badge.layer.borderWidth = 1.5
        badge.layer.borderColor = UIColor.white.cgColor
        badge.layer.shadowColor = UIColor.black.cgColor
        badge.layer.shadowOpacity = 0.25
        badge.layer.shadowRadius = 4
        badge.layer.shadowOffset = CGSize(width: 0, height: 1.5)

        iconView.frame = CGRect(x: 5, y: 5, width: 16, height: 16)
        iconView.contentMode = .scaleAspectFit
        iconView.tintColor = .white

        badge.addSubview(iconView)
        addSubview(badge)
    }

    func configure(kind: RoadObject.Kind, passed: Bool) {
        accessibilityLabel = kind.title
        switch kind {
        case .trafficSignal:
            badge.backgroundColor = UIColor(red: 0.16, green: 0.17, blue: 0.20, alpha: 0.94)
            iconView.image = UIImage(systemName: "light.beacon.max.fill") ?? UIImage(systemName: "circle.grid.3x3.fill")
            iconView.tintColor = UIColor(red: 1.0, green: 0.78, blue: 0.16, alpha: 1.0)
        case .railwayCrossing:
            badge.backgroundColor = UIColor(red: 0.86, green: 0.16, blue: 0.18, alpha: 0.96)
            iconView.image = UIImage(systemName: "tram.fill")
            iconView.tintColor = .white
        case .stopSign:
            badge.backgroundColor = UIColor(red: 0.85, green: 0.11, blue: 0.14, alpha: 0.96)
            iconView.image = UIImage(systemName: "octagon.fill")
            iconView.tintColor = .white
        case .giveWay:
            badge.backgroundColor = UIColor(red: 0.86, green: 0.58, blue: 0.12, alpha: 0.96)
            iconView.image = UIImage(systemName: "yieldsign.fill") ?? UIImage(systemName: "triangle.fill")
            iconView.tintColor = .white
        }
        alpha = passed ? 0.38 : 1.0
    }
}
