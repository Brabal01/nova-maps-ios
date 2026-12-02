import MapKit
import OSLog
import UIKit

struct RouteMapMarker: Equatable {
    enum Kind: Equatable {
        case start, finish, stop(Int), candidate, nearby(UUID), roadCamera, transitStop
        case routeBubble(routeID: UUID, duration: String, subtitle: String?, isSelected: Bool)
        case trafficIncident(severity: TrafficSeverity, delayText: String?)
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
    var desyncRepairs: Int = 0
    var activeProvider: String = "none"
    var renderState: String = "idle"
    var trafficRenderState: String = "disabled"
    var trafficSegmentCount: Int = 0
    var trafficSource: String = "none"
    var lastRemovalReason: String? = nil
    var lastReplacementReason: String? = nil
    var lastUpdated: TimeInterval = 0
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

    /// Verifies that every registered polyline is still present on the MKMapView (e.g. after style change or foreground return).
    func verifySynchronization(on map: MKMapView) {
        guard !content.paths.isEmpty else { return }
        if detectDesync(on: map) {
            diagnostics.desyncRepairs += 1
            reconcilePaths(on: map, newPaths: content.paths, forceRebuild: true, reason: "foreground-or-config-resync")
            refreshDiagnostics(on: map, paths: content.paths)
        }
    }

    private func detectDesync(on map: MKMapView) -> Bool {
        guard !lines.isEmpty else { return false }
        let liveIDs = Set(map.overlays.map { ObjectIdentifier($0 as AnyObject) })
        return lines.contains { !liveIDs.contains(ObjectIdentifier($0.line)) }
    }

    /// Registers all overlay metadata BEFORE calling `map.addOverlays` so synchronous `renderer(for:)` lookups
    /// always succeed on the first MapKit callback. Preserves deterministic z-ordering (alternatives < active < traveled).
    private func reconcilePaths(on map: MKMapView, newPaths: [RouteMapContent.Path],
                                forceRebuild: Bool, reason: String) {
        let orderedNew = newPaths.sorted { $0.style.zRank < $1.style.zRank }
        let newByID = Dictionary(uniqueKeysWithValues: orderedNew.map { ($0.id, $0) })
        let oldByID = Dictionary(uniqueKeysWithValues: content.paths.map { ($0.id, $0) })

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
        case .selected, .selectedTrafficCorridor, .alternative, .cycling, .walking, .transit: return true
        case .partial, .traveled, .trafficSegment: return false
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

        let renderer = MKPolylineRenderer(polyline: line.line)
        renderer.lineCap = .round
        renderer.lineJoin = .round
        let imageryContrast = lastMapStyle != .standard

        switch line.path.style {
        case .selected:
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.78)
                    : UIColor(red: 0.01, green: 0.28, blue: 0.72, alpha: 0.90)
                renderer.lineWidth = imageryContrast ? 13 : 12.5
            } else {
                renderer.strokeColor = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
                renderer.lineWidth = 8.5
            }
        case .selectedTrafficCorridor:
            // Crisp dark-blue active route casing with a translucent inner corridor so native Apple MapKit
            // road traffic remains visible inside the active route when per-segment feeds are unavailable.
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.85)
                    : UIColor(red: 0.01, green: 0.30, blue: 0.76, alpha: 0.92)
                renderer.lineWidth = imageryContrast ? 13.5 : 13.0
            } else {
                renderer.strokeColor = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 0.44)
                renderer.lineWidth = 7.5
            }
        case let .trafficSegment(severity):
            // Integrated congestion band rendered inside the continuous blue active-route casing.
            renderer.lineCap = .butt
            renderer.lineJoin = .round
            renderer.strokeColor = severity.overlayColor
            renderer.lineWidth = 8.5
        case .cycling:
            let cyclingFill = UIColor(red: 0.06, green: 0.72, blue: 0.50, alpha: 1.0)
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.75)
                    : UIColor(red: 0.02, green: 0.42, blue: 0.30, alpha: 0.55)
                renderer.lineWidth = 11.5
            } else {
                renderer.strokeColor = cyclingFill
                renderer.lineWidth = 7.5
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
                renderer.lineWidth = 9.5
            } else {
                renderer.strokeColor = imageryContrast
                    ? UIColor.systemGray4
                    : UIColor { traits in
                        traits.userInterfaceStyle == .dark ? .systemGray : .systemGray2
                    }
                renderer.lineWidth = 6
            }
        case .partial:
            renderer.strokeColor = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 0.9)
            renderer.lineWidth = 5.5
            renderer.lineDashPattern = [8, 6]
        case .walking:
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.black.withAlphaComponent(0.45)
                    : UIColor.white.withAlphaComponent(0.70)
                renderer.lineWidth = 8.5
                renderer.lineDashPattern = [2, 9]
            } else {
                renderer.strokeColor = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
                renderer.lineWidth = 5.5
                renderer.lineDashPattern = [2, 9]
            }
        case .traveled:
            renderer.strokeColor = UIColor { traits in
                traits.userInterfaceStyle == .dark ? .systemGray3 : .systemGray3
            }
            renderer.lineWidth = 5.5
        case let .transit(hexColor):
            let color = hexColor.flatMap(Self.color(fromHex:)) ?? UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
            if line.isCasing {
                renderer.strokeColor = imageryContrast
                    ? UIColor.white.withAlphaComponent(0.72)
                    : color.withAlphaComponent(0.35)
                renderer.lineWidth = 11.5
            } else {
                renderer.strokeColor = color
                renderer.lineWidth = 7.5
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
        case .routeBubble:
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
        collisionMode = .none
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
