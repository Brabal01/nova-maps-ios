import Foundation
import MapKit
import UIKit

enum TrafficSeverity: String, Codable, CaseIterable, Sendable, Hashable {
    case normal
    case moderate
    case heavy
    case severe
    case closed
    case unknown

    var rank: Int {
        switch self {
        case .normal, .unknown: 0
        case .moderate: 1
        case .heavy: 2
        case .severe: 3
        case .closed: 4
        }
    }

    var isCongested: Bool {
        rank > 0
    }

    var overlayColor: UIColor {
        switch self {
        case .normal, .unknown:
            UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
        case .moderate:
            UIColor(red: 1.00, green: 0.62, blue: 0.04, alpha: 1.0)
        case .heavy:
            UIColor(red: 1.00, green: 0.23, blue: 0.19, alpha: 1.0)
        case .severe:
            UIColor(red: 0.62, green: 0.11, blue: 0.12, alpha: 1.0)
        case .closed:
            UIColor(red: 0.42, green: 0.05, blue: 0.08, alpha: 1.0)
        }
    }

    var symbolName: String {
        switch self {
        case .normal, .unknown: "car.fill"
        case .moderate: "exclamationmark.triangle.fill"
        case .heavy, .severe: "exclamationmark.octagon.fill"
        case .closed: "xmark.octagon.fill"
        }
    }
}

enum TrafficDataSource: String, Codable, Sendable, Hashable {
    case none
    case appleNativeMapLayer
    case structuredFeed
    case debugSimulation
}

enum TrafficCoverage: String, Codable, Sendable, Hashable {
    case none
    case mapLayerOnly
    case partial
    case full
}

enum TrafficRenderState: String, Equatable, Encodable, Sendable {
    case disabled
    case appleCorridorFallback
    case segmentedActive
    case noData

    static func resolve(integrated: Bool, appleFallback: Bool, provider: RoutingProviderKind,
                        snapshot: RouteTrafficSnapshot?, now: Date = Date()) -> Self {
        guard integrated else { return .disabled }
        if snapshot?.hasMeasuredCongestion(at: now) == true { return .segmentedActive }
        if appleFallback && provider == .apple { return .appleCorridorFallback }
        return .noData
    }

    func showsNativeTraffic(surrounding: Bool) -> Bool {
        surrounding || self == .appleCorridorFallback
    }
}

struct TrafficSegment: Equatable, Identifiable, Sendable {
    let id: UUID
    let startOffsetMeters: Double
    let endOffsetMeters: Double
    let severity: TrafficSeverity
    let delaySeconds: TimeInterval?
    let speedMetersPerSecond: Double?
    let freeFlowSpeedMetersPerSecond: Double?
    let source: TrafficDataSource
    let timestamp: Date
    let providerID: String
    let coverageRegion: String?
    let isMeasured: Bool
    let confidence: Double
    let directionBearingDegrees: Double?
    let isClosure: Bool

    init(
        id: UUID = UUID(),
        startOffsetMeters: Double,
        endOffsetMeters: Double,
        severity: TrafficSeverity,
        delaySeconds: TimeInterval? = nil,
        speedMetersPerSecond: Double? = nil,
        freeFlowSpeedMetersPerSecond: Double? = nil,
        source: TrafficDataSource = .structuredFeed,
        timestamp: Date = Date(),
        providerID: String = "structured",
        coverageRegion: String? = nil,
        isMeasured: Bool = true,
        confidence: Double = 1.0,
        directionBearingDegrees: Double? = nil,
        isClosure: Bool = false
    ) {
        self.id = id
        self.startOffsetMeters = startOffsetMeters
        self.endOffsetMeters = endOffsetMeters
        self.severity = isClosure ? .closed : severity
        self.delaySeconds = delaySeconds
        self.speedMetersPerSecond = speedMetersPerSecond
        self.freeFlowSpeedMetersPerSecond = freeFlowSpeedMetersPerSecond
        self.source = source
        self.timestamp = timestamp
        self.providerID = providerID
        self.coverageRegion = coverageRegion
        self.isMeasured = isMeasured
        self.confidence = confidence
        self.directionBearingDegrees = directionBearingDegrees
        self.isClosure = isClosure || severity == .closed
    }

    func hasEquivalentVisualContent(to other: TrafficSegment) -> Bool {
        abs(startOffsetMeters - other.startOffsetMeters) < 1.0 &&
            abs(endOffsetMeters - other.endOffsetMeters) < 1.0 &&
            severity == other.severity &&
            isClosure == other.isClosure &&
            source == other.source &&
            providerID == other.providerID
    }
}

struct TrafficIncident: Equatable, Identifiable, Sendable {
    let id: String
    let point: GeoPoint
    let title: String
    let severity: TrafficSeverity
    let delaySeconds: TimeInterval?
    let source: TrafficDataSource
}

struct RouteTrafficSnapshot: Equatable, Sendable {
    static let defaultLifetime: TimeInterval = 300

    enum Unavailability: String, Equatable, Encodable, Sendable {
        case appleMapOnly, noAdapter, providerFailure, noMatchingFlow
    }

    enum Availability: String, Equatable, Encodable, Sendable {
        case unavailable, stale, partial, available

        var title: String {
            switch self {
            case .unavailable: String(localized: "Route traffic unavailable")
            case .stale: String(localized: "Route traffic out of date")
            case .partial: String(localized: "Partial route traffic coverage")
            case .available: String(localized: "Route traffic available")
            }
        }
    }

    let routeID: UUID
    let segments: [TrafficSegment]
    let incidents: [TrafficIncident]
    let totalDelaySeconds: TimeInterval?
    let coverage: TrafficCoverage
    let source: TrafficDataSource
    let timestamp: Date
    let advisories: [String]
    let providerID: String
    let providerDisplayName: String
    let regionCode: String?
    let expiresAt: Date
    let observedAt: Date?
    let coverageFraction: Double?
    let receivedObservations: Int
    let unavailability: Unavailability?

    init(
        routeID: UUID,
        segments: [TrafficSegment],
        incidents: [TrafficIncident],
        totalDelaySeconds: TimeInterval?,
        coverage: TrafficCoverage,
        source: TrafficDataSource,
        timestamp: Date,
        advisories: [String],
        providerID: String = "apple-native",
        providerDisplayName: String = "Apple MapKit",
        regionCode: String? = nil,
        expiresAt: Date? = nil,
        observedAt: Date? = nil,
        coverageFraction: Double? = nil,
        receivedObservations: Int = 0,
        unavailability: Unavailability? = nil
    ) {
        self.routeID = routeID
        self.segments = segments
        self.incidents = incidents
        self.totalDelaySeconds = totalDelaySeconds
        self.coverage = coverage
        self.source = source
        self.timestamp = timestamp
        self.advisories = advisories
        self.providerID = providerID
        self.providerDisplayName = providerDisplayName
        self.regionCode = regionCode
        self.expiresAt = expiresAt ?? timestamp.addingTimeInterval(Self.defaultLifetime)
        self.observedAt = observedAt
        self.coverageFraction = coverageFraction
        self.receivedObservations = receivedObservations
        self.unavailability = unavailability
    }

    func availability(at now: Date = Date()) -> Availability {
        guard source == .structuredFeed || source == .debugSimulation else { return .unavailable }
        if isStale(at: now) { return .stale }
        if segments.isEmpty { return .unavailable }
        return coverage == .full ? .available : .partial
    }

    static func accepting(_ candidate: Self?, keeping current: Self?, routeID: UUID, now: Date = Date()) -> Self? {
        let baseline = current?.routeID == routeID ? current : nil
        guard let candidate, candidate.routeID == routeID else { return baseline }
        if let baseline, baseline.source == .structuredFeed {
            if candidate.source == .none { return baseline }
            if !baseline.isStale(at: now), !baseline.segments.isEmpty, candidate.source == .structuredFeed,
               candidate.segments.isEmpty { return baseline }
            if candidate.providerID == baseline.providerID,
               let older = candidate.observedAt, let newest = baseline.observedAt, older < newest {
                return baseline
            }
        }
        return candidate
    }

    var hasStructuredSegments: Bool { hasMeasuredCongestion(at: Date()) }

    func hasMeasuredCongestion(at now: Date) -> Bool {
        guard !isStale(at: now) else { return false }
        return segments.contains {
            $0.isMeasured && ($0.source == .structuredFeed || $0.source == .debugSimulation) &&
                $0.severity.isCongested && $0.endOffsetMeters > $0.startOffsetMeters
        }
    }

    func isStale(at now: Date = Date()) -> Bool {
        now >= expiresAt
    }

    /// Compares visual and routing content while ignoring `timestamp` / `expiresAt` so identical data
    /// never triggers unnecessary MKMapView overlay rebuilds (audit F-016).
    func hasEquivalentVisualContent(to other: RouteTrafficSnapshot?) -> Bool {
        guard let other else { return false }
        guard routeID == other.routeID,
              availability() == other.availability(),
              source == other.source,
              coverage == other.coverage,
              providerID == other.providerID,
              totalDelaySeconds == other.totalDelaySeconds,
              incidents == other.incidents,
              advisories == other.advisories,
              segments.count == other.segments.count else {
            return false
        }
        return zip(segments, other.segments).allSatisfy { $0.hasEquivalentVisualContent(to: $1) }
    }

    var formattedDelay: String? {
        guard !isStale(), let totalDelaySeconds, totalDelaySeconds >= 60 else { return nil }
        let minutes = Int((totalDelaySeconds / 60).rounded())
        return "+\(minutes) min"
    }

    func attribution(showSegments: Bool, showIncidents: Bool, showDelay: Bool) -> String? {
        guard !isStale(),
              (showSegments && !segments.isEmpty) ||
                (showIncidents && !incidents.isEmpty) || (showDelay && formattedDelay != nil) else { return nil }
        switch source {
        case .structuredFeed: return providerDisplayName
        case .debugSimulation: return String(localized: "Simulated traffic")
        case .none, .appleNativeMapLayer: return nil
        }
    }
}

protocol RouteTrafficProvider: Sendable {
    func traffic(for route: RouteAlternative, mode: RouteMode) async -> RouteTrafficSnapshot?
}

struct DefaultRouteTrafficProvider: RouteTrafficProvider {
    let allowDebugPreview: Bool
    private let coordinator: GlobalTrafficCoordinator

    init(allowDebugPreview: Bool = false, coordinator: GlobalTrafficCoordinator = .shared) {
        self.allowDebugPreview = allowDebugPreview
        self.coordinator = coordinator
    }

    func traffic(for route: RouteAlternative, mode: RouteMode) async -> RouteTrafficSnapshot? {
        guard mode == .driving else { return nil }
        let advisories = route.legs.flatMap(\.option.notices)
        let now = Date()

        #if DEBUG
        if allowDebugPreview || ProcessInfo.processInfo.arguments.contains("--nova-uitest-traffic-preview") {
            return Self.debugPreviewSnapshot(for: route, advisories: advisories, timestamp: now)
        }
        #endif

        return await coordinator.traffic(for: route, mode: mode)
    }

    #if DEBUG
    static func debugPreviewSnapshot(
        for route: RouteAlternative,
        advisories: [String] = [],
        timestamp: Date = Date()
    ) -> RouteTrafficSnapshot {
        let legs = route.legs.map(\.option.geometry)
        let totalMeters = legs.reduce(0) { $0 + TrafficRouteSlicer.polylineLength($1) }
        guard totalMeters >= 120 else {
            return RouteTrafficSnapshot(
                routeID: route.id,
                segments: [],
                incidents: [],
                totalDelaySeconds: nil,
                coverage: .none,
                source: .debugSimulation,
                timestamp: timestamp,
                advisories: advisories
            )
        }

        let modStart = totalMeters * 0.22
        let modEnd = totalMeters * 0.40
        let heavyStart = modEnd
        let heavyEnd = totalMeters * 0.62
        let severeStart = heavyEnd
        let severeEnd = totalMeters * 0.72

        let segments: [TrafficSegment] = [
            TrafficSegment(
                startOffsetMeters: modStart,
                endOffsetMeters: modEnd,
                severity: .moderate,
                delaySeconds: 120,
                speedMetersPerSecond: 8.5,
                freeFlowSpeedMetersPerSecond: 13.9,
                source: .debugSimulation,
                timestamp: timestamp
            ),
            TrafficSegment(
                startOffsetMeters: heavyStart,
                endOffsetMeters: heavyEnd,
                severity: .heavy,
                delaySeconds: 240,
                speedMetersPerSecond: 3.8,
                freeFlowSpeedMetersPerSecond: 13.9,
                source: .debugSimulation,
                timestamp: timestamp
            ),
            TrafficSegment(
                startOffsetMeters: severeStart,
                endOffsetMeters: severeEnd,
                severity: .severe,
                delaySeconds: 180,
                speedMetersPerSecond: 1.5,
                freeFlowSpeedMetersPerSecond: 13.9,
                source: .debugSimulation,
                timestamp: timestamp
            )
        ]

        var incidents: [TrafficIncident] = []
        if let anchor = TrafficRouteSlicer.point(atOffsetMeters: (heavyStart + heavyEnd) * 0.5, alongLegs: legs) {
            incidents.append(
                TrafficIncident(
                    id: "debug-incident-\(route.id.uuidString)",
                    point: anchor,
                    title: "Demo traffic preview",
                    severity: .heavy,
                    delaySeconds: 420,
                    source: .debugSimulation
                )
            )
        }

        return RouteTrafficSnapshot(
            routeID: route.id,
            segments: segments,
            incidents: incidents,
            totalDelaySeconds: 540,
            coverage: .full,
            source: .debugSimulation,
            timestamp: timestamp,
            advisories: advisories
        )
    }
    #endif
}

enum TrafficRouteSlicer {
    struct SlicedSegment: Equatable, Sendable {
        let id: UUID
        let severity: TrafficSeverity
        let points: [GeoPoint]
    }

    static func polylineLength(_ polyline: [GeoPoint]) -> Double {
        let clean = sanitize(polyline)
        guard clean.count >= 2 else { return 0 }
        var total = 0.0
        for index in 1..<clean.count {
            total += clean[index - 1].distance(to: clean[index])
        }
        return total
    }

    static func point(atOffsetMeters offset: Double, alongLegs legs: [[GeoPoint]]) -> GeoPoint? {
        var remaining = offset
        for leg in legs {
            let length = polylineLength(leg)
            if remaining <= length { return point(atOffsetMeters: remaining, along: leg) }
            remaining -= length
        }
        return legs.last?.last
    }

    static func point(atOffsetMeters offset: Double, along polyline: [GeoPoint]) -> GeoPoint? {
        let clean = sanitize(polyline)
        guard let first = clean.first else { return nil }
        guard clean.count >= 2 else { return first }
        let clamped = max(0, offset)
        var cursor = 0.0
        for index in 1..<clean.count {
            let start = clean[index - 1]
            let end = clean[index]
            let length = start.distance(to: end)
            if length <= 0 { continue }
            if clamped <= cursor + length {
                let fraction = (clamped - cursor) / length
                return interpolate(start, end, fraction: fraction)
            }
            cursor += length
        }
        return clean.last
    }

    /// Slices route-matched congestion segments ahead of `traveledMeters` into contiguous, overlap-free polylines.
    /// Overlapping segments resolve deterministically by higher `TrafficSeverity.rank`.
    static func slice(
        polyline: [GeoPoint],
        segments: [TrafficSegment],
        traveledMeters: Double = 0,
        routeStartOffset: Double = 0
    ) -> [SlicedSegment] {
        let clean = sanitize(polyline)
        guard clean.count >= 2, !segments.isEmpty else { return [] }

        var cumulative: [Double] = [0]
        cumulative.reserveCapacity(clean.count)
        for index in 1..<clean.count {
            let step = clean[index - 1].distance(to: clean[index])
            cumulative.append(cumulative[index - 1] + step)
        }
        let totalLength = cumulative.last ?? 0
        guard totalLength > 1 else { return [] }

        let floorOffset = max(0, min(totalLength, traveledMeters))

        struct ClampedInterval {
            let start: Double
            let end: Double
            let severity: TrafficSeverity
        }

        let validIntervals: [ClampedInterval] = segments.compactMap { segment in
            guard segment.isMeasured, segment.severity.isCongested,
                  segment.source == .structuredFeed || segment.source == .debugSimulation,
                  segment.startOffsetMeters.isFinite, segment.endOffsetMeters.isFinite else { return nil }
            let start = max(floorOffset, min(totalLength, segment.startOffsetMeters - routeStartOffset))
            let end = max(floorOffset, min(totalLength, segment.endOffsetMeters - routeStartOffset))
            guard end - start >= 1.0 else { return nil }
            return ClampedInterval(start: start, end: end, severity: segment.severity)
        }
        guard !validIntervals.isEmpty else { return [] }

        // Partition by unique boundary breakpoints so overlapping segments resolve cleanly by max severity rank.
        var boundaries: [Double] = []
        boundaries.reserveCapacity(validIntervals.count * 2)
        for interval in validIntervals {
            boundaries.append(interval.start)
            boundaries.append(interval.end)
        }
        boundaries.sort()

        var uniqueBounds: [Double] = []
        for value in boundaries {
            if let last = uniqueBounds.last, abs(last - value) < 0.25 { continue }
            uniqueBounds.append(value)
        }

        var merged: [ClampedInterval] = []
        for index in 0..<(max(0, uniqueBounds.count - 1)) {
            let start = uniqueBounds[index]
            let end = uniqueBounds[index + 1]
            guard end - start >= 0.5 else { continue }
            let mid = (start + end) * 0.5
            let winner = validIntervals
                .filter { $0.start <= mid && mid <= $0.end }
                .max { $0.severity.rank < $1.severity.rank }
            guard let winner else { continue }
            if let last = merged.last, last.severity == winner.severity, abs(last.end - start) < 0.5 {
                merged[merged.count - 1] = ClampedInterval(start: last.start, end: end, severity: last.severity)
            } else {
                merged.append(ClampedInterval(start: start, end: end, severity: winner.severity))
            }
        }

        return merged.compactMap { interval in
            let points = extractSubPolyline(clean, cumulative: cumulative, from: interval.start, to: interval.end)
            guard points.count >= 2 else { return nil }
            return SlicedSegment(id: deterministicID(interval.start, interval.end, interval.severity),
                                 severity: interval.severity,
                                 points: points)
        }
    }

    static func prefix(of polyline: [GeoPoint], through distance: Double) -> [GeoPoint] {
        guard distance > 0 else { return [] }
        let clean = sanitize(polyline)
        var cumulative: [Double] = [0]
        for (start, end) in zip(clean, clean.dropFirst()) {
            cumulative.append(cumulative[cumulative.count - 1] + start.distance(to: end))
        }
        return extractSubPolyline(clean, cumulative: cumulative, from: 0, to: distance)
    }

    private static func extractSubPolyline(
        _ points: [GeoPoint],
        cumulative: [Double],
        from startOffset: Double,
        to endOffset: Double
    ) -> [GeoPoint] {
        guard points.count >= 2 else { return [] }
        var result: [GeoPoint] = []
        for index in 1..<points.count {
            let segStart = cumulative[index - 1]
            let segEnd = cumulative[index]
            let segLen = segEnd - segStart
            guard segLen > 0, segEnd > startOffset, segStart < endOffset else { continue }

            let localStart = max(startOffset, segStart)
            let localEnd = min(endOffset, segEnd)
            let t0 = (localStart - segStart) / segLen
            let t1 = (localEnd - segStart) / segLen
            let p0 = interpolateMapEdge(points[index - 1], points[index], fraction: t0)
            let p1 = interpolateMapEdge(points[index - 1], points[index], fraction: t1)

            if let last = result.last {
                if last.distance(to: p0) >= 0.2 { result.append(p0) }
            } else {
                result.append(p0)
            }
            if let last = result.last, last.distance(to: p1) >= 0.2 {
                result.append(p1)
            }
        }
        return result
    }

    private static func sanitize(_ points: [GeoPoint]) -> [GeoPoint] {
        var result: [GeoPoint] = []
        result.reserveCapacity(points.count)
        for point in points {
            guard point.latitude.isFinite, point.longitude.isFinite,
                  abs(point.latitude) <= 90, abs(point.longitude) <= 180 else { continue }
            if let last = result.last, last.distance(to: point) < 0.1 { continue }
            result.append(point)
        }
        return result
    }

    private static func interpolateMapEdge(_ a: GeoPoint, _ b: GeoPoint, fraction: Double) -> GeoPoint {
        if fraction <= 0 { return a }
        if fraction >= 1 { return b }
        // Cut the rendered edge in the same projection as MKPolyline.
        guard abs(a.longitude - b.longitude) <= 180 else { return interpolate(a, b, fraction: fraction) }
        let start = MKMapPoint(a.coordinate)
        let end = MKMapPoint(b.coordinate)
        let point = MKMapPoint(x: start.x + (end.x - start.x) * fraction,
                               y: start.y + (end.y - start.y) * fraction).coordinate
        return GeoPoint(latitude: point.latitude, longitude: point.longitude) ?? a
    }

    private static func interpolate(_ a: GeoPoint, _ b: GeoPoint, fraction: Double) -> GeoPoint {
        let clamped = max(0, min(1, fraction))
        let lat = a.latitude + (b.latitude - a.latitude) * clamped
        var dLon = b.longitude - a.longitude
        if dLon > 180 { dLon -= 360 }
        if dLon < -180 { dLon += 360 }
        var lon = a.longitude + dLon * clamped
        if lon > 180 { lon -= 360 }
        if lon < -180 { lon += 360 }
        return GeoPoint(latitude: lat, longitude: lon) ?? a
    }

    private static func deterministicID(_ start: Double, _ end: Double, _ severity: TrafficSeverity) -> UUID {
        let s = UInt64(max(0, start.rounded()))
        let e = UInt64(max(0, end.rounded()))
        let r = UInt8(severity.rank)
        let bytes: uuid_t = (
            0x7A, r,
            UInt8((s >> 24) & 0xFF), UInt8((s >> 16) & 0xFF), UInt8((s >> 8) & 0xFF), UInt8(s & 0xFF),
            0x40, UInt8((e >> 24) & 0xFF),
            0x80, UInt8((e >> 16) & 0xFF), UInt8((e >> 8) & 0xFF), UInt8(e & 0xFF),
            0x4E, 0x56, 0x54, 0x52
        )
        return UUID(uuid: bytes)
    }
}
