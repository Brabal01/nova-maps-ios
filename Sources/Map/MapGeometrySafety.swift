import CoreLocation
import MapKit
import UIKit

/// Pure geometry validation and clamping helpers that prevent MapKit `NSInvalidArgumentException`
/// crashes, NaN regions, and inverted edgePadding rects on iOS.
enum MapGeometrySafety {
    static let minimumSpanDegrees: CLLocationDegrees = 0.0002
    static let maximumLatitudeSpanDegrees: CLLocationDegrees = 160.0
    static let maximumLongitudeSpanDegrees: CLLocationDegrees = 340.0

    /// Returns a MapKit-safe coordinate region or `nil` if the center coordinates are non-finite.
    static func sanitizedRegion(_ region: MKCoordinateRegion) -> MKCoordinateRegion? {
        let lat = region.center.latitude
        let lon = region.center.longitude
        let latDelta = region.span.latitudeDelta
        let lonDelta = region.span.longitudeDelta
        guard lat.isFinite, lon.isFinite, latDelta.isFinite, lonDelta.isFinite else { return nil }
        guard abs(lat) <= 90, abs(lon) <= 180 else { return nil }

        let safeLat = max(-85.0, min(85.0, lat))
        let safeLon = max(-180.0, min(180.0, lon))
        let safeLatDelta = max(minimumSpanDegrees, min(maximumLatitudeSpanDegrees, abs(latDelta)))
        let safeLonDelta = max(minimumSpanDegrees, min(maximumLongitudeSpanDegrees, abs(lonDelta)))
        let center = CLLocationCoordinate2D(latitude: safeLat, longitude: safeLon)
        guard CLLocationCoordinate2DIsValid(center) else { return nil }
        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: safeLatDelta, longitudeDelta: safeLonDelta)
        )
    }

    /// Clamps edge padding so MapKit always retains at least 32% usable vertical space
    /// and 55% usable horizontal space, preventing inverted rects when bottom panels expand.
    static func safeEdgePadding(
        top: CGFloat,
        left: CGFloat,
        bottom: CGFloat,
        right: CGFloat,
        bounds: CGSize
    ) -> UIEdgeInsets {
        guard bounds.width.isFinite, bounds.height.isFinite, bounds.width > 0, bounds.height > 0 else {
            return .zero
        }
        var t = top.isFinite ? max(0, top) : 0
        var l = left.isFinite ? max(0, left) : 0
        var b = bottom.isFinite ? max(0, bottom) : 0
        var r = right.isFinite ? max(0, right) : 0

        let maxVertical = bounds.height * 0.68
        if t + b > maxVertical, t + b > 0 {
            let scale = maxVertical / (t + b)
            t *= scale
            b *= scale
        }

        let maxHorizontal = bounds.width * 0.45
        if l + r > maxHorizontal, l + r > 0 {
            let scale = maxHorizontal / (l + r)
            l *= scale
            r *= scale
        }

        return UIEdgeInsets(top: t, left: l, bottom: b, right: r)
    }

    /// Expands a finite `MKMapRect` to at least `minimumMeters` (and optionally caps at `maximumMeters`)
    /// around its center without overflowing `MKMapRect.world`.
    static func safeMapRect(
        _ rect: MKMapRect,
        minimumMeters: Double,
        maximumMeters: Double? = nil,
        atLatitude latitude: Double
    ) -> MKMapRect? {
        guard rect.origin.x.isFinite, rect.origin.y.isFinite,
              rect.size.width.isFinite, rect.size.height.isFinite,
              rect.size.width >= 0, rect.size.height >= 0,
              latitude.isFinite, abs(latitude) <= 90,
              minimumMeters.isFinite, minimumMeters > 0 else { return nil }

        let safeLat = max(-85.0, min(85.0, latitude))
        let pointsPerMeter = MKMapPointsPerMeterAtLatitude(safeLat)
        guard pointsPerMeter.isFinite, pointsPerMeter > 0 else { return nil }

        let minPoints = min(MKMapRect.world.size.width * 0.5, pointsPerMeter * minimumMeters)
        var targetWidth = max(rect.size.width, minPoints)
        var targetHeight = max(rect.size.height, minPoints)

        if let maximumMeters, maximumMeters.isFinite, maximumMeters >= minimumMeters {
            let maxPoints = min(MKMapRect.world.size.width * 0.85, pointsPerMeter * maximumMeters)
            targetWidth = min(targetWidth, maxPoints)
            targetHeight = min(targetHeight, maxPoints)
        }

        // A caller that unwraps coordinates across the antimeridian can produce a rect wider than
        // the world or with a negative origin. `setVisibleMapRect` raises an invalid-region
        // exception for those, so the target size is capped to the world and the origin is shifted
        // back inside it while keeping the requested size.
        let world = MKMapRect.world
        targetWidth = min(targetWidth, world.size.width)
        targetHeight = min(targetHeight, world.size.height)

        let midX = rect.origin.x + rect.size.width * 0.5
        let midY = rect.origin.y + rect.size.height * 0.5
        let clampedX = min(max(midX - targetWidth * 0.5, world.minX), max(world.minX, world.maxX - targetWidth))
        let clampedY = min(max(midY - targetHeight * 0.5, world.minY), max(world.minY, world.maxY - targetHeight))
        let result = MKMapRect(
            x: clampedX,
            y: clampedY,
            width: targetWidth,
            height: targetHeight
        )
        guard result.origin.x.isFinite, result.origin.y.isFinite,
              result.size.width.isFinite, result.size.height.isFinite,
              result.size.width > 0, result.size.height > 0 else { return nil }
        return result
    }
}
