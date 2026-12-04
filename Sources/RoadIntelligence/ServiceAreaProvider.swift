import Foundation

/// One mapped motorway service area or rest area. Facilities are reported only when the exact OSM
/// element carries the tag; absence means unknown, never unavailable.
struct ServiceArea: Identifiable, Equatable, Sendable {
    enum Kind: String, Equatable, Sendable {
        case services
        case restArea
    }

    enum Facility: String, CaseIterable, Equatable, Sendable {
        case fuel, charging, restaurant, toilets, parking, shop

        var title: String {
            switch self {
            case .fuel: String(localized: "Fuel")
            case .charging: String(localized: "Charging")
            case .restaurant: String(localized: "Food")
            case .toilets: String(localized: "Toilets")
            case .parking: String(localized: "Parking")
            case .shop: String(localized: "Shop")
            }
        }

        var symbol: String {
            switch self {
            case .fuel: "fuelpump.fill"
            case .charging: "bolt.car.fill"
            case .restaurant: "fork.knife"
            case .toilets: "figure.dress.line.vertical.figure"
            case .parking: "parkingsign"
            case .shop: "cart.fill"
            }
        }
    }

    let id: String
    let name: String?
    let kind: Kind
    let point: GeoPoint
    let facilities: Set<Facility>
    let distance: Double

    var title: String {
        name ?? (kind == .services ? String(localized: "Service area") : String(localized: "Rest area"))
    }

    var waypoint: RouteWaypoint {
        RouteWaypoint.coordinate(point, title: title)
    }
}

/// User-initiated, cache-first Overpass lookup for `highway=services` and `highway=rest_area`.
/// The query is bounded to the user's own reliable current position; no route geometry is sent.
actor ServiceAreaProvider {
    static let shared = ServiceAreaProvider()

    static let radius: Double = 30_000
    static let freshness: TimeInterval = 15 * 60
    private static let maximumCacheEntries = 8
    private static let maximumResults = 40

    private let client = OverpassClient()
    private var cache: [String: (areas: [ServiceArea], fetchedAt: Date)] = [:]
    private var inFlight: [String: Task<[ServiceArea], Error>] = [:]

    func areas(near point: GeoPoint, course: Double?, now: Date = Date()) async throws -> [ServiceArea] {
        let key = cacheKey(point)
        if let entry = cache[key], now.timeIntervalSince(entry.fetchedAt) < Self.freshness {
            return Self.filter(entry.areas, from: point, course: course)
        }
        if let task = inFlight[key] {
            return Self.filter(try await task.value, from: point, course: course)
        }
        let task = Task { [client] in
            try await Self.fetch(client: client, near: point)
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        let areas = try await task.value
        cache[key] = (areas: areas, fetchedAt: now)
        if cache.count > Self.maximumCacheEntries,
           let oldest = cache.min(by: { $0.value.fetchedAt < $1.value.fetchedAt }) {
            cache.removeValue(forKey: oldest.key)
        }
        return Self.filter(areas, from: point, course: course)
    }

    private func cacheKey(_ point: GeoPoint) -> String {
        "\(Int((point.latitude * 50).rounded())):\(Int((point.longitude * 50).rounded()))"
    }

    private nonisolated static func fetch(client: OverpassClient, near point: GeoPoint) async throws -> [ServiceArea] {
        let query = """
        [out:json][timeout:12];
        (
          nwr[highway=services](around:\(Int(radius)),\(point.latitude),\(point.longitude));
          nwr[highway=rest_area](around:\(Int(radius)),\(point.latitude),\(point.longitude));
        );
        out center tags;
        """
        let (data, response) = try await client.fetch(query: query)
        guard response.statusCode == 200 else {
            throw RoadDataError.http(response.statusCode)
        }
        return try decode(data)
    }

    private nonisolated static func decode(_ data: Data) throws -> [ServiceArea] {
        struct Payload: Decodable {
            struct Element: Decodable {
                struct Center: Decodable { let lat: Double; let lon: Double }
                let type: String
                let id: Int
                let lat: Double?
                let lon: Double?
                let center: Center?
                let tags: [String: String]?
            }
            let elements: [Element]
        }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            throw RoadDataError.invalidData
        }
        var seen = Set<String>()
        var areas: [ServiceArea] = []
        for element in payload.elements {
            let latitude = element.lat ?? element.center?.lat
            let longitude = element.lon ?? element.center?.lon
            guard let latitude, let longitude,
                  let point = GeoPoint(latitude: latitude, longitude: longitude) else { continue }
            let tags = element.tags ?? [:]
            let highway = tags["highway"] ?? ""
            let kind: ServiceArea.Kind = highway == "rest_area" ? .restArea : .services
            let identity = "\(element.type)/\(element.id)"
            guard seen.insert(identity).inserted else { continue }
            areas.append(ServiceArea(
                id: identity,
                name: tags["name"].flatMap { $0.isEmpty ? nil : $0 },
                kind: kind,
                point: point,
                facilities: facilities(tags),
                distance: 0
            ))
        }
        return areas
    }

    private nonisolated static func facilities(_ tags: [String: String]) -> Set<ServiceArea.Facility> {
        var result = Set<ServiceArea.Facility>()
        if tags["fuel"] == "yes" || tags["amenity"] == "fuel" { result.insert(.fuel) }
        if tags["charging_station"] != nil || tags["amenity"] == "charging_station" ||
            tags["fuel:electric"] == "yes" { result.insert(.charging) }
        if tags["restaurant"] == "yes" || ["restaurant", "fast_food", "cafe"].contains(tags["amenity"] ?? "") {
            result.insert(.restaurant)
        }
        if tags["toilets"] == "yes" || tags["amenity"] == "toilets" { result.insert(.toilets) }
        if tags["parking"] == "yes" || tags["amenity"] == "parking" { result.insert(.parking) }
        if tags["shop"] != nil { result.insert(.shop) }
        return result
    }

    private nonisolated static func filter(_ areas: [ServiceArea], from point: GeoPoint,
                               course: Double?) -> [ServiceArea] {
        let mapped = areas.compactMap { area -> ServiceArea? in
            let distance = point.distance(to: area.point)
            guard distance <= radius else { return nil }
            if let course, course.isFinite, (0..<360).contains(course) {
                let bearing = NavigationMath.bearing(point, area.point)
                let delta = abs(NavigationMath.delta(bearing, course))
                // Keep the forward cone plus a small margin; areas behind the vehicle are not
                // "ahead" even if they are close.
                guard delta <= 85 else { return nil }
            }
            return ServiceArea(id: area.id, name: area.name, kind: area.kind, point: area.point,
                               facilities: area.facilities, distance: distance)
        }
        return Array(mapped.sorted { $0.distance < $1.distance }.prefix(maximumResults))
    }
}
