import MapKit
import UIKit

struct RouteMapMarker: Equatable {
    enum Kind: Equatable {
        case start, finish, stop(Int), candidate, nearby(UUID), roadCamera, transitStop
    }

    let point: GeoPoint
    let title: String
    let kind: Kind
}

struct RouteMapContent: Equatable {
    struct Path: Equatable {
        enum Style: Equatable {
            case selected, alternative, partial, traveled, walking, transit(hexColor: String?)
        }

        let id: UUID
        let geometry: [[GeoPoint]]
        let style: Style
    }

    var paths: [Path] = []
    var markers: [RouteMapMarker] = []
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
    private var annotations: [RouteMarkerAnnotation] = []

    func update(on map: MKMapView, content newContent: RouteMapContent) {
        if content.paths != newContent.paths {
            reconcilePaths(on: map, newPaths: newContent.paths)
        }
        if content.markers != newContent.markers {
            map.removeAnnotations(annotations)
            annotations = newContent.markers.map(RouteMarkerAnnotation.init)
            map.addAnnotations(annotations)
        }
        content = newContent
    }

    /// Diffs polylines by Path identity so unchanged active route lines never flicker on GPS ticks.
    private func reconcilePaths(on map: MKMapView, newPaths: [RouteMapContent.Path]) {
        let newByID = Dictionary(uniqueKeysWithValues: newPaths.map { ($0.id, $0) })
        let oldByID = Dictionary(uniqueKeysWithValues: content.paths.map { ($0.id, $0) })

        var retained: [DrawnLine] = []
        var toRemove: [MKPolyline] = []
        for entry in lines {
            if let matching = newByID[entry.path.id], matching == entry.path {
                retained.append(entry)
            } else {
                toRemove.append(entry.line)
            }
        }
        if !toRemove.isEmpty {
            map.removeOverlays(toRemove)
        }

        var added: [DrawnLine] = []
        for path in newPaths {
            if oldByID[path.id] == path { continue }
            for geometry in path.geometry where geometry.count >= 2 {
                let coordinates = geometry.map(\.coordinate)
                if needsCasing(path.style) {
                    let casing = MKPolyline(coordinates: coordinates, count: coordinates.count)
                    added.append(DrawnLine(path: path, line: casing, isCasing: true))
                }
                let fill = MKPolyline(coordinates: coordinates, count: coordinates.count)
                added.append(DrawnLine(path: path, line: fill, isCasing: false))
            }
        }
        if !added.isEmpty {
            map.addOverlays(added.map(\.line), level: .aboveRoads)
        }
        lines = retained + added
    }

    private func needsCasing(_ style: RouteMapContent.Path.Style) -> Bool {
        switch style {
        case .selected, .transit: return true
        default: return false
        }
    }

    func renderer(for overlay: any MKOverlay) -> MKOverlayRenderer? {
        guard let line = lines.first(where: { $0.line === (overlay as AnyObject) }) else { return nil }
        let renderer = MKPolylineRenderer(polyline: line.line)
        renderer.lineCap = .round
        renderer.lineJoin = .round
        switch line.path.style {
        case .selected:
            if line.isCasing {
                renderer.strokeColor = UIColor.systemBlue.withAlphaComponent(0.35)
                renderer.lineWidth = 11
            } else {
                renderer.strokeColor = NovaPalette.route
                renderer.lineWidth = 7
            }
        case .alternative:
            renderer.strokeColor = UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor.systemBlue.withAlphaComponent(0.42)
                    : UIColor.systemBlue.withAlphaComponent(0.34)
            }
            renderer.lineWidth = 6
        case .partial:
            renderer.strokeColor = NovaPalette.route
            renderer.lineWidth = 5
            renderer.lineDashPattern = [8, 6]
        case .walking:
            renderer.strokeColor = NovaPalette.route
            renderer.lineWidth = 5
            renderer.lineDashPattern = [2, 8]
        case .traveled:
            renderer.strokeColor = NovaPalette.traveled
            renderer.lineWidth = 5
        case let .transit(hexColor):
            let color = hexColor.flatMap(Self.color(fromHex:)) ?? NovaPalette.route
            if line.isCasing {
                renderer.strokeColor = color.withAlphaComponent(0.3)
                renderer.lineWidth = 10
            } else {
                renderer.strokeColor = color
                renderer.lineWidth = 6.5
            }
        }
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
            case .selected, .transit, .walking:
                selectedDistance = min(selectedDistance, distance)
            case .alternative:
                alternatives[entry.path.id] = min(alternatives[entry.path.id] ?? .infinity, distance)
            case .partial, .traveled: break
            }
        }
        let nearby = alternatives.sorted { $0.value < $1.value }
        guard let closest = nearby.first, closest.value <= 18, closest.value + 5 < selectedDistance else { return nil }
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
        let top = min(76, max(map.safeAreaInsets.top, map.bounds.height * 0.16))
        let trailing = min(84, map.bounds.width * 0.23)
        let bottom = min(62, map.bounds.height * 0.23)
        map.setVisibleMapRect(rect.insetBy(dx: -dx, dy: -dy),
                              edgePadding: UIEdgeInsets(top: top, left: 24, bottom: bottom, right: trailing),
                              animated: animated && !UIAccessibility.isReduceMotionEnabled)
    }
}
