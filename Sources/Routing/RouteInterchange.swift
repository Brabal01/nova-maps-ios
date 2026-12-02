import Foundation

enum AppleMapsHandoff {
    struct Link {
        let url: URL
        let includesStops: Bool
    }

    static func link(waypoints: [RouteWaypoint], mode: RouteMode, preferences: RoutePreferences,
                     modern: Bool, includeCurrentLocation: Bool) -> Link? {
        guard waypoints.count >= 2, let first = waypoints.first, let last = waypoints.last else { return nil }
        let stops = Array(waypoints.dropFirst().dropLast())
        let supportsStops = modern && mode != .cycling && mode != .transit
        let origin = value(first, includeCurrentLocation: includeCurrentLocation)
        guard origin != nil || first.reference == .currentLocation,
              let destination = value(last, includeCurrentLocation: includeCurrentLocation) else { return nil }
        let stopValues = stops.compactMap { value($0, includeCurrentLocation: includeCurrentLocation) }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"

        if modern {
            components.path = "/directions"
            var query = [URLQueryItem(name: "destination", value: destination),
                         URLQueryItem(name: "mode", value: mode.rawValue)]
            if let origin { query.append(URLQueryItem(name: "source", value: origin)) }
            if supportsStops && stopValues.count == stops.count {
                query += stopValues.map { URLQueryItem(name: "waypoint", value: $0) }
            }
            if mode.supportsDrivingPreferences {
                let avoid = [preferences.avoidTolls ? "tolls" : nil,
                             preferences.avoidHighways ? "highways" : nil].compactMap { $0 }
                if !avoid.isEmpty { query.append(URLQueryItem(name: "avoid", value: avoid.joined(separator: ","))) }
            }
            components.queryItems = query
        } else {
            guard mode != .cycling else { return nil }
            components.path = "/"
            let flag: String
            switch mode {
            case .driving: flag = "d"
            case .walking: flag = "w"
            case .transit: flag = "r"
            case .cycling: return nil
            }
            var query = [URLQueryItem(name: "daddr", value: destination),
                         URLQueryItem(name: "dirflg", value: flag)]
            if let origin { query.append(URLQueryItem(name: "saddr", value: origin)) }
            components.queryItems = query
        }
        let includesStops = stops.isEmpty || (supportsStops && stopValues.count == stops.count)
        return components.url.map { Link(url: $0, includesStops: includesStops) }
    }

    private static func value(_ waypoint: RouteWaypoint, includeCurrentLocation: Bool) -> String? {
        if waypoint.reference == .currentLocation && !includeCurrentLocation { return nil }
        return waypoint.point?.copyText.replacingOccurrences(of: ", ", with: ",")
    }
}

enum RouteSharing {
    static func itinerary(waypoints: [RouteWaypoint], modeName: String, link: AppleMapsHandoff.Link?,
                          includeCurrentLocation: Bool) -> String {
        var lines = [String(localized: "Nova Maps itinerary"), modeName]
        for (index, waypoint) in waypoints.enumerated() {
            let prefix: String
            switch index {
            case 0: prefix = String(localized: "Start")
            case waypoints.count - 1: prefix = String(localized: "Destination")
            default: prefix = String(localized: "Stop \(index)")
            }
            var title = waypoint.title
            if waypoint.reference == .currentLocation, includeCurrentLocation, let point = waypoint.point {
                title += " (\(point.copyText))"
            }
            lines.append("\(prefix) — \(title)")
        }
        if let link {
            lines.append("")
            lines.append(link.includesStops ? String(localized: "Open in Apple Maps") :
                String(localized: "Apple Maps link includes only start and destination"))
            lines.append(link.url.absoluteString)
        }
        return lines.joined(separator: "\n")
    }
}
