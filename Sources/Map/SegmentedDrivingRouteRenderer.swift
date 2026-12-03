import MapKit
import UIKit

/// Paint for one continuous route leg. The provider and navigation use different
/// offsets where the ends of two legs are disconnected. Neither path draws that gap.
struct DrivingRoutePaint: Equatable {
    let congestion: [TrafficRouteSlicer.SlicedSegment]
    let traveled: [GeoPoint]

    static func make(legs: [[GeoPoint]], segments: [TrafficSegment], traveledMeters: Double = 0) -> [Self] {
        var providerOffset = 0.0
        var traveledRemaining = traveledMeters
        var previousEnd: GeoPoint?
        return legs.map { points in
            if let previousEnd, let first = points.first {
                providerOffset += previousEnd.distance(to: first)
            }
            let length = TrafficRouteSlicer.polylineLength(points)
            let paint = Self(
                congestion: TrafficRouteSlicer.slice(polyline: points, segments: segments,
                                                     routeStartOffset: providerOffset),
                traveled: TrafficRouteSlicer.prefix(of: points, through: traveledRemaining)
            )
            previousEnd = points.last ?? previousEnd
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
        let points = polyline.points()
        for index in 0..<polyline.pointCount {
            let point = point(for: points[index])
            if index == 0 {
                startPoint = point
                path.move(to: point)
            } else {
                path.addLine(to: point)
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
        guard let first = points.first, points.count > 1 else { return nil }
        let path = CGMutablePath()
        let firstPoint = point(for: MKMapPoint(first.coordinate))
        path.move(to: firstPoint)
        for item in points.dropFirst() { path.addLine(to: point(for: MKMapPoint(item.coordinate))) }
        var caps: [CGPoint] = []
        if firstPoint == startPoint { caps.append(firstPoint) }
        if path.currentPoint == centerline.currentPoint { caps.append(path.currentPoint) }
        return Stroke(path: path, endpointCaps: caps)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard zoomScale > 0 else { return }
        let (bands, traveled) = paintLock.withLock { (self.bands, self.traveled) }
        render(mapRect: rect(for: mapRect), zoomScale: zoomScale, in: context, bands: bands, traveled: traveled)
    }

    private func render(mapRect: CGRect, zoomScale: MKZoomScale, in context: CGContext,
                        bands: [Band], traveled: Stroke?) {
        let casingWidth = RouteStyleSpec.drivingCasingWidth / zoomScale
        let fillWidth = RouteStyleSpec.drivingFillWidth / zoomScale
        let tile = mapRect.insetBy(dx: -casingWidth, dy: -casingWidth)
        guard centerline.boundingBoxOfPath.insetBy(dx: -casingWidth, dy: -casingWidth).intersects(tile) else { return }
        context.saveGState()
        context.setLineJoin(.round)
        context.setLineCap(.round)
        context.setLineWidth(casingWidth)
        context.setStrokeColor(casing)
        context.addPath(centerline)
        context.strokePath()

        // All fill uses exactly the same stroke mask, including its endpoint caps and joins.
        // The extra half point on each painted edge is clipped by the mask.
        context.addPath(centerline.copy(strokingWithWidth: fillWidth, lineCap: .round,
                                        lineJoin: .round, miterLimit: 10))
        context.clip()
        context.setFillColor(RouteStyleSpec.drivingBlue.cgColor)
        context.fill(tile)
        context.setLineCap(.butt)
        let bandWidth = fillWidth + 1 / zoomScale
        context.setLineWidth(bandWidth)
        for band in bands {
            paint(band.stroke, color: band.color, in: context, tile: tile, width: bandWidth)
        }
        if let traveled {
            paint(traveled, color: gray, in: context, tile: tile, width: bandWidth)
        }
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
