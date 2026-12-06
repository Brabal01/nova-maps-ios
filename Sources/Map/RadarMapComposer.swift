import Foundation

/// Pure composition used by both browsing and navigation map surfaces. Keeping it outside the
/// views makes the production marker path testable without a map or an active route.
enum RadarMapComposer {
    static func appending(_ markers: [RadarEnforcementMarker], to content: RouteMapContent) -> RouteMapContent {
        guard !markers.isEmpty else { return content }
        var result = content
        var existingIDs = Set<String>()
        var existingEnforcement: [(point: GeoPoint, kind: SpeedCameraEncounter.Kind, role: RadarEnforcementMarker.Role)] = []
        for marker in result.markers {
            switch marker.kind {
            case let .radar(radar):
                existingIDs.insert(radar.id)
                existingEnforcement.append((radar.point, radar.kind, radar.role))
            case let .enforcement(id, kind, role, _):
                existingIDs.insert(id)
                let mappedRole: RadarEnforcementMarker.Role = switch role {
                case .sectionStart: .sectionStart
                case .sectionEnd: .sectionEnd
                case .device: .device
                }
                existingEnforcement.append((marker.point, kind, mappedRole))
            default:
                continue
            }
        }
        for marker in markers {
            guard !existingIDs.contains(marker.id) else { continue }
            let isCoincidentSameKind = existingEnforcement.contains { existing in
                existing.kind == marker.kind &&
                    existing.role == marker.role &&
                    existing.point.distance(to: marker.point) <= 15
            }
            guard !isCoincidentSameKind else { continue }
            existingIDs.insert(marker.id)
            existingEnforcement.append((marker.point, marker.kind, marker.role))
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
