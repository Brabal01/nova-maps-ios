import MapKit
import OSLog
import UIKit

struct RouteMapMarker: Equatable {
    enum Kind: Equatable {
        case start, finish, stop(Int), candidate, nearby(UUID), roadCamera, transitStop
        case routeBubble(routeID: UUID, duration: String, subtitle: String?, isSelected: Bool)
        case trafficIncident(severity: TrafficSeverity, delayText: String?)
        case maneuverStreetLabel(name: String, roadRef: String?)
        case roadObject(RoadObject.Kind, passed: Bool)
        case maneuverPreview(kind: NavigationManeuver.Kind, exitNumber: Int?)
    }

    let point: GeoPoint
    let title: String
    let kind: Kind
}

struct RouteMapContent: Equatable {
    struct Path: Equatable {
        enum Style: Equatable {
            case selected, selectedTrafficCorridor, alternative, partial, traveled, walking, cycling, transit(hexColor: String?)
            case trafficSegment(TrafficSeverity)

            var zRank: Int {
                switch self {
                case .alternative: 0
                case .partial, .selected, .selectedTrafficCorridor, .cycling, .walking, .transit: 1
                case .trafficSegment: 2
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
    var lastRemovalReason: String? = nil
    var lastReplacementReason: String? = nil
    var lastUpdated: TimeInterval = 0
}

/// Centralized route styling specification ensuring uniform full-width traffic segments,
/// continuous solid walking routes, and consistent contrast across standard/satellite/hybrid basemaps.
enum RouteStyleSpec {
    static let drivingFillWidth: CGFloat = 8.5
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

    static let drivingBlue = UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 1.0) // #007AFF
    static let drivingCasingBlue = UIColor(red: 0.0, green: 0.30, blue: 0.78, alpha: 0.94)
    static let drivingTranslucentFallbackBlue = UIColor(red: 0.0, green: 0.478, blue: 1.0, alpha: 0.64)
    static let walkingCyan = UIColor(red: 0.055, green: 0.647, blue: 0.914, alpha: 1.0) // #0EA5E9
    static let walkingCasingCyan = UIColor(red: 0.012, green: 0.412, blue: 0.631, alpha: 0.88) // #0369A1
    static let cyclingEmerald = UIColor(red: 0.06, green: 0.72, blue: 0.50, alpha: 1.0)
    static let cyclingCasingEmerald = UIColor(red: 0.02, green: 0.42, blue: 0.30, alpha: 0.65)
}

/// Renders an opt-in Apple Native Traffic fallback route with a crisp outer border and a continuous
/// semi-translucent blue inner fill (replacing the V6.2 hollow two-rail corridor so the route always
/// reads as a single bold navigation line while still allowing strong native traffic hints through).
final class TranslucentTrafficCorridorRenderer: MKOverlayPathRenderer {
    let outerColor: UIColor
    let innerFillColor: UIColor
    let outerWidth: CGFloat
    let innerFillWidth: CGFloat

    init(
        polyline: MKPolyline,
        outerColor: UIColor,
        innerFillColor: UIColor = RouteStyleSpec.drivingTranslucentFallbackBlue,
        outerWidth: CGFloat = RouteStyleSpec.translucentCorridorOuterWidth,
        innerFillWidth: CGFloat = RouteStyleSpec.translucentCorridorFillWidth
    ) {
        self.outerColor = outerColor
        self.innerFillColor = innerFillColor
        self.outerWidth = outerWidth
        self.innerFillWidth = innerFillWidth
        super.init(overlay: polyline)
        self.lineCap = .round
        self.lineJoin = .round
        self.strokeColor = outerColor
        self.lineWidth = outerWidth
    }

    override func createPath() {
        guard let polyline = overlay as? MKPolyline, polyline.pointCount >= 2 else {
            path = nil
            return
        }
        let mutable = CGMutablePath()
        let pts = polyline.points()
        mutable.move(to: point(for: pts[0]))
        for idx in 1..<polyline.pointCount {
            mutable.addLine(to: point(for: pts[idx]))
        }
        path = mutable
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let cgPath = path else { return }
        let safeZoom = max(zoomScale, 1e-6)
        let scaledOuter = outerWidth / safeZoom
        let scaledInner = innerFillWidth / safeZoom

        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)

        // 1. Stroke the crisp outer casing border
        context.addPath(cgPath)
        context.setStrokeColor(outerColor.cgColor)
        context.setLineWidth(scaledOuter)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.strokePath()

        // 2. Replace the inner band cleanly with a continuous semi-translucent blue fill (never hollow)
        context.addPath(cgPath)
        context.setBlendMode(.copy)
        context.setStrokeColor(innerFillColor.cgColor)
        context.setLineWidth(scaledInner)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.strokePath()

        context.endTransparencyLayer()
        context.restoreGState()
    }
}

/// Renders a verified road closure segment across the full inner route width with a crisp hazard stripe.
final class ClosureTrafficOverlayRenderer: MKOverlayPathRenderer {
    let baseWidth: CGFloat

    init(polyline: MKPolyline, baseWidth: CGFloat = RouteStyleSpec.drivingFillWidth) {
        self.baseWidth = baseWidth
        super.init(overlay: polyline)
        self.strokeColor = TrafficSeverity.closed.overlayColor
        self.lineWidth = baseWidth
        self.lineCap = .butt
        self.lineJoin = .round
    }

    override func createPath() {
        guard let polyline = overlay as? MKPolyline, polyline.pointCount >= 2 else {
            path = nil
            return
        }
        let mutable = CGMutablePath()
        let pts = polyline.points()
        mutable.move(to: point(for: pts[0]))
        for idx in 1..<polyline.pointCount {
            mutable.addLine(to: point(for: pts[idx]))
        }
        path = mutable
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let cgPath = path else { return }
        let safeZoom = max(zoomScale, 1e-6)
        let width = baseWidth / safeZoom

        context.saveGState()
        context.addPath(cgPath)
        context.setStrokeColor(TrafficSeverity.closed.overlayColor.cgColor)
        context.setLineWidth(width)
        context.setLineCap(.butt)
        context.setLineJoin(.round)
        context.strokePath()

        context.addPath(cgPath)
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.88).cgColor)
        context.setLineWidth(max(1.5 / safeZoom, width * 0.34))
        context.setLineCap(.butt)
        context.setLineDash(phase: 0, lengths: [6.0 / safeZoom, 6.0 / safeZoom])
        context.strokePath()
        context.restoreGState()
    }
}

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
    }

    private var content = RouteMapContent()
    private var lines: [DrawnLine] = []
    private var lineRegistry: [ObjectIdentifier: DrawnLine] = [:]
    private var annotations: [RouteMarkerAnnotation] = []
    private var lastMapStyle: MapStyle = .standard
    private(set) var diagnostics = RouteRenderDiagnostics()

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
        lastMapStyle = mapStyle

        if let provider {
            diagnostics.activeProvider = provider.rawValue
        }
        diagnostics.trafficRenderState = trafficState.rawValue
        diagnostics.trafficSource = trafficSource.rawValue

        let pathsChanged = content.paths != newContent.paths
        let hasDesync = detectDesync(on: map)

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
            map.removeAnnotations(annotations)
            annotations = newContent.markers.map(RouteMarkerAnnotation.init)
            map.addAnnotations(annotations)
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
    /// always succeed on the first MapKit callback. Preserves deterministic z-ordering (alternatives < active < traffic < traveled).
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
            for rawSegment in path.geometry {
                let sanitized = Self.sanitize(rawSegment)
                if sanitized.count < 2 {
                    invalidSegments += 1
                    continue
                }
                let coordinates = sanitized.map(\.coordinate)
                if needsCasing(path.style) {
                    let casing = MKPolyline(coordinates: coordinates, count: coordinates.count)
                    added.append(DrawnLine(path: path, line: casing, isCasing: true))
                }
                let fill = MKPolyline(coordinates: coordinates, count: coordinates.count)
                added.append(DrawnLine(path: path, line: fill, isCasing: false))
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
            map.addOverlays(added.map(\.line), level: .aboveRoads)
        }
    }

    private func refreshDiagnostics(on map: MKMapView, paths: [RouteMapContent.Path]) {
        diagnostics.geometryPointCount = paths.reduce(0) { total, path in
            total + path.geometry.reduce(0) { $0 + $1.count }
        }
        diagnostics.registeredOverlayCount = lineRegistry.count
        diagnostics.trafficSegmentCount = paths.reduce(0) { count, path in
            if case .trafficSegment = path.style { return count + 1 }
            return count
        }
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
        case .selected, .alternative, .cycling, .walking, .transit: return true
        case .selectedTrafficCorridor, .partial, .traveled, .trafficSegment: return false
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

        // Custom vector renderers for opt-in translucent Apple traffic corridor and road closures
        switch line.path.style {
        case .selectedTrafficCorridor:
            let railColor = imageryContrast
                ? UIColor.white.withAlphaComponent(0.90)
                : RouteStyleSpec.drivingCasingBlue
            diagnostics.renderersCreated += 1
            return TranslucentTrafficCorridorRenderer(polyline: line.line, outerColor: railColor)
        case .trafficSegment(.closed):
            diagnostics.renderersCreated += 1
            return ClosureTrafficOverlayRenderer(polyline: line.line, baseWidth: RouteStyleSpec.drivingFillWidth)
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
        case .selectedTrafficCorridor:
            break
        case let .trafficSegment(severity):
            // Full inner-width congestion band rendered directly above `.selected` fill inside its outer casing.
            renderer.lineCap = .butt
            renderer.lineJoin = .round
            renderer.strokeColor = severity.overlayColor
            renderer.lineWidth = RouteStyleSpec.drivingFillWidth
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
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.black.withAlphaComponent(0.55)
                    : UIColor { traits in
                        traits.userInterfaceStyle == .dark
                            ? UIColor.black.withAlphaComponent(0.40)
                            : UIColor.white.withAlphaComponent(0.72)
                    }
                renderer.lineWidth = RouteStyleSpec.alternativeCasingWidth
            } else {
                renderer.strokeColor = imageryContrast
                    ? UIColor.systemGray4
                    : UIColor { traits in
                        traits.userInterfaceStyle == .dark ? .systemGray : .systemGray2
                    }
                renderer.lineWidth = RouteStyleSpec.alternativeFillWidth
            }
        case .partial:
            renderer.strokeColor = RouteStyleSpec.drivingBlue.withAlphaComponent(0.9)
            renderer.lineWidth = 5.5
            renderer.lineDashPattern = [8, 6]
        case .walking:
            // Explicit owner requirement (V6.2 Milestone 5.2): continuous solid walking line in cyan (#0EA5E9),
            // ZERO dots and ZERO dashes across planning, active walking, alternatives, and multimodal legs.
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.82)
                    : RouteStyleSpec.walkingCasingCyan
                renderer.lineWidth = RouteStyleSpec.walkingCasingWidth
            } else {
                renderer.strokeColor = RouteStyleSpec.walkingCyan
                renderer.lineWidth = RouteStyleSpec.walkingFillWidth
            }
        case .traveled:
            // Full inner route width so traveled traffic segments are cleanly replaced by gray without colored fringes.
            renderer.strokeColor = UIColor { traits in
                traits.userInterfaceStyle == .dark ? .systemGray2 : .systemGray3
            }
            renderer.lineWidth = RouteStyleSpec.drivingFillWidth
        case let .transit(hexColor):
            let color = hexColor.flatMap(Self.color(fromHex:)) ?? RouteStyleSpec.drivingBlue
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.75)
                    : color.withAlphaComponent(0.38)
                renderer.lineWidth = RouteStyleSpec.transitCasingWidth
            } else {
                renderer.strokeColor = color
                renderer.lineWidth = RouteStyleSpec.transitFillWidth
            }
        }
        diagnostics.renderersCreated += 1
        return renderer
    }

    nonisolated static func color(fromHex raw: String) -> UIColor? {
        let cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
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
            labelView.accessibilityLabel = roadRef.map { "\($0), \(name)" } ?? name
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
        marker.markerTintColor = .systemBlue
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
        case .routeBubble, .maneuverStreetLabel, .roadObject:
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
            case .selected, .selectedTrafficCorridor, .cycling, .transit, .walking, .trafficSegment:
                selectedDistance = min(selectedDistance, distance)
            case .alternative:
                alternatives[entry.path.id] = min(alternatives[entry.path.id] ?? .infinity, distance)
            case .partial, .traveled: break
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
        let points = coordinates.map { MKMapPoint($0.coordinate) }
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
        let rect = MKMapRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        let minimum = MKMapPointsPerMeterAtLatitude(first.latitude) * minimumMeters
        let dx = max(0, (minimum - rect.width) / 2)
        let dy = max(0, (minimum - rect.height) / 2)
        let top = max(map.layoutMargins.top + 18, min(76, max(map.safeAreaInsets.top, map.bounds.height * 0.14)))
        let trailing = min(84, map.bounds.width * 0.20)
        let bottom = max(map.layoutMargins.bottom + 18, min(68, map.bounds.height * 0.22))
        map.setVisibleMapRect(rect.insetBy(dx: -dx, dy: -dy),
                              edgePadding: UIEdgeInsets(top: top, left: 24, bottom: bottom, right: trailing),
                              animated: animated && !UIAccessibility.isReduceMotionEnabled)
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
        if let roadRef, !roadRef.isEmpty {
            refBadge.text = " \(roadRef) "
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
        }
        alpha = passed ? 0.38 : 1.0
    }
}
