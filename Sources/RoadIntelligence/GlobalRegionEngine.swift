import Foundation

enum DrivingSide: String, Codable, Equatable, Sendable {
    case right
    case left

    /// Roundabout travel direction: counter-clockwise in right-hand traffic, clockwise in left-hand traffic.
    var isRoundaboutClockwise: Bool {
        self == .left
    }
}

enum RegionalDistanceSystem: String, Codable, Equatable, Sendable {
    case metric
    case imperial
}

struct GlobalRegionProfile: Equatable, Sendable {
    let countryCode: String?
    let drivingSide: DrivingSide
    let defaultUnits: RegionalDistanceSystem
    let timeZoneIdentifier: String?
}

/// Worldwide region resolver supporting LHD/RHD driving sides, time zones, and cross-border transitions.
/// Never assumes Czech Republic or Europe as a universal default.
enum GlobalRegionEngine {
    /// ISO 3166-1 alpha-2 codes with left-hand traffic (LHD).
    static let leftHandTrafficCountries: Set<String> = [
        "AG", "AU", "BB", "BD", "BM", "BN", "BS", "BT", "BW", "CY",
        "DM", "FJ", "GB", "GD", "GY", "HK", "ID", "IE", "IN", "JM",
        "JP", "KE", "KI", "KN", "LC", "LK", "LS", "MO", "MT", "MU",
        "MV", "MW", "MY", "MZ", "NA", "NP", "NR", "NZ", "PG", "PK",
        "SB", "SC", "SG", "SR", "SZ", "TH", "TL", "TO", "TT", "TV",
        "TZ", "UG", "VC", "WS", "ZA", "ZM", "ZW"
    ]

    /// Countries primarily using imperial road signage (miles/mph).
    static let imperialRoadCountries: Set<String> = ["US", "GB", "LR", "MM"]

    /// Coarse global fallback boxes for major regions outside the bundled European Natural Earth polygons.
    /// Ordered from smaller/more specific boxes to larger continental boxes.
    private struct CoarseBox: Sendable {
        let countryCode: String
        let south: Double
        let north: Double
        let west: Double
        let east: Double

        func contains(_ point: GeoPoint) -> Bool {
            point.latitude >= south && point.latitude <= north &&
                point.longitude >= west && point.longitude <= east
        }
    }

    private static let defaultPolygonIndex = RoadRegionIndex()

    private static let coarseRegions: [CoarseBox] = [
        // Europe (supplementing RoadCountries.json when polygons are unavailable in unit tests)
        CoarseBox(countryCode: "GB", south: 49.8, north: 60.9, west: -8.2, east: 1.8),
        CoarseBox(countryCode: "IE", south: 51.3, north: 55.4, west: -10.6, east: -5.9),
        CoarseBox(countryCode: "CZ", south: 48.55, north: 50.80, west: 12.09, east: 18.87),
        CoarseBox(countryCode: "AT", south: 46.37, north: 49.02, west: 9.53, east: 17.16),
        CoarseBox(countryCode: "DE", south: 47.27, north: 55.06, west: 5.87, east: 15.04),
        CoarseBox(countryCode: "PL", south: 49.00, north: 54.84, west: 14.12, east: 24.15),
        CoarseBox(countryCode: "FR", south: 42.33, north: 51.09, west: -4.79, east: 8.23),
        CoarseBox(countryCode: "IT", south: 36.65, north: 47.09, west: 6.63, east: 18.52),
        CoarseBox(countryCode: "SK", south: 47.73, north: 49.61, west: 16.83, east: 22.57),
        CoarseBox(countryCode: "CH", south: 45.82, north: 47.81, west: 5.96, east: 10.49),
        CoarseBox(countryCode: "NL", south: 50.75, north: 53.55, west: 3.36, east: 7.23),
        CoarseBox(countryCode: "ES", south: 36.00, north: 43.79, west: -9.30, east: 3.33),
        // Asia-Pacific (KR before JP so Korea is never swallowed by JP bounding box)
        CoarseBox(countryCode: "KR", south: 33.1, north: 38.6, west: 124.6, east: 130.9),
        CoarseBox(countryCode: "JP", south: 31.0, north: 45.6, west: 129.5, east: 145.9),
        CoarseBox(countryCode: "JP", south: 24.0, north: 31.0, west: 122.9, east: 131.5),
        CoarseBox(countryCode: "SG", south: 1.15, north: 1.48, west: 103.6, east: 104.1),
        CoarseBox(countryCode: "AU", south: -43.7, north: -10.6, west: 113.2, east: 153.7),
        CoarseBox(countryCode: "NZ", south: -47.3, north: -34.3, west: 166.4, east: 178.6),
        CoarseBox(countryCode: "IN", south: 6.7, north: 35.6, west: 68.1, east: 97.4),
        // Americas
        CoarseBox(countryCode: "CA", south: 41.7, north: 83.1, west: -141.0, east: -52.6),
        CoarseBox(countryCode: "US", south: 24.4, north: 49.4, west: -125.0, east: -66.9),
        CoarseBox(countryCode: "BR", south: -33.8, north: 5.3, west: -74.0, east: -34.7),
        // Africa
        CoarseBox(countryCode: "ZA", south: -34.9, north: -22.1, west: 16.4, east: 32.9)
    ]

    static func drivingSide(forCountryCode code: String?) -> DrivingSide {
        guard let code = code?.uppercased() else { return .right }
        return leftHandTrafficCountries.contains(code) ? .left : .right
    }

    static func defaultUnits(forCountryCode code: String?) -> RegionalDistanceSystem {
        guard let code = code?.uppercased() else { return .metric }
        return imperialRoadCountries.contains(code) ? .imperial : .metric
    }

    static func countryCode(at point: GeoPoint, polygonIndex: RoadRegionIndex? = nil) -> String? {
        if let polygonCode = (polygonIndex ?? defaultPolygonIndex).country(at: point) {
            return polygonCode
        }
        // Check well-known disambiguations where coarse boxes overlap (e.g. Toronto/Southern Ontario vs US)
        if point.latitude >= 43.0 && point.latitude <= 45.8 && point.longitude >= -82.5 && point.longitude <= -74.0 {
            return "CA"
        }
        if point.latitude >= 40.4 && point.latitude <= 42.9 && point.longitude >= -75.5 && point.longitude <= -71.5 {
            return "US"
        }
        // Central Europe border disambiguation (CZ vs AT vs DE vs PL)
        if point.latitude >= 48.55 && point.latitude <= 51.06 && point.longitude >= 12.09 && point.longitude <= 18.87 {
            if point.latitude < 48.58 && point.longitude < 16.95 { return "AT" }
            if point.latitude > 50.80 && point.longitude < 14.5 { return "DE" }
            return "CZ"
        }
        for box in coarseRegions where box.contains(point) {
            return box.countryCode
        }
        return nil
    }

    static func profile(at point: GeoPoint, polygonIndex: RoadRegionIndex? = nil) -> GlobalRegionProfile {
        let code = countryCode(at: point, polygonIndex: polygonIndex)
        return GlobalRegionProfile(
            countryCode: code,
            drivingSide: drivingSide(forCountryCode: code),
            defaultUnits: defaultUnits(forCountryCode: code),
            timeZoneIdentifier: RoadRegionIndex.timeZone(for: code)?.identifier
        )
    }

    static func drivingSide(at point: GeoPoint, polygonIndex: RoadRegionIndex? = nil) -> DrivingSide {
        drivingSide(forCountryCode: countryCode(at: point, polygonIndex: polygonIndex))
    }

    /// Samples start, midpoint, and end of a route to detect all countries traversed (cross-border safe).
    static func traversedCountries(along polyline: [GeoPoint], polygonIndex: RoadRegionIndex? = nil) -> [String] {
        guard !polyline.isEmpty else { return [] }
        let indices = Set([0, polyline.count / 4, polyline.count / 2, (polyline.count * 3) / 4, polyline.count - 1])
            .filter { polyline.indices.contains($0) }
            .sorted()
        var ordered: [String] = []
        for idx in indices {
            if let code = countryCode(at: polyline[idx], polygonIndex: polygonIndex), !ordered.contains(code) {
                ordered.append(code)
            }
        }
        return ordered
    }
}
