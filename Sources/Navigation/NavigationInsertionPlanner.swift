import Foundation

/// Pure direction-aware insertion planning for an active navigation route.
///
/// The tapped place is projected against the current route geometry, not ranked by straight-line
/// distance to remaining stops. The result is the index in `remaining` before which the new stop
/// should be inserted; the destination always stays last.
enum NavigationInsertionPlanner {
    static func nearestRouteOffset(to point: GeoPoint,
                                   in geometry: RouteGeometryIndex) -> Double? {
        var best: (distance: Double, offset: Double)?
        for segment in geometry.segments {
            let middle = NavigationMath.interpolate(segment.a, segment.b, 0.5)
            let distance = middle.distance(to: point)
            if best == nil || distance < best!.distance {
                best = (distance, segment.start + segment.length * 0.5)
            }
        }
        return best?.offset
    }

    static func bestIndex(for point: GeoPoint, remaining: [RouteWaypoint],
                          geometry: RouteGeometryIndex) -> Int {
        guard remaining.count > 1 else { return 0 }
        guard let placeOffset = nearestRouteOffset(to: point, in: geometry) else {
            return max(0, remaining.count - 1)
        }
        for index in 0..<(remaining.count - 1) {
            guard let targetPoint = remaining[index].point,
                  let offset = nearestRouteOffset(to: targetPoint, in: geometry) else { continue }
            if offset > placeOffset { return index }
        }
        return remaining.count - 1
    }
}
