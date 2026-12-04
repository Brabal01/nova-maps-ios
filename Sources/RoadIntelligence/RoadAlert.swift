import Foundation

/// Provider-independent road alert model. Providers keep their own networking, credentials and
/// licensing; this type is the only shape the navigation and presentation layers consume.
enum RoadAlertCategory: String, Codable, CaseIterable, Sendable {
    case accident
    case hazard
    case roadworks
    case closure
    case congestion
    case fixedCamera
    case redLightCamera
    case averageSpeedSection
    case mobileEnforcement
    case other

    var isEnforcement: Bool {
        switch self {
        case .fixedCamera, .redLightCamera, .averageSpeedSection, .mobileEnforcement:
            return true
        default:
            return false
        }
    }
}

enum RoadAlertSource: String, Codable, Sendable {
    case openStreetMap
    case autobahn
    case tomTom
    case wazePartner
    case publicIncidentFeed
    case unknown
}

enum RoadAlertSeverity: String, Codable, Sendable {
    case unknown
    case minor
    case moderate
    case major
    case closure
}

struct RoadAlertBounds: Equatable, Sendable {
    let south: Double
    let west: Double
    let north: Double
    let east: Double

    func contains(_ point: GeoPoint) -> Bool {
        point.latitude >= min(south, north) && point.latitude <= max(south, north)
            && point.longitude >= min(west, east) && point.longitude <= max(west, east)
    }
}

struct RoadAlert: Identifiable, Equatable, Sendable {
    /// Provider-scoped stable identity. `RoadAlertStore` prefixes the source.
    let id: String
    let category: RoadAlertCategory
    let source: RoadAlertSource
    let point: GeoPoint
    let geometry: [GeoPoint]
    let directionBearing: Double?
    let roadIdentity: String?
    let severity: RoadAlertSeverity
    let reportedAt: Date
    let updatedAt: Date
    let expiresAt: Date?
    /// Only present when the source actually provides it. Never invented.
    let confidence: Double?
    let speedLimit: RoadSpeedLimit?
    let title: String?
    let attribution: String
    /// Optional shared identity for authorised cross-provider association. Without it, alerts from
    /// different providers are intentionally kept separate.
    let canonicalID: String?

    var storeKey: String { "\(source.rawValue)|\(id)" }

    func isFresh(at date: Date) -> Bool {
        guard reportedAt <= date.addingTimeInterval(30) else { return false }
        if let expiresAt { return date < expiresAt }
        return true
    }
}

enum RoadAlertError: Error, Equatable {
    case unavailable
    case unauthorized
    case rateLimited
    case invalidResponse
}

protocol RoadAlertProvider: Sendable {
    var source: RoadAlertSource { get }
    var attribution: String { get }
    func alerts(in bounds: RoadAlertBounds, now: Date) async throws -> [RoadAlert]
}

/// Bounded, provider-aware alert store. It expires stale reports, deduplicates within a provider
/// by stable id, and only merges across providers when an authorised shared canonical id exists.
struct RoadAlertStore: Sendable {
    private(set) var alerts: [String: RoadAlert] = [:]
    private(set) var expiredCount = 0
    private(set) var duplicateCount = 0

    mutating func ingest(_ incoming: [RoadAlert], now: Date) {
        for alert in incoming where alert.isFresh(at: now) {
            let key = alert.storeKey
            if let existing = alerts[key] {
                if alert.updatedAt > existing.updatedAt { alerts[key] = alert }
                duplicateCount += 1
                continue
            }
            if let canonicalID = alert.canonicalID {
                let merged = alerts.values.first {
                    $0.canonicalID == canonicalID && $0.category == alert.category
                }
                if let merged {
                    if alert.updatedAt > merged.updatedAt {
                        alerts.removeValue(forKey: merged.storeKey)
                        alerts[alert.storeKey] = alert
                    }
                    duplicateCount += 1
                    continue
                }
            }
            alerts[key] = alert
        }
        expire(now: now)
        if alerts.count > 500 {
            let excess = alerts.count - 500
            for key in Array(alerts.keys).prefix(excess) { alerts.removeValue(forKey: key) }
        }
    }

    mutating func expire(now: Date) {
        let stale = alerts.filter { !$0.value.isFresh(at: now) }.map { $0.key }
        expiredCount += stale.count
        for key in stale { alerts.removeValue(forKey: key) }
    }

    func relevant(to point: GeoPoint, within meters: Double, bearing: Double?) -> [RoadAlert] {
        let radius = min(20_000, max(50, meters))
        return alerts.values.filter { alert in
            guard alert.point.distance(to: point) <= radius else { return false }
            guard let bearing, let direction = alert.directionBearing else { return true }
            return abs(NavigationMath.delta(bearing, direction)) <= 60
        }.sorted { $0.point.distance(to: point) < $1.point.distance(to: point) }
    }
}

/// Adapter for the OSM enforcement index. This is static mapped data, not a live community feed.
enum OSMEnforcementAlertAdapter {
    static func alerts(from provider: SpeedCameraProvider) -> [RoadAlert] {
        provider.sections.compactMap { section in
            let category: RoadAlertCategory
            switch section.kind {
            case .fixedSpeed: category = .fixedCamera
            case .redLight: category = .redLightCamera
            case .averageSpeed: category = .averageSpeedSection
            case .mobileEnforcement: category = .mobileEnforcement
            case .combinedSpeedAndRedLight: category = .fixedCamera
            }
            guard category != .mobileEnforcement else { return nil }
            return RoadAlert(
                id: String(section.id),
                category: category,
                source: .openStreetMap,
                point: section.marker,
                geometry: [section.entryPoint, section.exitPoint],
                directionBearing: nil,
                roadIdentity: "osm-way-\(section.segments.first?.wayID ?? 0)",
                severity: .unknown,
                reportedAt: Date(timeIntervalSince1970: 0),
                updatedAt: Date(timeIntervalSince1970: 0),
                expiresAt: nil,
                confidence: nil,
                speedLimit: section.limit,
                title: section.kind.title,
                attribution: "© OpenStreetMap contributors",
                canonicalID: "osm-enforcement-\(section.id)"
            )
        }
    }
}
