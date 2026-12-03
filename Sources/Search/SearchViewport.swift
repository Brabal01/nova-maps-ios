import MapKit

enum SearchViewport {
    static func nearby(_ region: MKCoordinateRegion, location: GeoPoint?, scoped: Bool) -> MKCoordinateRegion {
        if scoped { return region }
        let broad = region.span.latitudeDelta > 0.65 || region.span.longitudeDelta > 0.85
        let center = broad && location.map({ contains($0, in: region) }) == true
            ? location?.coordinate ?? region.center : region.center
        return MKCoordinateRegion(center: center, span: MKCoordinateSpan(
            latitudeDelta: min(0.30, max(0.045, broad ? 0.16 : region.span.latitudeDelta)),
            longitudeDelta: min(0.45, max(0.066, broad ? 0.22 : region.span.longitudeDelta))
        ))
    }

    static func fitPoints(_ points: [GeoPoint]) -> [GeoPoint] {
        let ranked = Array(points.prefix(40))
        guard ranked.count >= 3 else { return ranked }

        // A medoid center drawn from actual results works at the date line and rejects distant outliers
        // so a single faraway result never zooms the map out excessively during category search.
        let center = ranked.min { a, b in
            ranked.reduce(0) { $0 + a.distance(to: $1) } < ranked.reduce(0) { $0 + b.distance(to: $1) }
        }
        guard let center else { return ranked }
        let distances = ranked.map { center.distance(to: $0) }.sorted()
        let median = distances[distances.count / 2]
        let radius = max(1_800, median * 3.0)
        let nearby = ranked.filter { center.distance(to: $0) <= radius }
        return nearby.count >= max(2, (ranked.count * 2 + 2) / 3) ? nearby : ranked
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

    private static func contains(_ point: GeoPoint, in region: MKCoordinateRegion) -> Bool {
        let longitudeDelta = abs((point.longitude - region.center.longitude).truncatingRemainder(dividingBy: 360))
        return abs(point.latitude - region.center.latitude) <= region.span.latitudeDelta / 2 &&
            min(longitudeDelta, 360 - longitudeDelta) <= region.span.longitudeDelta / 2
    }
}
