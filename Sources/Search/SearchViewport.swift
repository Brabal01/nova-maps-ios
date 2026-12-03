import MapKit

enum SearchViewport {
    static func nearby(_ region: MKCoordinateRegion, location: GeoPoint?, scoped: Bool) -> MKCoordinateRegion {
        if scoped { return region }
        let broad = region.span.latitudeDelta > 0.45 || region.span.longitudeDelta > 0.65
        let center = broad && location.map({ contains($0, in: region) }) == true
            ? location?.coordinate ?? region.center : region.center
        return MKCoordinateRegion(center: center, span: MKCoordinateSpan(
            latitudeDelta: min(0.25, max(0.045, broad ? 0.14 : region.span.latitudeDelta)),
            longitudeDelta: min(0.38, max(0.066, broad ? 0.20 : region.span.longitudeDelta))
        ))
    }

    /// Outlier-safe point selection for camera fitting (works for 1, 2, or N points and across the Date Line).
    static func fitPoints(_ points: [GeoPoint], contextCenter: GeoPoint? = nil,
                          maxRadiusMeters: Double = SearchSpatialAnalyzer.defaultLocalRadiusMeters) -> [GeoPoint] {
        SearchSpatialAnalyzer.filterOutlierPoints(points, contextAnchor: contextCenter, maxRadiusMeters: maxRadiusMeters)
    }

    static func changedMeaningfully(from previous: MKCoordinateRegion, to next: MKCoordinateRegion) -> Bool {
        guard let a = GeoPoint(coordinate: previous.center), let b = GeoPoint(coordinate: next.center) else { return false }
        let latitude = max(0.0001, previous.span.latitudeDelta)
        let longitude = max(0.0001, previous.span.longitudeDelta)
        let size = max(latitude, longitude * max(0.15, cos(a.latitude * .pi / 180))) * 111_000
        let scale = max(next.span.latitudeDelta / latitude, next.span.longitudeDelta / longitude)
        let inverse = max(latitude / max(0.0001, next.span.latitudeDelta),
                          longitude / max(0.0001, next.span.longitudeDelta))
        return a.distance(to: b) > max(130, size * 0.27) || scale > 1.65 || inverse > 1.65
    }

    static func contains(_ point: GeoPoint, in region: MKCoordinateRegion) -> Bool {
        SearchSpatialAnalyzer.contains(point, in: region, marginFactor: 1.0)
    }

    /// Expands a region smoothly for "Search wider area" without jumping to continental scale.
    static func expandedRegion(from region: MKCoordinateRegion, factor: Double = 2.6) -> MKCoordinateRegion {
        let clampedLat = min(0.85, max(0.08, region.span.latitudeDelta * factor))
        let clampedLon = min(1.25, max(0.10, region.span.longitudeDelta * factor))
        return MKCoordinateRegion(
            center: region.center,
            span: MKCoordinateSpan(latitudeDelta: clampedLat, longitudeDelta: clampedLon)
        )
    }
}
