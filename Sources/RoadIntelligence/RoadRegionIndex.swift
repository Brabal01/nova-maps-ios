import Foundation

/// Generalized Natural Earth country boundaries with a conservative interior margin.
struct RoadRegionIndex: Sendable {
    private struct Polygon: Sendable {
        let exterior: [GeoPoint]
        let holes: [[GeoPoint]]
        let bounds: RoadBounds

        init?(_ rings: [[[Double]]]) {
            let coordinates = rings.map { ring in
                ring.compactMap { point in
                    point.count == 2 ? GeoPoint(latitude: point[1], longitude: point[0]) : nil
                }
            }
            guard let exterior = coordinates.first, exterior.count >= 4,
                  let south = exterior.map(\.latitude).min(), let north = exterior.map(\.latitude).max(),
                  let west = exterior.map(\.longitude).min(), let east = exterior.map(\.longitude).max() else { return nil }
            self.exterior = exterior
            holes = Array(coordinates.dropFirst())
            bounds = RoadBounds(south: south, west: west, north: north, east: east)
        }

        func contains(_ point: GeoPoint) -> Bool {
            guard (bounds.south...bounds.north).contains(point.latitude),
                  (bounds.west...bounds.east).contains(point.longitude),
                  inside(point, ring: exterior), !holes.contains(where: { inside(point, ring: $0) }) else { return false }
            return ([exterior] + holes).allSatisfy { ring in
                zip(ring, ring.dropFirst()).allSatisfy { a, b in
                    NavigationMath.project(point, from: a, to: b).distance > 8_000
                }
            }
        }

        private func inside(_ point: GeoPoint, ring: [GeoPoint]) -> Bool {
            var inside = false
            for (a, b) in zip(ring, ring.dropFirst()) where (a.latitude > point.latitude) != (b.latitude > point.latitude) {
                let crossing = a.longitude + (b.longitude - a.longitude) * (point.latitude - a.latitude) / (b.latitude - a.latitude)
                if point.longitude < crossing { inside.toggle() }
            }
            return inside
        }
    }

    private let countries: [String: [Polygon]]

    init(bundle: Bundle = .main) {
        let outlines = bundle.url(forResource: "RoadCountries", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: [[[[Double]]]]].self, from: $0) } ?? [:]
        countries = outlines.mapValues { $0.compactMap(Polygon.init) }
    }

    func country(at point: GeoPoint) -> String? {
        let matches = countries.filter { $0.value.contains { $0.contains(point) } }
        return matches.count == 1 ? matches.first?.key : nil
    }

    static func timeZone(for country: String?) -> TimeZone? {
        let identifiers: [String: String] = [
            "CZ": "Europe/Prague", "SK": "Europe/Bratislava", "PL": "Europe/Warsaw",
            "AT": "Europe/Vienna", "DE": "Europe/Berlin", "HU": "Europe/Budapest",
            "IT": "Europe/Rome", "FR": "Europe/Paris", "CH": "Europe/Zurich",
            "GB": "Europe/London", "IE": "Europe/Dublin", "NL": "Europe/Amsterdam",
            "ES": "Europe/Madrid", "PT": "Europe/Lisbon", "SE": "Europe/Stockholm",
            "NO": "Europe/Oslo", "DK": "Europe/Copenhagen", "BE": "Europe/Brussels",
            "US": "America/New_York", "CA": "America/Toronto", "BR": "America/Sao_Paulo",
            "JP": "Asia/Tokyo", "KR": "Asia/Seoul", "SG": "Asia/Singapore",
            "IN": "Asia/Kolkata", "AU": "Australia/Sydney", "NZ": "Pacific/Auckland",
            "ZA": "Africa/Johannesburg"
        ]
        return country.flatMap { identifiers[$0.uppercased()] }.flatMap(TimeZone.init(identifier:))
    }
}
