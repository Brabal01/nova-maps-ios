import Foundation
import Observation

@MainActor @Observable
final class NavigationEventLog {
    struct Entry: Encodable, Equatable {
        let timestamp: TimeInterval
        let state: String
        let provider: String?
        let routeID: String?
        let step: Int?
        let leg: Int?
        let segment: Int?
        let offsetMeters: Int?
        let maneuver: String?
        let maneuverDistanceMeters: Int?
        let maneuverChangeReason: String?
        let source: String?
        let confidence: String?
        let matchConfidence: Double?
        let distanceFromRouteMeters: Int?
        let offRouteState: String?
        let gps: String?
        let event: String?
        var gpsAccuracyMeters: Int? = nil
        var gpsFixAgeSeconds: Int? = nil
        var headingDeltaDegrees: Int? = nil
        var routeMatchState: String? = nil
        var rerouteReason: String? = nil
        var rerouteSuppressedReason: String? = nil
        var matchingStrategy: String? = nil

        nonisolated static func == (lhs: Entry, rhs: Entry) -> Bool {
            lhs.state == rhs.state &&
                lhs.provider == rhs.provider &&
                lhs.routeID == rhs.routeID &&
                lhs.step == rhs.step &&
                lhs.leg == rhs.leg &&
                lhs.maneuver == rhs.maneuver &&
                lhs.source == rhs.source &&
                lhs.confidence == rhs.confidence &&
                lhs.offRouteState == rhs.offRouteState &&
                lhs.gps == rhs.gps &&
                lhs.event == rhs.event
        }
    }

    struct RoundaboutObservation: Equatable, Encodable {
        let exit: Int?
        let source: RoundaboutConfidence
        let routingSource: RouteManeuver.Source
    }

    struct TrafficObservation: Equatable, Encodable {
        let provider: String
        let availability: RouteTrafficSnapshot.Availability
        let coverage: Double?
        let received: Int
        let matched: Int
        let observedAt: Date?
        let reason: RouteTrafficSnapshot.Unavailability?
        let showsAppleFallback: Bool

        init(snapshot: RouteTrafficSnapshot, showsAppleFallback: Bool) {
            provider = snapshot.providerID
            availability = snapshot.availability()
            coverage = snapshot.coverageFraction
            received = snapshot.receivedObservations
            matched = snapshot.segments.count
            observedAt = snapshot.observedAt
            reason = snapshot.unavailability
            self.showsAppleFallback = showsAppleFallback
        }
    }

    private(set) var lastRoundabout: RoundaboutObservation?
    private(set) var lastTraffic: TrafficObservation?

    func recordTraffic(_ snapshot: RouteTrafficSnapshot?, showsAppleFallback: Bool) {
        guard let snapshot else { return }
        let observation = TrafficObservation(snapshot: snapshot, showsAppleFallback: showsAppleFallback)
        if lastTraffic != observation { lastTraffic = observation }
    }

    var enabled = false {
        didSet { if !enabled { entries.removeAll() } }
    }
    var showLiveOverlay = false
    private(set) var entries: [Entry] = []
    private(set) var renderDiagnostics = RouteRenderDiagnostics()

    func recordRenderDiagnostics(_ snapshot: RouteRenderDiagnostics) {
        if renderDiagnostics != snapshot {
            renderDiagnostics = snapshot
        }
    }

    func note(state: NavigationState, progress: NavigationProgress?, accuracy: Double? = nil,
              fixAgeSeconds: Double? = nil, headingDeltaDegrees: Double? = nil,
              event: String? = nil, provider: RoutingProviderKind? = nil, routeID: UUID? = nil) {
        let maneuver = progress?.current
        if let maneuver, let roundabout = maneuver.roundabout {
            let observation = RoundaboutObservation(exit: roundabout.exitNumber, source: roundabout.confidence,
                                                    routingSource: maneuver.step.source)
            if lastRoundabout != observation { lastRoundabout = observation }
        }
        guard enabled else { return }
        let gps = accuracy.map { value in
            guard value.isFinite, value >= 0 else { return "unavailable" }
            return value <= 10 ? "high" : value <= 25 ? "moderate" : "low"
        }
        let distFromRoute = progress.flatMap { $0.distanceFromRoute.isFinite ? Int($0.distanceFromRoute.rounded()) : nil }
        let entry = Entry(
            timestamp: Date().timeIntervalSince1970.rounded(),
            state: state.rawValue,
            provider: provider?.rawValue,
            routeID: routeID.map { String($0.uuidString.prefix(8)) },
            step: maneuver?.stepIndex,
            leg: progress?.legIndex,
            segment: progress?.currentSegment,
            offsetMeters: progress.flatMap { $0.offset.isFinite ? Int($0.offset.rounded()) : nil },
            maneuver: maneuver?.kind.rawValue,
            maneuverDistanceMeters: progress?.maneuverDistance.flatMap { $0.isFinite ? Int($0.rounded()) : nil },
            maneuverChangeReason: progress?.maneuverChangeReason,
            source: maneuver?.step.source.rawValue,
            confidence: maneuver?.confidence.rawValue,
            matchConfidence: progress.map { ($0.matchConfidence * 100).rounded() / 100 },
            distanceFromRouteMeters: distFromRoute,
            offRouteState: progress?.offRouteState.rawValue,
            gps: gps,
            event: event,
            gpsAccuracyMeters: accuracy.flatMap { $0.isFinite && $0 >= 0 ? Int($0.rounded()) : nil },
            gpsFixAgeSeconds: fixAgeSeconds.flatMap { $0.isFinite && $0 >= 0 ? Int($0.rounded()) : nil },
            headingDeltaDegrees: headingDeltaDegrees.flatMap { $0.isFinite ? Int($0.rounded()) : nil },
            routeMatchState: progress?.routeMatchState.rawValue,
            rerouteReason: progress?.rerouteReason,
            rerouteSuppressedReason: progress?.rerouteSuppressedReason,
            matchingStrategy: progress?.matchingStrategy
        )
        guard entry != entries.last else { return }
        entries.append(entry)
        if entries.count > 300 { entries.removeFirst(entries.count - 300) }
    }

    func clear() { entries.removeAll() }

    func export(roadObjects: NavigationRoadIntelligence.ObjectDiagnostics? = nil) throws -> Data {
        struct Report: Encodable {
            let version: String
            let build: String
            let anonymized: Bool
            let routeRendering: RouteRenderDiagnostics
            let roadObjects: NavigationRoadIntelligence.ObjectDiagnostics?
            let roundabout: RoundaboutObservation?
            let traffic: TrafficObservation?
            let events: [Entry]
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Report(version: version, build: build, anonymized: true,
                                         routeRendering: renderDiagnostics, roadObjects: roadObjects,
                                         roundabout: lastRoundabout, traffic: lastTraffic, events: entries))
    }
}
