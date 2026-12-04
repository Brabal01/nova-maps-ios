import Foundation

/// Pure composition used by both browsing and navigation map surfaces. Keeping it outside the
/// views makes the production marker path testable without a map or an active route.
enum RadarMapComposer {
    static func appending(_ markers: [RadarEnforcementMarker], to content: RouteMapContent) -> RouteMapContent {
        guard !markers.isEmpty else { return content }
        var result = content
        let existing = Set(result.markers.compactMap { marker -> String? in
            if case let .radar(radar) = marker.kind { return radar.id }
            if case let .enforcement(id, _, _, _) = marker.kind { return id }
            return nil
        })
        for marker in markers where !existing.contains(marker.id) {
            result.markers.append(.init(point: marker.point, title: marker.title, kind: .radar(marker)))
        }
        return result
    }

    static func appending(stops: [TransitStopSummary], to content: RouteMapContent) -> RouteMapContent {
        guard !stops.isEmpty else { return content }
        var result = content
        for stop in stops {
            result.markers.append(.init(point: stop.point, title: stop.name, kind: .transitPlace(stop)))
        }
        return result
    }
}
