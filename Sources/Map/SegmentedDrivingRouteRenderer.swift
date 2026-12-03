import MapKit
import UIKit

/// Paint for one continuous route leg. Route-relative offsets exclude gaps between legs.
struct DrivingRoutePaint: Equatable {
    let congestion: [TrafficRouteSlicer.SlicedSegment]
    let traveled: [GeoPoint]

    static func make(legs: [[GeoPoint]], segments: [TrafficSegment], traveledMeters: Double = 0) -> [Self] {
        var providerOffset = 0.0
        var traveledRemaining = traveledMeters
        return legs.map { points in
            let length = TrafficRouteSlicer.polylineLength(points)
            let paint = Self(
                congestion: TrafficRouteSlicer.slice(polyline: points, segments: segments,
                                                     routeStartOffset: providerOffset),
                traveled: TrafficRouteSlicer.prefix(of: points, through: traveledRemaining)
            )
            providerOffset += length
            traveledRemaining -= length
            return paint
        }
    }
}

/// One centerline owns the casing and all fill colors at every MapKit zoom.
final class SegmentedDrivingRouteRenderer: MKPolylineRenderer {
    private struct Stroke {
        let path: CGPath
        let endpointCaps: [CGPoint]
    }

    private struct Band {
        let stroke: Stroke
        let color: CGColor
    }

    private let casing: CGColor
    private let gray: CGColor
    private let centerline: CGPath
    private var startPoint: CGPoint?
    private let paintLock = NSLock()
    private var bands: [Band] = []
    private var traveled: Stroke?
    private var lastCongestion: [TrafficRouteSlicer.SlicedSegment] = []

    init(polyline: MKPolyline, imagery: Bool, traits: UITraitCollection) {
        casing = (imagery ? UIColor.white.withAlphaComponent(0.82) : RouteStyleSpec.drivingCasingBlue).cgColor
        gray = (traits.userInterfaceStyle == .dark ? UIColor.systemGray2 : .systemGray3).resolvedColor(with: traits).cgColor
        let path = CGMutablePath()
        centerline = path
        super.init(polyline: polyline)
        lineWidth = RouteStyleSpec.drivingCasingWidth
        lineCap = .round
        lineJoin = .round
        strokeColor = UIColor(cgColor: casing)
        let count = polyline.pointCount
        if count >= 2 {
            let points = polyline.points()
            for index in 0..<count {
                let point = point(for: points[index])
                guard point.x.isFinite, point.y.isFinite else { continue }
                if startPoint == nil {
                    startPoint = point
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }

    @MainActor func update(from paint: DrivingRoutePaint?, invalidate: Bool = true) {
        let congestion = paint?.congestion ?? []
        let updatedBands: [Band]?
        if lastCongestion != congestion {
            lastCongestion = congestion
            updatedBands = congestion.compactMap { slice in
                guard let stroke = localStroke(slice.points) else { return nil }
                return Band(stroke: stroke, color: slice.severity.overlayColor.cgColor)
            }
        } else {
            updatedBands = nil
        }
        let traveled = paint.flatMap { localStroke($0.traveled) }
        paintLock.withLock {
            if let updatedBands { bands = updatedBands }
            self.traveled = traveled
        }
        if invalidate { setNeedsDisplay() }
    }

    private func localStroke(_ points: [GeoPoint]) -> Stroke? {
        guard let first = points.first, points.count > 1, !centerline.isEmpty else { return nil }
        let path = CGMutablePath()
        let firstPoint = point(for: MKMapPoint(first.coordinate))
        guard firstPoint.x.isFinite, firstPoint.y.isFinite else { return nil }
        path.move(to: firstPoint)
        for item in points.dropFirst() {
            let pt = point(for: MKMapPoint(item.coordinate))
            guard pt.x.isFinite, pt.y.isFinite else { continue }
            path.addLine(to: pt)
        }
        guard !path.isEmpty else { return nil }
        var caps: [CGPoint] = []
        if firstPoint == startPoint { caps.append(firstPoint) }
        if path.currentPoint == centerline.currentPoint { caps.append(path.currentPoint) }
        return Stroke(path: path, endpointCaps: caps)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard zoomScale.isFinite, zoomScale > 1e-6, !centerline.isEmpty else { return }
        let (bands, traveled) = paintLock.withLock { (self.bands, self.traveled) }
        render(mapRect: rect(for: mapRect), zoomScale: zoomScale, in: context, bands: bands, traveled: traveled)
    }

    private func render(mapRect: CGRect, zoomScale: MKZoomScale, in context: CGContext,
                        bands: [Band], traveled: Stroke?) {
        let safeZoom = max(zoomScale, 1e-6)
        let casingWidth = RouteStyleSpec.drivingCasingWidth / safeZoom
        let fillWidth = RouteStyleSpec.drivingFillWidth / safeZoom
        guard casingWidth.isFinite, fillWidth.isFinite, casingWidth > 0, fillWidth > 0 else { return }
        let tile = mapRect.insetBy(dx: -casingWidth, dy: -casingWidth)
        guard !tile.isNull, !tile.isEmpty,
              centerline.boundingBoxOfPath.insetBy(dx: -casingWidth, dy: -casingWidth).intersects(tile) else { return }

        // `casingWidth` is a screen-space width expressed in map points, so it grows as 1/zoomScale
        // (13 pt at zoomScale 1e-3 is ~13 000 map points). Handing that inflated rect to
        // `beginTransparencyLayer(in:)` makes CoreGraphics reserve a backing store for the whole
        // inflated area instead of the visible content, which is a multi-gigabyte allocation at
        // country/continent zoom and terminates the process on device. MapKit only ever paints
        // inside the current clip box, so the layer is bounded by the intersection with that box.
        let clip = context.boundingBoxOfClipPath
        let clipIsUsable = !clip.isNull && clip.width.isFinite && clip.height.isFinite
            && clip.width > 0 && clip.height > 0
        let usableClip = clipIsUsable ? clip : mapRect
        var layerRect = tile.intersection(usableClip)
        if layerRect.isNull || layerRect.isEmpty { layerRect = usableClip }
        guard !layerRect.isNull, !layerRect.isEmpty,
              layerRect.width.isFinite, layerRect.height.isFinite,
              layerRect.width > 0, layerRect.height > 0 else { return }

        context.saveGState()
        context.setLineJoin(.round)
        context.setLineCap(.round)
        context.setLineWidth(casingWidth)
        context.setStrokeColor(casing)
        context.addPath(centerline)
        context.strokePath()

        // Render the inner fill and traffic/traveled bands inside a tile-bounded transparency layer
        // using `.sourceAtop` hardware raster masking instead of `CGPath.copy(strokingWithWidth:)`,
        // avoiding multi-threaded stroke tessellation memory spikes on long routes.
        // The layer uses the clip-bounded rect, never the zoom-inflated `tile`.
        context.beginTransparencyLayer(in: layerRect, auxiliaryInfo: nil)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        context.setLineWidth(fillWidth)
        context.setStrokeColor(RouteStyleSpec.drivingBlue.cgColor)
        context.addPath(centerline)
        context.strokePath()

        if !bands.isEmpty || traveled != nil {
            context.setBlendMode(.sourceAtop)
            context.setLineCap(.butt)
            let bandWidth = fillWidth + 1 / safeZoom
            context.setLineWidth(bandWidth)
            for band in bands {
                paint(band.stroke, color: band.color, in: context, tile: layerRect, width: bandWidth)
            }
            if let traveled {
                paint(traveled, color: gray, in: context, tile: layerRect, width: bandWidth)
            }
        }
        context.endTransparencyLayer()
        context.restoreGState()
    }

    private func paint(_ stroke: Stroke, color: CGColor, in context: CGContext, tile: CGRect, width: CGFloat) {
        guard stroke.path.boundingBoxOfPath.insetBy(dx: -width, dy: -width).intersects(tile) else { return }
        context.addPath(stroke.path)
        context.setStrokeColor(color)
        context.strokePath()
        context.setFillColor(color)
        for point in stroke.endpointCaps {
            context.fillEllipse(in: CGRect(x: point.x - width / 2, y: point.y - width / 2,
                                           width: width, height: width))
        }
    }
}
