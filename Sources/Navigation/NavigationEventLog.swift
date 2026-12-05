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
        var topologyAvailable: Bool? = nil
        var topologyAgeSeconds: Int? = nil
        var candidateExitCount: Int? = nil
        var reason: String? = nil

        init(roundabout: RoundaboutDetails, routingSource: RouteManeuver.Source) {
            exit = roundabout.exitNumber
            source = roundabout.confidence
            self.routingSource = routingSource
            topologyAvailable = roundabout.topologyAvailable
            topologyAgeSeconds = roundabout.topologyAgeSeconds
            candidateExitCount = roundabout.candidateExitCount
            reason = roundabout.unresolvedReason
        }
    }

    struct RoundaboutSummary: Equatable, Encodable {
        var detected = 0
        var verified = 0
        var providerOrdinal = 0
        var textOrdinal = 0
        var topologyOrdinal = 0
        var unresolved = 0
        var lastReason = "none"

        mutating func record(_ observation: RoundaboutObservation) {
            detected += 1
            if observation.exit != nil {
                verified += 1
                switch observation.source {
                case .providerStructured: providerOrdinal += 1
                case .textOnly, .textAndGeometry: textOrdinal += 1
                case .topologyVerified: topologyOrdinal += 1
                }
            } else {
                unresolved += 1
            }
            lastReason = observation.reason ?? (observation.exit == nil ? "unresolved" : "verified")
        }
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

    struct RerouteSummary: Equatable, Encodable {
        var attempts = 0
        var successes = 0
        var failures = 0
        var cancellations = 0
        var staleResponses = 0
        var lastLatencySeconds: Double? = nil
        var averageLatencySeconds: Double? = nil
        var lastReason = "none"
        var lastOutcome = "none"
    }

    struct RuntimeStateTransition: Equatable, Encodable, Sendable {
        let timestamp: TimeInterval
        let screen: String
        let subsystem: String
        let event: String
    }

    struct RuntimeHealthSnapshot: Equatable, Encodable, Sendable {
        var version: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        var build: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        var commitSHA: String = Bundle.main.object(forInfoDictionaryKey: "NovaCommitSHA") as? String ?? "unavailable"
        var currentScreen: String = "browse"
        var activeSubsystem: String = "explorer"
        var mapAnnotationCount: Int = 0
        var searchCacheEntries: Int = 0
        var foregroundTransitions: Int = 0
        var backgroundTransitions: Int = 0
        var memoryPressureEvents: Int = 0
        var recoveryWrites: Int = 0
        var recoveryWriteFailures: Int = 0
        var locationFixesAccepted: Int = 0
        var locationFixesRejected: Int = 0
        var audioInterruptions: Int = 0
        var audioRouteChanges: Int = 0
        var thermalState: String = "nominal"
        var lowPowerMode: Bool = false
        var resourcePolicy: String = "Balanced"
        var backgroundServiceRequested: Bool = false
        var liveActivities: String = "deferred"
        var lastErrorCode: String? = nil
        var cameraAuthority: String = "browse"
        var cameraReason: String = "browse"
        var cameraRequestedSpanMeters: Double? = nil
        var cameraRenderedSpanMeters: Double? = nil
        var recentTransitions: [RuntimeStateTransition] = []
    }

    private(set) var lastRoundabout: RoundaboutObservation?
    private(set) var roundaboutSummary = RoundaboutSummary()
    private(set) var lastTraffic: TrafficObservation?
    private(set) var rerouteSummary = RerouteSummary()
    private(set) var runtimeHealth = RuntimeHealthSnapshot()
    private var rerouteLatencies: [TimeInterval] = []

    func recordScreenTransition(screen: String, subsystem: String, event: String) {
        runtimeHealth.currentScreen = screen
        runtimeHealth.activeSubsystem = subsystem
        let transition = RuntimeStateTransition(
            timestamp: Date().timeIntervalSince1970.rounded(),
            screen: screen,
            subsystem: subsystem,
            event: event
        )
        if runtimeHealth.recentTransitions.last?.screen != screen ||
            runtimeHealth.recentTransitions.last?.event != event {
            runtimeHealth.recentTransitions.append(transition)
            if runtimeHealth.recentTransitions.count > 80 {
                runtimeHealth.recentTransitions.removeFirst(runtimeHealth.recentTransitions.count - 80)
            }
        }
    }

    func recordRuntimeMetrics(annotationCount: Int? = nil, searchCacheEntries: Int? = nil, lastErrorCode: String? = nil) {
        if let annotationCount { runtimeHealth.mapAnnotationCount = max(0, annotationCount) }
        if let searchCacheEntries { runtimeHealth.searchCacheEntries = max(0, searchCacheEntries) }
        if let lastErrorCode { runtimeHealth.lastErrorCode = lastErrorCode }
    }

    func recordForegroundTransition(_ active: Bool) {
        if active { runtimeHealth.foregroundTransitions += 1 } else { runtimeHealth.backgroundTransitions += 1 }
    }

    func recordMemoryPressure() {
        runtimeHealth.memoryPressureEvents += 1
    }

    func recordRecoveryWrite(_ result: NavigationRecoveryWriteResult) {
        switch result {
        case .saved:
            runtimeHealth.recoveryWrites += 1
        case .preservedPrevious, .futureSchemaProtected, .invalid:
            runtimeHealth.recoveryWriteFailures += 1
        case .unsupportedMode:
            break
        }
    }

    func recordLocationFix(accepted: Bool) {
        if accepted { runtimeHealth.locationFixesAccepted += 1 } else { runtimeHealth.locationFixesRejected += 1 }
    }

    func recordAudioInterruption() {
        runtimeHealth.audioInterruptions += 1
    }

    func recordAudioRouteChange() {
        runtimeHealth.audioRouteChanges += 1
    }

    func recordResourceState(thermal: String, lowPower: Bool, policy: String,
                             backgroundServiceRequested: Bool) {
        if runtimeHealth.thermalState != thermal { runtimeHealth.thermalState = thermal }
        if runtimeHealth.lowPowerMode != lowPower { runtimeHealth.lowPowerMode = lowPower }
        if runtimeHealth.resourcePolicy != policy { runtimeHealth.resourcePolicy = policy }
        if runtimeHealth.backgroundServiceRequested != backgroundServiceRequested {
            runtimeHealth.backgroundServiceRequested = backgroundServiceRequested
        }
    }

    /// Records which context currently owns the camera and what span the last search write produced.
    /// Only names and metre values are stored — never coordinates or queries.
    func recordCamera(authority: String, reason: String, requestedSpanMeters: Double?, renderedSpanMeters: Double?) {
        runtimeHealth.cameraAuthority = authority
        runtimeHealth.cameraReason = reason
        runtimeHealth.cameraRequestedSpanMeters = requestedSpanMeters.flatMap { $0.isFinite ? $0 : nil }
        runtimeHealth.cameraRenderedSpanMeters = renderedSpanMeters.flatMap { $0.isFinite ? $0 : nil }
    }

    func recordTraffic(_ snapshot: RouteTrafficSnapshot?, showsAppleFallback: Bool) {
        guard let snapshot else { return }
        let observation = TrafficObservation(snapshot: snapshot, showsAppleFallback: showsAppleFallback)
        if lastTraffic != observation { lastTraffic = observation }
    }

    func recordRerouteAttempt(reason: String) {
        rerouteSummary.attempts += 1
        rerouteSummary.lastReason = reason
        rerouteSummary.lastOutcome = "pending"
    }

    func recordRerouteSuccess(latency: TimeInterval?) {
        rerouteSummary.successes += 1
        rerouteSummary.lastOutcome = "installed"
        recordRerouteLatency(latency)
    }

    func recordRerouteFailure(outcome: String, latency: TimeInterval?) {
        rerouteSummary.failures += 1
        rerouteSummary.lastOutcome = outcome
        recordRerouteLatency(latency)
    }

    private func recordRerouteLatency(_ value: TimeInterval?) {
        guard let value, value.isFinite, value >= 0 else { return }
        rerouteSummary.lastLatencySeconds = value
        rerouteLatencies.append(value)
        if rerouteLatencies.count > 20 { rerouteLatencies.removeFirst(rerouteLatencies.count - 20) }
        rerouteSummary.averageLatencySeconds = rerouteLatencies.reduce(0, +) / Double(rerouteLatencies.count)
    }

    func recordRerouteCancellation() {
        rerouteSummary.cancellations += 1
        rerouteSummary.lastOutcome = "cancelled"
    }

    func recordStaleRouteResponse() {
        rerouteSummary.staleResponses += 1
        rerouteSummary.lastOutcome = "staleResponse"
    }

    var enabled = false {
        didSet { if !enabled { entries.removeAll() } }
    }
    var showLiveOverlay = false
    static let maximumEntriesForTesting = 300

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
            let observation = RoundaboutObservation(roundabout: roundabout, routingSource: maneuver.step.source)
            if lastRoundabout != observation {
                lastRoundabout = observation
                roundaboutSummary.record(observation)
            }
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
        if entries.count > Self.maximumEntriesForTesting {
            entries.removeFirst(entries.count - Self.maximumEntriesForTesting)
        }
    }

    func clear() {
        entries.removeAll()
        lastRoundabout = nil
        roundaboutSummary = RoundaboutSummary()
        rerouteSummary = RerouteSummary()
        rerouteLatencies.removeAll()
    }

    func export(
        roadObjects: NavigationRoadIntelligence.ObjectDiagnostics? = nil,
        searchDiagnostics: SearchDiagnosticsSnapshot? = nil
    ) throws -> Data {
        struct Report: Encodable {
            let version: String
            let build: String
            let anonymized: Bool
            let runtimeHealth: RuntimeHealthSnapshot
            let routeRendering: RouteRenderDiagnostics
            let roadObjects: NavigationRoadIntelligence.ObjectDiagnostics?
            let roundabout: RoundaboutObservation?
            let roundaboutSummary: RoundaboutSummary
            let reroute: RerouteSummary
            let traffic: TrafficObservation?
            let search: SearchDiagnosticsSnapshot?
            let events: [Entry]
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Report(version: version, build: build, anonymized: true,
                                         runtimeHealth: runtimeHealth,
                                         routeRendering: renderDiagnostics, roadObjects: roadObjects,
                                         roundabout: lastRoundabout, roundaboutSummary: roundaboutSummary,
                                         reroute: rerouteSummary,
                                         traffic: lastTraffic, search: searchDiagnostics, events: entries))
    }
}
