import Foundation
import Observation

enum NavigationState: String, Equatable {
    case idle, preparing, startMismatch, navigating, recalculating, gpsUnavailable
    case paused, stoppedAtWaypoint, arrived, ended, freeDrive, simulation
}

enum NavigationMessage: Equatable {
    case permission, approximate, stale, offline, rerouteFailed, throttled, limits, editFailed, expiredOffer, deviation, unresolvedStop, constraintConflict
}

struct NavigationRoute {
    let alternative: RouteAlternative
    let waypoints: [RouteWaypoint]
    let mode: RouteMode
    let preferences: RoutePreferences
    let calculatedAt: Date
    let schedule: RouteSchedule
}

struct NavigationOffer {
    let route: RouteAlternative
    let targets: [RouteWaypoint]
    let origin: GeoPoint
    let secondsSaved: TimeInterval
    let distanceChange: Double
    let madeAt: Date

    func isFresh(at time: Date, current: GeoPoint?) -> Bool {
        guard let current else { return false }
        return time.timeIntervalSince(madeAt) <= 45 && origin.distance(to: current) <= 150
    }
}

/// One validated insertion position. The alternative is kept so a confirmed action can install the
/// already validated route instead of repeating an identical calculation.
struct NavigationInsertionValidation: Equatable, Sendable {
    let index: Int
    let identityAfterInsert: [UUID]
    let alternative: RouteAlternative
    let origin: GeoPoint
    let additionalTime: TimeInterval
    let finalArrival: Date?
    let waiting: TimeInterval
    let hardConflicts: [ItineraryConflict]
    let createdAt: Date

    func isFresh(at now: Date, current: GeoPoint?) -> Bool {
        guard let current, now.timeIntervalSince(createdAt) <= 45 else { return false }
        return origin.distance(to: current) <= 120
    }
}

/// A user-facing insertion assessment bound to one route identity and itinerary generation. The
/// token makes a visible recommendation unusable once the route, targets or generation changed while
/// the action sheet stayed open.
struct NavigationInsertionOffer: Equatable, Sendable {
    let token: UUID
    let routeID: UUID
    let generation: UUID
    let identity: [UUID]
    let assessment: NavigationInsertionAssessment
    let validations: [Int: NavigationInsertionValidation]

    func isValidated(_ index: Int) -> Bool { validations[index] != nil }
}

enum NavigationSearchScope: String, CaseIterable, Identifiable, Sendable {
    case nearby, ahead, nextStop, destination

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nearby: String(localized: "Nearby")
        case .ahead: String(localized: "Ahead along route")
        case .nextStop: String(localized: "Near next stop")
        case .destination: String(localized: "Near destination")
        }
    }
}

struct RemainingOptimizationPreview: Equatable, Sendable {
    let order: [UUID]
    let titles: [String]
    let method: OptimizationMethod
    let originalDuration: TimeInterval
    let optimizedDuration: TimeInterval
    let estimatedSavings: TimeInterval
    let matrixProvider: RoutingProviderKind
    let finalArrival: Date?
    let distanceChange: Double?
}

enum RemainingOptimizationState: Equatable {
    case idle
    case consentRequired
    case loading
    case preview(RemainingOptimizationPreview)
    case noImprovement
    case failed(ItineraryOptimizationError)
}

struct RadarAlertDeliveryInfo: Equatable, Sendable {
    var phase = "idle"
    var lastEvent = "none"
    var lastOutcome = "none"
    var lastSuppression: String?
    var attempts = 0
    var delivered = 0
    var expired = 0
}

@MainActor @Observable
final class NavigationSession {
    let settings: NavigationSettings
    let along = AlongRouteSearchEngine(provider: ApplePlaceSearchProvider())
    let search = SearchEngine(provider: ApplePlaceSearchProvider())
    let store: NavigationSessionStore
    let road: NavigationRoadIntelligence
    let log = NavigationEventLog()
    @ObservationIgnored var distanceUnits: DistanceUnits = .system

    private(set) var state: NavigationState = .idle {
        didSet { if oldValue != state { log.note(state: state, progress: progress, provider: activeProvider, routeID: routeID) } }
    }
    private(set) var message: NavigationMessage?
    private(set) var mode: RouteMode = .driving
    private(set) var activeProvider: RoutingProviderKind = .apple
    private(set) var progress: NavigationProgress?
    private(set) var transitProgress: TransitProgressSnapshot?
    private(set) var activeRoute: RouteAlternative?
    private(set) var activityState: NavigationActivityState?
    private(set) var frame: NavigationUpdate?
    private(set) var geometry: RouteGeometryIndex?
    private(set) var routeID = UUID()
    private(set) var simulated = false
    private(set) var guided = false
    private(set) var offer: NavigationOffer?
    private(set) var parkingResults: [ParkingSuggestion] = []
    private(set) var originalDestination: RouteWaypoint?
    private(set) var recovery: NavigationRecovery?
    /// A persisted note explains an expired/unsupported record or a newer revision that could not be
    /// fully saved. It is never used to install a route.
    private(set) var recoveryNote: NavigationRecoveryNote?
    /// Live, non-persisted explanation of the last transactional write result.
    private(set) var recoveryWarning: String?
    /// An arrived stop that is already outside the remaining route after recovery or an edit.
    private(set) var recoveredStop: RouteWaypoint?
    private(set) var waypointReached: String?
    private(set) var stayedAtWaypoint = false
    /// Completed stops are historical. A route replacement must never erase them.
    private(set) var completedTargets: [RouteWaypoint] = []
    private(set) var skippedTargets: [RouteWaypoint] = []
    private(set) var routeEditPending = false
    private(set) var remainingOptimization: RemainingOptimizationState = .idle
    private(set) var currentTripSummary: TripSummary?
    private(set) var tripStartedAt: Date?
    private(set) var lastFixTime: Date?
    private(set) var etaSourceTime: Date?
    private(set) var needsRefresh = false
    private(set) var voicePaused = false
    private(set) var gpsQuality: NavigationGPSQuality = .unavailable
    private(set) var rerouteAttempts = 0
    private(set) var rerouteSuccesses = 0
    private(set) var rerouteFailures = 0
    private(set) var staleRouteResponses = 0
    private(set) var lastRerouteLatency: TimeInterval?
    private(set) var averageRerouteLatency: TimeInterval?
    private(set) var lastRerouteReason = "none"
    private(set) var lastRerouteOutcome = "none"
    private(set) var resourceProfile: NavigationResourceProfile = .balanced
    private(set) var memoryPressureActive = false
    private(set) var radarDeliveryInfo = RadarAlertDeliveryInfo()

    @ObservationIgnored var offline: () -> Bool = { false }
    @ObservationIgnored private let location: any NavigationLocationSource
    @ObservationIgnored private let voice = NavigationVoice()
    @ObservationIgnored private let router: RoutePlanningEngine
    @ObservationIgnored private let parkingProvider = ApplePlaceSearchProvider()
    @ObservationIgnored private let osmParkingProvider = PhotonPlaceSearchProvider()
    @ObservationIgnored private var optimizationTask: Task<Void, Never>?
    @ObservationIgnored private var pendingOptimizationRoute: RouteAlternative?
    @ObservationIgnored private var pendingOptimizationTargets: [RouteWaypoint] = []
    @ObservationIgnored private var pendingOptimizationOrigin: GeoPoint?
    @ObservationIgnored private var optimizationBase: [RouteWaypoint] = []
    @ObservationIgnored private var insertionGeneration = UUID()
    @ObservationIgnored private var tracker = NavigationTracker(mode: .driving)
    @ObservationIgnored private var transitTracker: TransitNavigationTracker?
    @ObservationIgnored private var transitRefreshTask: Task<Void, Never>?
    @ObservationIgnored private let transitLiveService = TransitousService()
    @ObservationIgnored private var startupFilter = NavigationLocationFilter()
    @ObservationIgnored private var cues = NavigationCuePolicy()
    @ObservationIgnored private var gate = NavigationRequestGate()
    @ObservationIgnored private var editGate = NavigationRequestGate()
    @ObservationIgnored private var routeTask: Task<Void, Never>?
    @ObservationIgnored private var activeRequestPurpose: Purpose?
    @ObservationIgnored private var rerouteStartedAt: Date?
    @ObservationIgnored private var rerouteLatencies: [TimeInterval] = []
    @ObservationIgnored private var clockTask: Task<Void, Never>?
    @ObservationIgnored private var parkingTask: Task<Void, Never>?
    @ObservationIgnored private var recoveryTask: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var preferences = RoutePreferences()
    @ObservationIgnored private var targets: [RouteWaypoint] = []
    @ObservationIgnored private var pendingRoute: NavigationRoute?
    @ObservationIgnored private var parkingRequested = false
    @ObservationIgnored private var nextAlternative = Date.distantFuture
    @ObservationIgnored private var lastPersist = Date.distantPast
    @ObservationIgnored private var active = true
    @ObservationIgnored private var startedAt = Date()
    @ObservationIgnored private var holdsForWaypoint = false
    @ObservationIgnored private var observedTripDistance: Double = 0
    @ObservationIgnored private var lastTripOffset: Double?
    @ObservationIgnored private var deviationActive = false
    @ObservationIgnored private var automaticBlocked = false
    @ObservationIgnored private var blockOrigin: GeoPoint?
    @ObservationIgnored private var consecutiveReroutes = 0
    @ObservationIgnored private var recentAutomatic = [Date]()
    @ObservationIgnored private var lastGuidancePrefetchOffset = -Double.greatestFiniteMagnitude
    @ObservationIgnored private var lastGuidancePrefetchRouteID: UUID?
    private enum PendingRadarCategory {
        case camera, average, overspeed
    }
    private struct PendingRadarAlert {
        let id: String
        let message: String
        let detectedAt: Date
        var expiresAt: Date
        let priority: Int
        let tone: Bool
        let spoken: Bool
        let category: PendingRadarCategory
        var attempts = 0
    }
    @ObservationIgnored private var pendingRadarAlert: PendingRadarAlert?
    @ObservationIgnored private var deliveredRadarAlerts: [String: Date] = [:]
    /// Explicit Stay overrides `continueAtStops` for the current visit.
    @ObservationIgnored private var staysOverrideAuto = false
    @ObservationIgnored private var departureStopPoint: GeoPoint?
    @ObservationIgnored private var departureFixCount = 0
    @ObservationIgnored private var departureFirstFix: Date?
    @ObservationIgnored private var departureLastFix: Date?
    @ObservationIgnored private var departureLastPoint: GeoPoint?
    @ObservationIgnored private var currentInsertionOffer: NavigationInsertionOffer?
    @ObservationIgnored private var resourcePolicy = NavigationResourcePolicy()
    @ObservationIgnored private var resourceDecision: NavigationResourceDecision?
    @ObservationIgnored private var powerObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var memoryPressureUntil: Date?
    /// Last maneuver-associated cue, kept for the strict interruption replay validation.
    @ObservationIgnored private var lastManeuverCue: (text: String, routeID: UUID, maneuverID: UUID,
                                                     distance: Double, at: Date)?
    @ObservationIgnored private var outageStartedAt: Date?
    @ObservationIgnored private var outageNoticeSpoken = false
    @ObservationIgnored private var gpsRecoveredAt: Date?

    init(provider: (any RoutingProvider)? = nil, location: (any NavigationLocationSource)? = nil,
         defaults: UserDefaults = .standard, roadProvider: (any RoadIntelligenceProvider)? = nil) {
        self.settings = NavigationSettings(defaults: defaults)
        self.road = NavigationRoadIntelligence(provider: roadProvider)
        self.store = NavigationSessionStore(defaults: defaults)
        self.location = location ?? NavigationLocationProvider()
        self.router = RoutePlanningEngine(provider: provider ?? CompositeRoutingProvider())
        recovery = store.read()
        recoveryNote = store.note()
        self.location.onFix = { [weak self] in self?.receive($0) }
        self.location.onAccessChanged = { [weak self] in self?.accessChanged() }
        let center = NotificationCenter.default
        powerObservers.append(center.addObserver(
            forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshResourcePolicy() }
        })
        powerObservers.append(center.addObserver(
            forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshResourcePolicy() }
        })
        voice.onInterruptionReplay = { [weak self] text, priority in
            self?.replayInterruptedCue(text, priority: priority)
        }
        voice.onAudioInterruption = { [weak self] in self?.log.recordAudioInterruption() }
        voice.onAudioRouteChange = { [weak self] in self?.log.recordAudioRouteChange() }
    }

    deinit {
        for observer in powerObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    var roadOptions: NavigationSettings.RoadValues {
        var options = settings.road
        #if DEBUG
        if simulated && DebugRoadFixture.freeDrive {
            options.enabled = true
            options.fixedCameras = true
            options.averageSpeedZones = true
            options.cameraVisual = true
        }
        #endif
        return options
    }

    var visible: Bool { state != .idle && state != .ended }
    var departure: GeoPoint? { pendingRoute?.waypoints.first?.point }
    var destination: RouteWaypoint? { targets.last }
    var canModify: Bool {
        if simulated { return false }
        if state == .paused || state == .stoppedAtWaypoint { return true }
        return mode == .walking || (frame?.speed.map { $0 <= 1.2 } ?? false)
    }
    var validInstructions: Bool {
        !needsRefresh && progress?.reliable == true &&
            [.navigating, .simulation].contains(state)
    }
    var hasLastPrompt: Bool { repeatableInstruction != nil }

    private var repeatableInstruction: String? {
        guard validInstructions, let progress, let cue = progress.current, cue.routeID == routeID,
              progress.offset <= cue.offset + 2 else { return nil }
        return cue.voiceInstruction
    }
    var remainingTargets: [RouteWaypoint] {
        Array(targets.dropFirst(tracker.activeLeg + (holdsForWaypoint ? 1 : 0)))
    }
    var nextCheck: Date { gate.earliest }
    var geometryOffset: Double { progress?.offset ?? 0 }

    /// Projected schedule for the remaining accepted itinerary. This is an estimate from accepted
    /// leg durations, planned visits, waiting and verified constraints; it is not a traffic promise.
    var remainingSchedule: ActiveItinerarySchedule? {
        guard guided, let progress, let geometry, !remainingTargets.isEmpty else { return nil }
        let remaining = remainingTargets
        var durations: [TimeInterval] = []
        if !holdsForWaypoint { durations.append(max(0, progress.waypointTime)) }
        let laterStart = progress.legIndex + 1
        if laterStart < geometry.legs.count {
            for index in laterStart..<geometry.legs.count {
                durations.append(geometry.legs[index].totalTime)
            }
        }
        guard durations.count == remaining.count else { return nil }
        return ActiveItineraryScheduleProjector.project(
            remaining: remaining, legDurations: durations, departure: Date()
        )
    }

    var canOptimizeRemaining: Bool {
        canModify && guided && !simulated && mode != .transit &&
            remainingTargets.count >= 3 && state != .arrived
    }

    /// Apple routes keep the documented boundary: no sampled Apple geometry is sent to an external
    /// provider for an along-route search.
    var supportsAheadSearch: Bool {
        guided && (activeProvider == .valhalla || activeProvider == .osrm)
    }

    var canSearchNearby: Bool {
        visible && !simulated && (guided || state == .freeDrive)
    }

    func begin(_ route: NavigationRoute) {
        guard route.waypoints.count >= 2 else { return }
        prepare(mode: route.mode, guided: true, simulated: false)
        optimizationTask?.cancel()
        optimizationTask = nil
        remainingOptimization = .idle
        pendingOptimizationRoute = nil
        pendingOptimizationTargets = []
        pendingOptimizationOrigin = nil
        stayedAtWaypoint = false
        staysOverrideAuto = false
        resetDepartureMonitor()
        completedTargets = []
        skippedTargets = []
        remainingOptimization = .idle
        insertionGeneration = UUID()
        currentTripSummary = nil
        tripStartedAt = Date()
        observedTripDistance = 0
        lastTripOffset = nil
        pendingRoute = route
        targets = Array(route.waypoints.dropFirst())
        preferences = route.preferences
        activeProvider = route.alternative.providerMetadata.provider
        if route.mode == .transit {
            install(route.alternative, targets: targets, with: nil)
        }
        location.start(mode: mode, background: settings.value.background)
        accessChanged()
        refreshResourcePolicy()
    }

    func stepTransitLeg(forward: Bool) {
        guard mode == .transit, var tracker = transitTracker else { return }
        if forward { tracker.stepForward() } else { tracker.stepBackward() }
        transitTracker = tracker
        let now = Date()
        transitProgress = tracker.evaluate(
            at: now, location: frame?.position, accuracy: frame?.horizontalAccuracy,
            fixAge: lastFixTime.map { max(0, now.timeIntervalSince($0)) },
            allowScheduleAdvance: false
        )
    }

    func beginFreeDrive() {
        cancelRemainingOptimization()
        completedTargets = []
        skippedTargets = []
        #if DEBUG
        if DebugRoadFixture.freeDrive {
            prepare(mode: .driving, guided: false, simulated: true)
            return
        }
        #endif
        prepare(mode: .driving, guided: false, simulated: false)
        location.start(mode: mode, background: false)
        accessChanged()
        refreshResourcePolicy()
    }

    func restore() {
        guard let record = recovery else { return }
        prepare(mode: record.mode, guided: true, simulated: false)
        optimizationTask?.cancel()
        optimizationTask = nil
        remainingOptimization = .idle
        pendingOptimizationRoute = nil
        pendingOptimizationTargets = []
        pendingOptimizationOrigin = nil
        tripStartedAt = record.tripStartedAt ?? Date()
        observedTripDistance = record.observedDistance ?? 0
        lastTripOffset = nil
        completedTargets = (record.completedWaypoints ?? []).map { $0.resolvedWaypoint() }
        skippedTargets = (record.skippedWaypoints ?? []).map { $0.resolvedWaypoint() }
        originalDestination = record.originalDestination?.resolvedWaypoint()
        preferences = record.preferences
        recoveredStop = record.arrivedWaypoint?.resolvedWaypoint()
        staysOverrideAuto = record.lifecycle == .stayingAtStop
        stayedAtWaypoint = staysOverrideAuto
        recoveryWarning = record.hasUnresolvedStops
            ? String(localized: "Some stops could not be fully saved. Review them before continuing.")
            : nil
        switch record.lifecycle {
        case .arrivedAtStop, .stayingAtStop:
            // A restored stop is stationary. It never auto-advances, even when continueAtStops is on
            // and even if the vehicle moves; only an explicit Continue may resume guidance. The
            // remaining route already excludes this stop, so `holdsForWaypoint` stays false to avoid
            // dropping the next destination from `remainingTargets`.
            holdsForWaypoint = false
            state = staysOverrideAuto ? .paused : .stoppedAtWaypoint
            waypointReached = recoveredStop?.title
            location.stop()
        case .paused, .awaitingConfirmation, .completed:
            state = .paused
            location.stop()
        default:
            state = .preparing
            location.start(mode: mode, background: settings.value.background)
        }
        accessChanged()
        refreshResourcePolicy()
        recoveryTask = Task { [weak self] in
            var recovered: [RouteWaypoint] = []
            var unresolved = false
            for waypoint in record.waypoints {
                guard !Task.isCancelled else { return }
                if waypoint.needsVerification || waypoint.reference == nil {
                    unresolved = true
                    recovered.append(waypoint.resolvedWaypoint())
                } else if let itinerary = waypoint.itineraryWaypoint() {
                    let resolved = await WaypointPlaceService.resolve(itinerary)
                    if resolved.point == nil { unresolved = true }
                    // Preserve the stable identity so completed/skipped history and insertion
                    // generation stay coherent after a recovery.
                    var stable = resolved
                    stable.id = waypoint.id
                    recovered.append(stable)
                } else {
                    unresolved = true
                    recovered.append(waypoint.resolvedWaypoint())
                }
            }
            var parkingContinuation = record.originalDestination?.resolvedWaypoint()
            if let original = record.originalDestination, !original.needsVerification,
               let waypoint = original.itineraryWaypoint() {
                var resolved = await WaypointPlaceService.resolve(waypoint)
                resolved.id = original.id
                parkingContinuation = resolved
            }
            guard let self, !Task.isCancelled else { return }
            self.targets = recovered
            self.originalDestination = parkingContinuation
            if unresolved {
                self.message = .unresolvedStop
                self.recoveryWarning = String(localized: "A recovered stop needs verification. Choose or replace it before continuing.")
                self.state = .startMismatch
                self.log.note(state: self.state, progress: nil, event: "recoveryUnresolvedStop")
                return
            }
            // A restored arrived/staying stop stays stationary until the user taps Continue.
            if self.recoveredStop != nil || self.state == .paused { return }
            if self.startupFilter.last != nil {
                self.replanFromHere()
            }
        }
    }

    func dismissRecovery() {
        recovery = nil
        recoveryNote = nil
        recoveryWarning = nil
        // Explicit discard of the visible current recovery. A hidden future-schema slot remains
        // owned by the newer build and is preserved by `clear()`.
        store.clear()
    }

    func setForeground(_ active: Bool) {
        let changed = self.active != active
        self.active = active
        if changed { log.recordForegroundTransition(active) }
        if !active, !guided {
            // Guided navigation keeps its verified average-speed section across a background
            // transition. Free Drive is foreground-only and releases its road session.
            road.stop()
        }
        if !active {
            stopTransitLiveRefresh()
        } else if visible && mode == .transit {
            startTransitLiveRefresh()
        }
        location.setForeground(active)
        refreshResourcePolicy()
        if active && visible { tick() }
    }

    func settingsChanged() {
        if !simulated { location.updateBackground(guided && settings.value.background) }
        if settings.value.voice == .muted { voice.stop() }
        refreshResourcePolicy()
    }

    /// Called from the app's memory-warning observer. Reconstructible presentation caches are
    /// released; route, itinerary, maneuver and recovery state are never touched.
    func handleMemoryPressure() {
        memoryPressureUntil = Date().addingTimeInterval(120)
        memoryPressureActive = true
        road.releaseDisposableCaches()
        log.recordMemoryPressure()
        log.note(state: state, progress: progress, event: "memoryPressure")
        refreshResourcePolicy()
    }

    var allowsOptionalTrafficRefresh: Bool {
        resourceDecision?.allowsTrafficRefresh ?? true
    }

    /// Called when connectivity returns. At most one gated reroute is attempted and only when the
    /// accepted route is no longer usable. There is no polling loop while offline.
    func connectivityChanged() {
        guard guided, !simulated, !offline(), state != .arrived, state != .ended else { return }
        let offRoute = progress?.routeMatchState == .confirmedOffRoute
        guard state == .startMismatch || offRoute else { return }
        replanFromHere()
    }

    var locationStatusText: String {
        if location.denied { return String(localized: "Denied") }
        if location.approximate { return String(localized: "When In Use, approximate") }
        return String(localized: "When In Use")
    }

    var locationUpdatesActive: Bool { location.isUpdating }

    var lastFixAgeText: String? {
        guard let lastFixTime else { return nil }
        let age = max(0, Date().timeIntervalSince(lastFixTime))
        return age < 2 ? String(localized: "Now") : "\(Int(age)) s"
    }

    private func thermalName(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        @unknown default: return "unknown"
        }
    }

    private func refreshResourcePolicy(now: Date = Date()) {        if let until = memoryPressureUntil, now >= until {
            memoryPressureUntil = nil
            memoryPressureActive = false
        }
        let input = NavigationResourceInput(
            mode: mode,
            guided: guided,
            foreground: active,
            backgroundPreference: settings.value.background,
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            thermalRawValue: ProcessInfo.processInfo.thermalState.rawValue,
            memoryPressure: memoryPressureActive,
            gpsQuality: gpsQuality,
            speed: frame?.speed,
            maneuverDistance: progress?.maneuverDistance
        )
        let decision = resourcePolicy.update(input, now: now)
        resourceDecision = decision
        if resourceProfile != decision.profile { resourceProfile = decision.profile }
        log.recordResourceState(
            thermal: thermalName(ProcessInfo.processInfo.thermalState),
            lowPower: input.lowPower,
            policy: decision.profile.rawValue,
            backgroundServiceRequested: guided && settings.value.background
        )
        // A stationary hold or a pause intentionally stopped location; never restart it merely to
        // apply a policy.
        guard state != .idle, state != .ended, state != .paused,
              state != .stoppedAtWaypoint, state != .arrived else { return }
        location.applyResourcePolicy(accuracy: decision.desiredAccuracy,
                                     distanceFilter: decision.distanceFilter,
                                     headingActive: decision.headingActive)
    }

    func roadSettingsChanged() {
        if !settings.road.enabled && !simulated { road.stop() }
    }

    func pauseVoice() {
        voicePaused.toggle()
        if voicePaused { voice.stop() }
    }

    func repeatInstruction() {
        if let instruction = repeatableInstruction { speak(instruction) }
    }

    func pause() {
        guard visible, state != .arrived, state != .stoppedAtWaypoint else { return }
        cancelRouteTask()
        location.stop()
        voice.stop()
        state = .paused
        road.stop()
        resetDepartureMonitor()
        persist(force: true)
    }

    func resume() {
        guard state == .paused else { return }
        if stayedAtWaypoint {
            continueAfterStay()
            return
        }
        if simulated { state = .simulation; return }
        state = geometry == nil && guided ? .preparing : .gpsUnavailable
        location.start(mode: mode, background: guided && settings.value.background)
        accessChanged()
    }

    func end() {
        if currentTripSummary == nil {
            currentTripSummary = makeTripSummary(now: Date(), arrived: state == .arrived)
        }
        stopServices()
        if guided && !simulated {
            store.clear()
            recovery = nil
            recoveryNote = nil
            recoveryWarning = nil
        }
        state = .ended
        resourcePolicy.reset()
        refreshResourcePolicy()
        targets = []
        stayedAtWaypoint = false
        staysOverrideAuto = false
        recoveredStop = nil
        resetDepartureMonitor()
        lastManeuverCue = nil
        completedTargets = []
        skippedTargets = []
        remainingOptimization = .idle
        optimizationTask?.cancel()
        optimizationTask = nil
        pendingOptimizationRoute = nil
        pendingOptimizationTargets = []
        pendingOptimizationOrigin = nil
        insertionGeneration = UUID()
        geometry = nil
        progress = nil
        transitProgress = nil
        transitTracker = nil
        activeRoute = nil
        activityState = nil
        frame = nil
        pendingRoute = nil
        originalDestination = nil
        simulated = false
        guided = false
        parkingResults = []
        along.reset()
        search.clear()
    }

    func replanFromHere() {
        guard guided, !simulated, !remainingTargets.isEmpty else { return }
        requestRoute(to: remainingTargets, purpose: .replace, manual: true)
    }

    /// Cancels an in-flight replacement without discarding the previously accepted route. The
    /// previous itinerary and guidance remain authoritative.
    func cancelPendingRouteRequest() {
        guard routeTask != nil || state == .recalculating else { return }
        let wasBlocking = state == .recalculating
        cancelRouteTask()
        cancelRemainingOptimization()
        message = nil
        guard wasBlocking else { return }
        if geometry == nil {
            state = .startMismatch
        } else {
            state = holdsForWaypoint ? .stoppedAtWaypoint : .navigating
        }
    }

    func skipWaypoint() {
        let remaining = remainingTargets
        guard guided, !simulated, remaining.count > 1 else { return }
        requestRoute(to: Array(remaining.dropFirst()), purpose: .edit, manual: true, skipping: remaining[0])
    }

    func continueFromWaypoint() {
        guard state == .stoppedAtWaypoint else { return }
        stayedAtWaypoint = false
        staysOverrideAuto = false
        resetDepartureMonitor()
        if recoveredStop != nil {
            continueFromDetachedArrival()
            return
        }
        stepToNextLeg()
    }

    /// Explicitly stay at an intermediate stop. The itinerary and completed history are preserved,
    /// navigation services pause, and continuation does not require a manual replan.
    func stayAtWaypoint() {
        guard state == .stoppedAtWaypoint else { return }
        stayedAtWaypoint = true
        // An explicit stay overrides continueAtStops for this visit; later movement alone is not
        // authorization to leave.
        staysOverrideAuto = true
        resetDepartureMonitor()
        cancelRouteTask()
        voice.stop()
        road.stop()
        location.stop()
        state = .paused
        persist(force: true)
    }

    func continueAfterStay() {
        guard stayedAtWaypoint, state == .paused else { return }
        stayedAtWaypoint = false
        staysOverrideAuto = false
        if recoveredStop != nil {
            continueFromDetachedArrival()
            return
        }
        state = .stoppedAtWaypoint
        location.start(mode: mode, background: guided && settings.value.background)
        stepToNextLeg()
    }

    private func continueFromDetachedArrival() {
        cancelRouteTask()
        cancelRemainingOptimization()
        recoveredStop = nil
        holdsForWaypoint = false
        waypointReached = nil
        state = geometry == nil ? .preparing : .gpsUnavailable
        location.start(mode: mode, background: guided && settings.value.background)
        accessChanged()
        persist(force: true)
        if geometry == nil { replanFromHere() }
    }

    var arrivedTarget: RouteWaypoint? {
        guard state == .stoppedAtWaypoint || (state == .paused && stayedAtWaypoint) else { return nil }
        if let recoveredStop { return recoveredStop }
        guard tracker.activeLeg >= 0, tracker.activeLeg < targets.count else { return nil }
        return targets[tracker.activeLeg]
    }

    var targetAfterArrival: RouteWaypoint? {
        if recoveredStop != nil { return remainingTargets.first }
        guard let arrived = arrivedTarget,
              let index = targets.firstIndex(where: { $0.id == arrived.id }),
              index + 1 < targets.count else { return nil }
        return targets[index + 1]
    }

    var nextLegDuration: TimeInterval? {
        if recoveredStop != nil { return nil }
        guard let arrived = arrivedTarget,
              let index = targets.firstIndex(where: { $0.id == arrived.id }),
              let geometry, index < geometry.legs.count else { return nil }
        return geometry.legs[index].totalTime
    }

    func addStop(_ waypoint: RouteWaypoint, before index: Int) {
        let remaining = remainingTargets
        guard canModify, guided, !remaining.isEmpty, remaining.count <= RouteDraft.maxStops else {
            message = .limits
            return
        }
        var modified = remaining
        modified.insert(waypoint, at: max(0, min(index, modified.count - 1)))
        requestRoute(to: modified, purpose: .edit, manual: true)
    }

    /// Compact quick-action capability available while the vehicle is moving. It never enables the
    /// detailed drag/scheduling editor, which remains gated by `canModify`.
    var canQuickEdit: Bool {
        guided && !simulated && visible && state != .arrived && state != .recalculating &&
            !routeEditPending && !remainingTargets.isEmpty
    }

    @discardableResult
    func addStopQuick(_ waypoint: RouteWaypoint, before index: Int,
                      offerToken: UUID? = nil,
                      overrideHardConflicts: Bool = false) -> Bool {
        guard canQuickEdit else {
            message = .limits
            return false
        }
        var remaining = remainingTargets
        guard !remaining.isEmpty, remaining.count <= RouteDraft.maxStops else {
            message = .limits
            return false
        }
        let clamped = max(0, min(index, remaining.count - 1))
        if let offerToken {
            guard let offer = currentInsertionOffer, offer.token == offerToken,
                  insertionIsCurrent(routeID: offer.routeID, identity: offer.identity,
                                     generation: offer.generation) else {
                // The sheet stayed open while the route or itinerary changed. Never commit a stale
                // index; the accepted route remains active.
                message = .editFailed
                currentInsertionOffer = nil
                return false
            }
            if !overrideHardConflicts, !offer.assessment.conflicts(at: clamped).isEmpty {
                message = .constraintConflict
                return false
            }
        }
        let offer = currentInsertionOffer
        remaining.insert(waypoint, at: clamped)
        insertionGeneration = UUID()
        // Reuse a validated replacement when it is still fresh, suitable and bound to the exact same
        // resulting itinerary.
        if let offer, let validation = offer.validations[clamped],
           validation.identityAfterInsert == remaining.map(\.id),
           validation.isFresh(at: Date(), current: latestReliable()?.raw.point ?? frame?.position) {
            currentInsertionOffer = nil
            install(validation.alternative, targets: remaining, with: latestReliable()?.raw, purpose: .edit)
            return true
        }
        currentInsertionOffer = nil
        requestRoute(to: remaining, purpose: .edit, manual: true,
                     allowHardConflictOverride: overrideHardConflicts)
        return true
    }

    @discardableResult
    func setDestinationQuick(_ waypoint: RouteWaypoint, offerToken: UUID? = nil,
                             overrideHardConflicts: Bool = false) -> Bool {
        guard canQuickEdit else {
            message = .limits
            return false
        }
        var remaining = remainingTargets
        guard !remaining.isEmpty else { return false }
        if let offerToken {
            guard let offer = currentInsertionOffer, offer.token == offerToken,
                  insertionIsCurrent(routeID: offer.routeID, identity: offer.identity,
                                     generation: offer.generation) else {
                message = .editFailed
                currentInsertionOffer = nil
                return false
            }
        }
        remaining[remaining.count - 1] = waypoint
        insertionGeneration = UUID()
        currentInsertionOffer = nil
        requestRoute(to: remaining, purpose: .edit, manual: true,
                     allowHardConflictOverride: overrideHardConflicts)
        return true
    }

    func moveRemainingStop(from: Int, to: Int) {
        var remaining = remainingTargets
        guard canModify, remaining.count > 2,
              remaining.indices.contains(from), remaining.indices.contains(to),
              from != to, from < remaining.count - 1, to < remaining.count - 1 else { return }
        remaining.insert(remaining.remove(at: from), at: to)
        requestRoute(to: remaining, purpose: .edit, manual: true)
    }

    func removeRemainingStop(_ id: UUID) {
        var remaining = remainingTargets
        guard canModify, remaining.count > 1, remaining.last?.id != id,
              let index = remaining.firstIndex(where: { $0.id == id }) else { return }
        remaining.remove(at: index)
        requestRoute(to: remaining, purpose: .edit, manual: true)
    }

    func skipRemainingStop(_ id: UUID) {
        var remaining = remainingTargets
        guard canModify, remaining.last?.id != id,
              let index = remaining.firstIndex(where: { $0.id == id }) else { return }
        let skipped = remaining.remove(at: index)
        requestRoute(to: remaining, purpose: .edit, manual: true, skipping: skipped)
    }

    func replaceDestination(_ waypoint: RouteWaypoint) {
        var remaining = remainingTargets
        guard canModify, !remaining.isEmpty else { return }
        remaining[remaining.count - 1] = waypoint
        requestRoute(to: remaining, purpose: .edit, manual: true)
    }

    /// Direction-aware best insertion: locate the tapped place against the current route geometry
    /// and insert before the next remaining stop. It never ranks by straight-line distance alone.
    func bestInsertionIndex(for point: GeoPoint) -> Int {
        let remaining = remainingTargets
        guard remaining.count > 1 else { return 0 }
        guard let geometry else { return max(0, remaining.count - 1) }
        return NavigationInsertionPlanner.bestIndex(for: point, remaining: remaining,
                                                     geometry: geometry)
    }

    /// Updates visit/schedule metadata for a remaining stop. This does not recalculate the route;
    /// it only changes the projected schedule and is therefore safe for a stopped or paused vehicle.
    @discardableResult
    func updateRemainingWaypoint(_ waypoint: RouteWaypoint) -> Bool {
        guard canModify,
              let index = targets.firstIndex(where: { $0.id == waypoint.id }),
              index >= targets.count - remainingTargets.count else { return false }
        if routeEditPending || activeRequestPurpose?.isAlternative == true { cancelRouteTask() }
        cancelRemainingOptimization()
        insertionGeneration = UUID()
        currentInsertionOffer = nil
        targets[index] = waypoint
        persist(force: true)
        return true
    }

    /// One matrix request evaluates every position. Positions that project a hard arrival-window or
    /// verified-opening-hours conflict are rejected before ranking. At most two real route
    /// validations (the recommended position and the "next stop" position) then confirm the visible
    /// savings; matrix-only numbers are never labelled as validated full-route savings.
    func bestInsertionOffer(for waypoint: RouteWaypoint) async -> NavigationInsertionOffer? {
        guard canQuickEdit, let candidate = waypoint.point,
              let origin = latestReliable()?.raw.point ?? frame?.position else { return nil }
        let remaining = remainingTargets
        guard !remaining.isEmpty, remaining.count <= RouteDraft.maxStops else { return nil }
        let routeToken = routeID
        let identity = targetIdentity(remaining)
        let generation = insertionGeneration
        let token = UUID()
        var validations: [Int: NavigationInsertionValidation] = [:]
        var assessment: NavigationInsertionAssessment?

        if let provider = insertionMatrixProvider(),
           let points = matrixPoints(origin: origin, remaining: remaining, candidate: waypoint),
           points.count <= 10 {
            do {
                let matrix = try await provider.matrix(for: points, mode: mode,
                                                       preferences: preferences)
                try Task.checkCancellation()
                guard insertionIsCurrent(routeID: routeToken, identity: identity,
                                         generation: generation) else { return nil }
                assessment = NavigationInsertionPlanner.assessMatrixInsertion(
                    candidate: waypoint, remaining: remaining, matrix: matrix,
                    departure: Date()
                )
                if assessment != nil {
                    log.note(state: state, progress: progress, event: "insertionMatrix")
                }
            } catch is CancellationError {
                return nil
            } catch {
                // Fall through to the permitted route-position suggestion.
            }
        }

        guard insertionIsCurrent(routeID: routeToken, identity: identity,
                                 generation: generation) else { return nil }

        var indices = Set<Int>()
        indices.insert(0)
        if let index = assessment?.recommendation?.index {
            indices.insert(index)
        } else if assessment == nil, let geometry {
            indices.insert(NavigationInsertionPlanner.bestIndex(for: candidate, remaining: remaining,
                                                               geometry: geometry))
        }
        for index in indices.sorted() {
            guard !Task.isCancelled else { return nil }
            if let validation = await validateInsertion(for: waypoint, before: index,
                                                         origin: origin, remaining: remaining) {
                validations[index] = validation
            }
        }
        guard insertionIsCurrent(routeID: routeToken, identity: identity,
                                 generation: generation) else { return nil }

        var recommendation = assessment?.recommendation
        var conflicts: [Int: [ItineraryConflict]] = assessment?.conflictsByPosition ?? [:]
        for (index, validation) in validations {
            if validation.hardConflicts.isEmpty {
                conflicts.removeValue(forKey: index)
            } else {
                conflicts[index] = validation.hardConflicts
            }
        }

        if let current = recommendation {
            if let validation = validations[current.index] {
                if validation.hardConflicts.isEmpty {
                    recommendation = NavigationInsertionRecommendation(
                        index: current.index,
                        additionalDrivingTime: validation.additionalTime,
                        additionalDistance: current.additionalDistance,
                        finalArrival: validation.finalArrival,
                        waiting: validation.waiting,
                        method: current.method
                    )
                } else {
                    recommendation = nil
                }
            }
        } else if assessment == nil, let geometry {
            let index = NavigationInsertionPlanner.bestIndex(for: candidate, remaining: remaining,
                                                             geometry: geometry)
            if let validation = validations[index], validation.hardConflicts.isEmpty {
                recommendation = NavigationInsertionRecommendation(
                    index: index,
                    additionalDrivingTime: validation.additionalTime,
                    additionalDistance: nil,
                    finalArrival: validation.finalArrival,
                    waiting: validation.waiting,
                    method: .routePosition
                )
            }
        }

        let offer = NavigationInsertionOffer(
            token: token,
            routeID: routeToken,
            generation: generation,
            identity: identity,
            assessment: NavigationInsertionAssessment(recommendation: recommendation,
                                                      conflictsByPosition: conflicts),
            validations: validations
        )
        currentInsertionOffer = offer
        return offer
    }

    /// Backward-compatible entry point for callers that only need the recommendation.
    func bestInsertion(for waypoint: RouteWaypoint) async -> NavigationInsertionRecommendation? {
        await bestInsertionOffer(for: waypoint)?.assessment.recommendation
    }

    /// Estimates the additional remaining driving time using the selected routing provider and all
    /// remaining stops. Returns nil rather than a fabricated estimate when the route is unavailable.
    func estimateInsertionDelay(for waypoint: RouteWaypoint, before index: Int) async -> TimeInterval? {
        guard canQuickEdit, let origin = latestReliable()?.raw.point ?? frame?.position else { return nil }
        let remaining = remainingTargets
        guard !remaining.isEmpty, remaining.count <= RouteDraft.maxStops else { return nil }
        return await validateInsertion(for: waypoint, before: index, origin: origin,
                                       remaining: remaining)?.additionalTime
    }

    private func validateInsertion(for waypoint: RouteWaypoint, before index: Int,
                                   origin: GeoPoint,
                                   remaining: [RouteWaypoint]) async -> NavigationInsertionValidation? {
        guard !remaining.isEmpty, remaining.count <= RouteDraft.maxStops else { return nil }
        let clamped = max(0, min(index, remaining.count - 1))
        var modified = remaining
        modified.insert(waypoint, at: clamped)
        guard let final = modified.last else { return nil }
        let draft = RouteDraft(start: .coordinate(origin), destination: final,
                               stops: Array(modified.dropLast()), mode: mode,
                               preferences: preferences)
        guard let plan = try? await router.calculate(draft), let selected = plan.selected else {
            return nil
        }
        let durations = selected.legs.map(\.option.duration)
        guard durations.count == modified.count else { return nil }
        let departure = Date()
        let schedule = ActiveItineraryScheduleProjector.project(
            remaining: modified, legDurations: durations, departure: departure
        )
        let total = durations.reduce(0, +)
        guard let currentRemaining = progress?.remainingTime else { return nil }
        return NavigationInsertionValidation(
            index: clamped,
            identityAfterInsert: modified.map(\.id),
            alternative: selected,
            origin: origin,
            additionalTime: max(0, total - currentRemaining),
            finalArrival: schedule?.finalArrival,
            waiting: schedule?.totalWaiting ?? 0,
            hardConflicts: schedule?.hardConflicts ?? [],
            createdAt: departure
        )
    }

    private func insertionIsCurrent(routeID: UUID, identity: [UUID], generation: UUID) -> Bool {
        routeID == self.routeID && identity == targetIdentity(remainingTargets) &&
            generation == insertionGeneration
    }

    private func insertionMatrixProvider() -> (any TravelTimeMatrixProviding)? {
        switch activeProvider {
        case .osrm:
            return OSRMMatrixProvider()
        case .valhalla, .automatic:
            return ValhallaMatrixProvider()
        case .apple:
            return OptimizationSettings.crossProviderConsent() ? ValhallaMatrixProvider() : nil
        case .transitous:
            return nil
        }
    }

    private func matrixPoints(origin: GeoPoint, remaining: [RouteWaypoint],
                              candidate: RouteWaypoint) -> [GeoPoint]? {
        var points = [origin]
        for waypoint in remaining {
            guard let point = waypoint.point,
                  point.latitude.isFinite, point.longitude.isFinite else { return nil }
            points.append(point)
        }
        guard let candidatePoint = candidate.point,
              candidatePoint.latitude.isFinite, candidatePoint.longitude.isFinite else { return nil }
        points.append(candidatePoint)
        return points
    }

    func chooseParking(_ suggestion: ParkingSuggestion, finishThere: Bool) {
        guard canModify, let destination, !remainingTargets.isEmpty else { return }
        let parking = RouteWaypoint(place: suggestion.place)
        if finishThere {
            let modified = Array(remainingTargets.dropLast()) + [parking]
            requestRoute(to: modified, purpose: .park(destination), manual: true)
        } else {
            addStop(parking, before: remainingTargets.count - 1)
        }
    }

    /// Explicit remaining-trip optimization. One matrix request is followed by one full-route
    /// validation before any comparison is shown. The accepted route is replaced only on Apply.
    func previewRemainingOptimization() {
        guard canOptimizeRemaining, routeTask == nil, !needsRefresh,
              let origin = latestReliable()?.raw.point ?? frame?.position else { return }
        let remaining = remainingTargets
        guard remaining.count >= 3, remaining.count <= RouteDraft.maxStops + 1,
              let final = remaining.last else { return }
        let provider: any TravelTimeMatrixProviding
        switch activeProvider {
        case .osrm:
            provider = OSRMMatrixProvider()
        case .valhalla, .automatic:
            provider = ValhallaMatrixProvider()
        case .apple:
            guard OptimizationSettings.crossProviderConsent() else {
                remainingOptimization = .consentRequired
                return
            }
            provider = ValhallaMatrixProvider()
        case .transitous:
            remainingOptimization = .failed(.unsupportedProvider)
            return
        }
        var points = [origin]
        for waypoint in remaining {
            guard let point = waypoint.point,
                  point.latitude.isFinite, point.longitude.isFinite else {
                remainingOptimization = .failed(.missingLocation)
                return
            }
            points.append(point)
        }
        guard points.count <= 10 else {
            remainingOptimization = .failed(.tooManyLocations)
            return
        }
        var draft = RouteDraft(start: .coordinate(origin), destination: final,
                               stops: Array(remaining.dropLast()), mode: mode,
                               preferences: preferences)
        draft.fixOrigin = true
        draft.fixDestination = true
        let routeToken = routeID
        cancelRemainingOptimization()
        remainingOptimization = .loading
        let matrixProvider = provider
        optimizationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let matrix = try await matrixProvider.matrix(for: points, mode: self.mode,
                                                             preferences: self.preferences)
                try Task.checkCancellation()
                guard routeToken == self.routeID,
                      remaining == self.remainingTargets else { return }
                let result = try ItineraryOptimizer.optimize(draft: draft, matrix: matrix,
                                                              now: Date())
                guard result.isMeaningful, result.hardConstraintsSatisfied else {
                    self.remainingOptimization = .noImprovement
                    return
                }
                let byID = Dictionary(uniqueKeysWithValues: remaining.map { ($0.id, $0) })
                let reordered = result.order.compactMap { byID[$0] }
                guard reordered.count == remaining.count, let newFinal = reordered.last else {
                    self.remainingOptimization = .failed(.invalidMatrix)
                    return
                }
                var candidate = RouteDraft(start: .coordinate(origin), destination: newFinal,
                                           stops: Array(reordered.dropLast()), mode: self.mode,
                                           preferences: self.preferences)
                candidate.fixOrigin = true
                candidate.fixDestination = true
                let plan = try await self.router.calculate(candidate)
                try Task.checkCancellation()
                guard routeToken == self.routeID,
                      remaining == self.remainingTargets else { return }
                guard let selected = plan.selected,
                      plan.itinerarySchedule?.hasHardConflicts != true else {
                    self.remainingOptimization = .failed(.noFeasibleOrder)
                    return
                }
                self.pendingOptimizationRoute = selected
                self.pendingOptimizationTargets = reordered
                self.pendingOptimizationOrigin = origin
                self.optimizationBase = remaining
                self.remainingOptimization = .preview(RemainingOptimizationPreview(
                    order: reordered.map(\.id),
                    titles: reordered.map(\.title),
                    method: result.method,
                    originalDuration: result.originalMatrixDuration,
                    optimizedDuration: result.matrixDuration,
                    estimatedSavings: result.estimatedSavings,
                    matrixProvider: matrix.provider,
                    finalArrival: plan.itinerarySchedule?.finalArrival,
                    distanceChange: nil
                ))
                self.log.note(state: self.state, progress: self.progress,
                              event: "remainingOptimizationPreview")
            } catch is CancellationError {
                return
            } catch let error as ItineraryOptimizationError {
                self.remainingOptimization = .failed(error)
            } catch {
                self.remainingOptimization = .failed(.providerUnavailable)
            }
        }
    }

    func applyRemainingOptimization() {
        guard case .preview = remainingOptimization,
              let route = pendingOptimizationRoute,
              routeTask == nil, !needsRefresh, optimizationBase == remainingTargets else {
            cancelRemainingOptimization()
            return
        }
        let targets = pendingOptimizationTargets
        let current = latestReliable()?.raw
        let connects = current.flatMap { RouteSpatial.nearest(to: $0.point, on: route)?.distance }
        let corridor = max(90, (current?.accuracy ?? 0) * 2.2)
        let drift = current.flatMap { fix in
            pendingOptimizationOrigin.map { fix.point.distance(to: $0) }
        } ?? .infinity
        cancelRemainingOptimization()
        if let current, let connects, connects <= corridor, drift <= 1_500 {
            install(route, targets: targets, with: current, purpose: .edit)
        } else {
            requestRoute(to: targets, purpose: .edit, manual: true)
        }
    }

    func cancelRemainingOptimization() {
        optimizationTask?.cancel()
        optimizationTask = nil
        pendingOptimizationRoute = nil
        pendingOptimizationTargets = []
        pendingOptimizationOrigin = nil
        optimizationBase = []
        remainingOptimization = .idle
    }

    func allowCrossProviderRemainingOptimization() {
        OptimizationSettings.setCrossProviderConsent(true)
        previewRemainingOptimization()
    }

    func alternativePreview() {
        guard state == .navigating, mode == .driving, !needsRefresh else { return }
        requestRoute(to: remainingTargets, purpose: .alternative, manual: true)
    }

    func acceptOffer() {
        guard let offer, offer.isFresh(at: Date(), current: latestReliable()?.raw.point),
              targetIdentity(offer.targets) == targetIdentity(remainingTargets) else {
            self.offer = nil
            message = .expiredOffer
            return
        }
        cancelRouteTask()
        install(offer.route, targets: offer.targets, with: latestReliable()?.raw)
        message = nil
    }

    func rejectOffer() {
        offer = nil
        nextAlternative = Date().addingTimeInterval(max(settings.value.alternativeInterval, 180))
    }

    func corridorSearch(_ category: PlaceCategory,
                        scope: NavigationSearchScope = .ahead) {
        guard !simulated else { return }
        switch scope {
        case .ahead:
            guard guided, canModify, supportsAheadSearch, let geometry else { return }
            let offset = geometryOffset
            let paths = geometry.paths(from: offset, through: geometry.length)
            let remaining = geometry.legs.filter { $0.to > offset }
            let legs = zip(remaining, paths).enumerated().map { index, pair in
                let original = pair.0.route
                let option = LegOption(name: original.option.name, distance: original.option.distance,
                                       duration: original.option.duration, geometry: pair.1, steps: [],
                                       notices: [], tolls: .unavailable, highways: .unavailable)
                return RouteLeg(index: index, option: option, departure: original.departure,
                                arrival: original.arrival)
            }
            along.find(category, along: RouteAlternative(legs: legs))
        case .nearby:
            guard canSearchNearby, let center = frame?.position else { return }
            along.findNearby(category, center: center, radius: 5_000)
        case .nextStop:
            guard guided, canSearchNearby,
                  let center = remainingTargets.first?.point ?? destination?.point else { return }
            along.findNearby(category, center: center, radius: 5_000)
        case .destination:
            guard guided, canSearchNearby, let center = destination?.point else { return }
            along.findNearby(category, center: center, radius: 5_000)
        }
    }

    func beginSimulation(_ route: NavigationRoute) {
        prepare(mode: route.mode, guided: true, simulated: true)
        completedTargets = []
        skippedTargets = []
        preferences = route.preferences
        install(route.alternative, targets: Array(route.waypoints.dropFirst()), with: nil)
    }

    func presentedManeuver(_ maneuver: NavigationManeuver) -> NavigationManeuver {
        guard settings.road.enabled, let geometry, let topology = road.cachedTopology else { return maneuver }
        return geometry.resolvedRoundabout(maneuver, topology: topology)
    }

    /// Cache-first predictive tile warm-up for independent routes only. Apple route geometry is
    /// never associated with OSM data, and route planning never reaches this method. The next two
    /// relevant maneuvers share the existing 3 km horizon, 600 m evaluation cadence, 16-tile bound
    /// and 20 s provider pacing.
    private func prefetchGuidanceTopologyIfNeeded() {
        guard resourceDecision?.allowsTopologyPrefetch ?? true,
              mode == .driving, guided, settings.road.enabled,
              activeProvider == .osrm || activeProvider == .valhalla,
              let geometry, let progress, progress.reliable else { return }
        if lastGuidancePrefetchRouteID != routeID {
            lastGuidancePrefetchRouteID = routeID
            lastGuidancePrefetchOffset = -Double.greatestFiniteMagnitude
            road.cancelPrefetch()
        }
        let offset = progress.offset
        guard offset.isFinite, offset >= 0,
              offset - lastGuidancePrefetchOffset >= 600 else { return }
        lastGuidancePrefetchOffset = offset
        let upcoming = ManeuverPreviewController.upcomingManeuvers(
            from: geometry,
            legIndex: progress.legIndex,
            currentOffset: offset,
            currentManeuverID: progress.current?.id
        ).filter { $0.offset >= offset - 5 && $0.offset - offset <= 3_000 }
        guard !upcoming.isEmpty else { return }
        let permitted = upcoming.contains {
            JurisdictionPolicy.permitsMappedEnforcement(
                in: GlobalRegionEngine.countryCode(at: $0.location)
            )
        }
        road.prefetchTopology(
            for: Array(upcoming.prefix(2)),
            includesEnforcement: permitted && roadOptions.camerasEnabled
        )
    }

    private func independentRoutePosition() -> ((Double) -> GeoPoint?)? {
        guard !needsRefresh, let progress, progress.reliable, let geometry,
              let leg = geometry.legs.first(where: { $0.route.index == progress.legIndex }),
              [.valhalla, .osrm].contains(leg.route.option.providerMetadata.provider) else { return nil }
        return { lookAhead in
            let offset = progress.offset + lookAhead
            guard (leg.from...leg.to).contains(offset) else { return nil }
            return geometry.position(at: offset)
        }
    }

    /// Independent lane association is limited to Valhalla/OSRM routes. It uses absolute route
    /// offsets so the resolver can inspect the approach and departure geometry around the maneuver.
    private func independentLaneRequest() -> ManeuverLaneResolver.Request? {
        guard mode == .driving, guided, settings.road.enabled, settings.road.showLaneGuidance,
              activeProvider == .valhalla || activeProvider == .osrm,
              !needsRefresh, let progress, progress.reliable, let geometry,
              let leg = geometry.legs.first(where: { $0.route.index == progress.legIndex }) else { return nil }
        let upcoming = ManeuverPreviewController.upcomingManeuvers(
            from: geometry,
            legIndex: progress.legIndex,
            currentOffset: progress.offset,
            currentManeuverID: progress.current?.id
        )
        guard !upcoming.isEmpty else { return nil }
        let focus = upcoming.first?.location ?? frame?.position ?? leg.route.option.geometry.first
        let drivingSide = focus.map { GlobalRegionEngine.drivingSide(at: $0) } ?? .right
        return ManeuverLaneResolver.Request(
            routeID: routeID,
            provider: activeProvider,
            offset: progress.offset,
            speed: frame?.speed,
            drivingSide: drivingSide,
            maneuvers: Array(upcoming.prefix(3)),
            positionAt: { routeOffset in
                guard (leg.from...leg.to).contains(routeOffset) else { return nil }
                return geometry.position(at: routeOffset)
            }
        )
    }

    private func enqueueRadarAlert(_ alert: NavigationRoadIntelligence.Alert, now: Date, speed: Double?) {
        let id: String
        let message: String
        let priority: Int
        let expiresAt: Date
        let tone: Bool
        let spoken: Bool
        let category: PendingRadarCategory
        switch alert {
        case .overspeed:
            id = "overspeed"
            message = String(localized: "Speed limit exceeded")
            priority = 1
            expiresAt = now.addingTimeInterval(20)
            tone = settings.road.soundOverspeed
            spoken = settings.road.speakOverspeed
            category = .overspeed
        case .camera(let encounter):
            id = encounter.encounterID
            message = encounter.kind.spokenTitle
            priority = 3
            let travelTime = encounter.distance / max(8, speed ?? 8)
            expiresAt = now.addingTimeInterval(min(30, max(10, travelTime + 5)))
            tone = roadOptions.cameraSound
            spoken = roadOptions.cameraVoice
            category = .camera
        case .averageSpeedEntered(let relationID):
            id = "average-entered-\(relationID)"
            message = String(localized: "Entering average speed section")
            priority = 2
            expiresAt = now.addingTimeInterval(15)
            tone = roadOptions.cameraSound
            spoken = roadOptions.cameraVoice
            category = .average
        case .averageSpeedCompleted(let relationID):
            id = "average-completed-\(relationID)"
            message = String(localized: "Average speed section ended")
            priority = 2
            expiresAt = now.addingTimeInterval(15)
            tone = roadOptions.cameraSound
            spoken = roadOptions.cameraVoice
            category = .average
        }
        deliveredRadarAlerts = deliveredRadarAlerts.filter { now.timeIntervalSince($0.value) < 300 }
        if deliveredRadarAlerts[id] != nil {
            radarDeliveryInfo.lastSuppression = "alreadyDelivered"
            return
        }
        if var pending = pendingRadarAlert, pending.id == id {
            pending.expiresAt = max(pending.expiresAt, expiresAt)
            pendingRadarAlert = pending
            return
        }
        if let pending = pendingRadarAlert, pending.priority > priority {
            radarDeliveryInfo.lastSuppression = "higherPriorityPending"
            return
        }
        guard tone || spoken else {
            radarDeliveryInfo.lastSuppression = "audioDisabled"
            return
        }
        pendingRadarAlert = PendingRadarAlert(id: id, message: message, detectedAt: now,
                                              expiresAt: expiresAt, priority: priority,
                                              tone: tone, spoken: spoken, category: category)
        radarDeliveryInfo.phase = "detected"
        radarDeliveryInfo.lastEvent = id
        radarDeliveryInfo.lastSuppression = nil
    }

    private func deliverPendingRadarAlert(now: Date, progress: NavigationProgress?) {
        guard var pending = pendingRadarAlert else { return }
        guard visible, mode == .driving else { return }
        if now >= pending.expiresAt {
            pendingRadarAlert = nil
            radarDeliveryInfo.phase = "expired"
            radarDeliveryInfo.lastOutcome = "expired"
            radarDeliveryInfo.expired += 1
            return
        }
        if deliveredRadarAlerts[pending.id] != nil {
            pendingRadarAlert = nil
            return
        }
        // A camera event that is no longer the current approach is obsolete. Never play a warning
        // after the device has been passed merely because an older pending event has not expired.
        if pending.category == .camera,
           let current = road.details?.camera,
           current.encounterID != pending.id {
            pendingRadarAlert = nil
            radarDeliveryInfo.phase = "expired"
            radarDeliveryInfo.lastOutcome = "expired"
            radarDeliveryInfo.expired += 1
            return
        }
        guard !voicePaused else {
            radarDeliveryInfo.phase = "pending"
            radarDeliveryInfo.lastSuppression = "voicePaused"
            return
        }
        if guided, let distance = progress?.maneuverDistance, distance <= 100, distance >= -5 {
            radarDeliveryInfo.phase = "pending"
            radarDeliveryInfo.lastSuppression = "maneuverPriority"
            return
        }
        let audio = radarAudioFlags(pending.category)
        guard audio.tone || audio.spoken else {
            pendingRadarAlert = nil
            radarDeliveryInfo.phase = "suppressed"
            radarDeliveryInfo.lastSuppression = "audioDisabled"
            return
        }
        let acceptance = voice.roadAlert(pending.message, settings: settings.value,
                                          tone: audio.tone, spoken: audio.spoken)
        pending.attempts += 1
        radarDeliveryInfo.attempts += 1
        switch acceptance {
        case .toneStarted, .speechStarted:
            deliveredRadarAlerts[pending.id] = now
            pendingRadarAlert = nil
            radarDeliveryInfo.phase = "delivered"
            radarDeliveryInfo.lastOutcome = acceptance.rawValue
            radarDeliveryInfo.lastSuppression = nil
            radarDeliveryInfo.delivered += 1
        case .busy:
            pendingRadarAlert = pending
            radarDeliveryInfo.phase = "pending"
            radarDeliveryInfo.lastOutcome = "busyAudio"
        case .disabled, .unavailable:
            pendingRadarAlert = nil
            radarDeliveryInfo.phase = "suppressed"
            radarDeliveryInfo.lastOutcome = acceptance.rawValue
            radarDeliveryInfo.lastSuppression = acceptance.rawValue
        }
    }

    private func clearRadarDelivery() {
        pendingRadarAlert = nil
        deliveredRadarAlerts.removeAll()
    }

    private func radarAudioFlags(_ category: PendingRadarCategory) -> (tone: Bool, spoken: Bool) {
        switch category {
        case .overspeed:
            return (settings.road.soundOverspeed, settings.road.speakOverspeed)
        case .camera, .average:
            return (roadOptions.cameraSound, roadOptions.cameraVoice)
        }
    }

    func receive(_ input: NavigationFix, now: Date = Date()) {
        guard visible, input.simulated == simulated, state != .arrived, state != .paused else { return }
        if state == .stoppedAtWaypoint {
            if holdsForWaypoint { evaluateDeparture(input, now: now) }
            return
        }
        if geometry == nil && guided {
            startup(input, now: now)
            return
        }

        guard let update = tracker.receive(input, now: now, allowArrival: !needsRefresh && state != .recalculating) else {
            log.recordLocationFix(accepted: false)
            let profile = NavigationProfile(mode: mode)
            gpsQuality = NavigationGPSQuality.evaluate(
                accuracy: input.accuracy,
                fixAge: max(0, now.timeIntervalSince(input.time)),
                approximate: location.approximate,
                estimated: false,
                profile: profile
            )
            // Separate GPS validity from route matching: a slightly inaccurate or jittery fix
            // does NOT mean GPS signal is lost. Only mark gpsUnavailable when GPS accuracy is
            // truly unusable (negative or far above maxAccuracy) or when no fixes arrive (handled in tick()).
            if input.accuracy >= 0 && input.accuracy <= profile.maxAccuracy {
                lastFixTime = input.time
            } else if guided, input.time > (lastFixTime ?? .distantPast),
                      (input.accuracy < 0 || input.accuracy > profile.maxAccuracy * 1.5) {
                state = state == .navigating || state == .simulation ? .gpsUnavailable : state
                voice.stop()
                log.note(state: state, progress: nil, accuracy: input.accuracy, event: "unusableGPSFix")
            }
            return
        }
        frame = update
        lastFixTime = input.time
        log.recordLocationFix(accepted: true)
        let previousQuality = gpsQuality
        gpsQuality = location.approximate ? .approximate : update.gpsQuality
        if update.gpsQuality == .reliable {
            if previousQuality.isDegraded { gpsRecoveredAt = now }
            outageStartedAt = nil
            outageNoticeSpoken = false
        }
        refreshResourcePolicy(now: now)
        if var updatedProgress = update.progress {
            updatedProgress.current = updatedProgress.current.map(presentedManeuver)
            updatedProgress.following = updatedProgress.following.map(presentedManeuver)
            updatedProgress.laneTimingMultiplier = roadOptions.laneAdvanceTiming.multiplier
            if (progress?.current?.id != updatedProgress.current?.id || !updatedProgress.reliable ||
                updatedProgress.current.map { updatedProgress.offset > $0.offset + 2 } == true),
               state == .navigating { voice.stop() }
            trackProgressDistance(updatedProgress)
            progress = updatedProgress
        }
        prefetchGuidanceTopologyIfNeeded()
        log.note(state: state, progress: progress, accuracy: input.accuracy,
                 fixAgeSeconds: max(0, now.timeIntervalSince(input.time)))
        if state == .gpsUnavailable || state == .preparing {
            state = guided ? (simulated ? .simulation : .navigating) : .freeDrive
            if !needsRefresh { message = nil }
        }
        if holdsForWaypoint { return }
        if let arrival = update.arrival, !needsRefresh, state != .recalculating {
            reach(arrival)
            return
        }
        if update.deviation != nil, guided {
            deviationActive = true
            voice.stop()
            log.note(state: state, progress: progress, event: update.deviation == .oppositeDirection ? "opposedCourse" : "offRoute")
            let stabilized = gpsRecoveredAt.map { now.timeIntervalSince($0) >= 5 } ?? true
            if simulated {
                message = .deviation
            } else if offline() {
                needsRefresh = true
                message = .offline
            } else if (routeTask == nil || routeEditPending || activeRequestPurpose?.isAlternative == true),
                      !automaticBlocked, stabilized {
                needsRefresh = true
                message = .deviation
                requestRoute(to: remainingTargets, purpose: .replace, manual: false)
            } else if !stabilized {
                // A single returning fix never triggers an immediate reroute.
                message = .deviation
            }
        } else if update.progress?.reliable == true, deviationActive, routeTask == nil {
            deviationActive = false
            needsRefresh = false
            message = nil
        }

        var pendingRoadAlert: NavigationRoadIntelligence.Alert?
        if mode == .driving, active || (guided && settings.value.background) {
            pendingRoadAlert = road.receive(input, now: now, options: roadOptions, guided: guided,
                                            routePosition: independentRoutePosition(),
                                            laneRequest: independentLaneRequest())
            if let lanes = road.details?.associatedLanes,
               let current = progress?.current,
               lanes.maneuverID == current.id,
               progress?.reliable == true {
                progress?.contextualLanes = lanes
            } else {
                progress?.contextualLanes = nil
            }
            if let straight = road.details?.straightThroughLanes,
               let distance = road.details?.straightThroughDistance,
               progress?.reliable == true {
                progress?.straightThroughLanes = straight
                progress?.straightThroughDistance = distance
                progress?.straightThroughContextID = straight.contextID
            } else {
                progress?.straightThroughLanes = nil
                progress?.straightThroughDistance = nil
                progress?.straightThroughContextID = nil
            }
        }
        if let progress, validInstructions, !simulated {
            let voiceLocale = Locale(identifier: settings.value.language.code
                                    ?? Bundle.main.preferredLocalizations.first ?? Locale.current.identifier)
            var mainCueSpoken = false
            if let prompt = cues.cue(route: routeID, progress: progress, speed: update.speed,
                                     walking: mode == .walking, mode: settings.value.voice,
                                     units: distanceUnits, locale: voiceLocale, routeMode: mode) {
                speak(prompt)
                mainCueSpoken = true
            }
            if !mainCueSpoken, !voicePaused,
               let lanePrompt = cues.laneCue(route: routeID, progress: progress,
                                             lanes: progress.activeLanes,
                                             distance: progress.activeLaneDistance,
                                             speed: update.speed, mode: settings.value.voice,
                                             road: roadOptions, locale: voiceLocale) {
                speak(lanePrompt, replayable: false)
            }
            checkParking(progress)
            if mode == .driving, settings.value.fasterRoutes, offer == nil,
               resourceDecision?.allowsAlternativeChecks ?? true,
               now >= nextAlternative, progress.remainingTime >= 420, routeTask == nil {
                requestRoute(to: remainingTargets, purpose: .alternative, manual: false)
            }
        }
        // Radar delivery is intentionally outside the guided-progress branch. A foreground Free
        // Drive has no progress and still receives eligible mapped warnings.
        if mode == .driving, let pendingRoadAlert {
            enqueueRadarAlert(pendingRoadAlert, now: now, speed: update.speed)
        }
        deliverPendingRadarAlert(now: now, progress: progress)
        if mode == .transit, var tTracker = transitTracker {
            transitProgress = tTracker.evaluate(
                at: now, location: update.position, accuracy: input.accuracy,
                fixAge: max(0, now.timeIntervalSince(input.time))
            )
            transitTracker = tTracker
        }
        syncActivityState(at: now)
        if let origin = blockOrigin, origin.distance(to: update.raw) > 400 {
            automaticBlocked = false
            consecutiveReroutes = 0
            blockOrigin = nil
        }
        if !simulated, guided { persist(force: false, now: now) }
    }

    func tick(now: Date = Date()) {
        guard visible, state != .paused, state != .arrived, state != .stoppedAtWaypoint,
              !holdsForWaypoint else { return }
        refreshResourcePolicy(now: now)
        road.expire(now: now)
        deliverPendingRadarAlert(now: now, progress: progress)
        let profile = NavigationProfile(mode: mode)
        let stale = now.timeIntervalSince(lastFixTime ?? startedAt) > profile.staleAfter
        if stale && state != .recalculating && state != .startMismatch {
            if state != .gpsUnavailable {
                state = .gpsUnavailable
                if !simulated && location.denied {
                    message = .permission
                } else {
                    message = !simulated && location.approximate ? .approximate : .stale
                }
                voice.stop()
            }
            if outageStartedAt == nil { outageStartedAt = now }
            let canAnnounce = active || settings.value.background
            if canAnnounce, !simulated, !outageNoticeSpoken,
               let started = outageStartedAt,
               now.timeIntervalSince(started) >= 60,
               settings.value.voice != .muted, !voicePaused {
                outageNoticeSpoken = true
                speak(String(localized: "GPS signal lost. Guidance resumes when location returns."),
                      replayable: false)
            }
        }
        // Short tunnel/dropout continuity: move only the displayed marker from the last reliable
        // fix. Progress, maneuvers, arrival and average-speed distance stay frozen.
        if state == .gpsUnavailable, !simulated, let last = tracker.lastFix,
           let estimate = tracker.estimatedDisplayPosition(at: now) {
            frame = NavigationUpdate(
                position: estimate.point,
                raw: last.raw.point,
                filtered: estimate.point,
                heading: estimate.heading ?? frame?.heading ?? 0,
                speed: last.speed,
                progress: nil,
                deviation: nil,
                arrival: nil,
                isEstimated: true,
                compass: last.raw.compass,
                horizontalAccuracy: last.raw.accuracy,
                gpsQuality: .estimated
            )
        }
        refreshGPSQuality(now: now)
        if mode == .transit, var tTracker = transitTracker {
            transitProgress = tTracker.evaluate(
                at: now, location: frame?.position, accuracy: frame?.horizontalAccuracy,
                fixAge: lastFixTime.map { max(0, now.timeIntervalSince($0)) }
            )
            transitTracker = tTracker
        }
        if let offer, !offer.isFresh(at: now, current: latestReliable(now: now)?.raw.point) { self.offer = nil }
    }

    private func prepare(mode: RouteMode, guided: Bool, simulated: Bool) {
        stopServices()
        self.mode = mode
        self.guided = guided
        self.simulated = simulated
        self.state = .preparing
        message = nil
        progress = nil
        frame = nil
        geometry = nil
        pendingRoute = nil
        targets = []
        offer = nil
        startedAt = Date()
        lastFixTime = nil
        etaSourceTime = nil
        originalDestination = nil
        waypointReached = nil
        parkingResults = []
        parkingRequested = false
        needsRefresh = false
        holdsForWaypoint = false
        recoveredStop = nil
        staysOverrideAuto = false
        resetDepartureMonitor()
        currentInsertionOffer = nil
        deviationActive = false
        automaticBlocked = false
        blockOrigin = nil
        consecutiveReroutes = 0
        recentAutomatic = []
        voicePaused = false
        gpsQuality = .unavailable
        rerouteAttempts = 0
        rerouteSuccesses = 0
        rerouteFailures = 0
        staleRouteResponses = 0
        lastRerouteLatency = nil
        averageRerouteLatency = nil
        lastRerouteReason = "none"
        lastRerouteOutcome = "none"
        activeRequestPurpose = nil
        rerouteStartedAt = nil
        rerouteLatencies = []
        startupFilter = NavigationLocationFilter()
        tracker = NavigationTracker(mode: mode, simulated: simulated)
        gate = NavigationRequestGate()
        editGate = NavigationRequestGate()
        cues = NavigationCuePolicy()
        nextAlternative = Date().addingTimeInterval(max(90, settings.value.alternativeInterval))
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                self?.tick()
            }
        }
    }

    private func startup(_ input: NavigationFix, now: Date) {
        guard let reading = startupFilter.accept(input, now: now, profile: NavigationProfile(mode: mode),
                                                 simulation: false),
              reading.raw.accuracy <= NavigationProfile(mode: mode).eventAccuracy else { return }
        lastFixTime = input.time
        frame = NavigationUpdate(position: reading.point, raw: input.point, filtered: reading.point, heading: input.course ?? 0,
                                 speed: reading.speed, progress: nil, deviation: nil, arrival: nil)
        guard routeTask == nil, state != .startMismatch else { return }
        guard let pendingRoute else {
            if !targets.isEmpty { replanFromHere() }
            return
        }
        let close = pendingRoute.waypoints.first?.point.map { $0.distance(to: input.point) <= (mode == .walking ? 45 : 85) }
        let timely = now.timeIntervalSince(pendingRoute.calculatedAt) < 900 &&
            (pendingRoute.schedule.date.map { abs(now.timeIntervalSince($0)) < 180 } ?? true)
        if close == true && timely {
            install(pendingRoute.alternative, targets: targets, with: input)
        } else {
            state = .startMismatch
            needsRefresh = true
        }
    }

    private func install(_ route: RouteAlternative, targets: [RouteWaypoint], with seed: NavigationFix?,
                         purpose: Purpose? = nil, skipping skipped: RouteWaypoint? = nil) {
        guard let index = RouteGeometryIndex(route), index.legs.count == targets.count else {
            message = .rerouteFailed
            if purpose?.isItineraryEdit != true {
                state = geometry == nil ? .startMismatch : .navigating
            }
            log.note(state: state, progress: progress, event: "invalidRouteGeometry")
            return
        }
        let priorState = state
        let pausedEdit = purpose?.isItineraryEdit == true && priorState == .paused
        let stationaryStop = purpose?.isItineraryEdit == true ? arrivedTarget : nil
        if case let .park(original)? = purpose {
            parkingTask?.cancel()
            originalDestination = original
            parkingResults = []
            parkingRequested = true
        } else if destination?.id != targets.last?.id {
            parkingTask?.cancel()
            originalDestination = nil
            parkingResults = []
            parkingRequested = false
        }
        if let skipped, !skippedTargets.contains(where: { $0.id == skipped.id }) {
            skippedTargets.append(skipped)
        }
        insertionGeneration = UUID()
        currentInsertionOffer = nil
        cancelRemainingOptimization()
        geometry = index
        activeRoute = route
        activeProvider = route.providerMetadata.provider
        self.targets = targets
        tracker = NavigationTracker(mode: mode, index: index, targets: targets, simulated: simulated)
        if mode == .transit && !route.transitLegs.isEmpty {
            var tTracker = TransitNavigationTracker(legs: route.transitLegs)
            transitProgress = tTracker.evaluate(at: Date(), location: seed?.point,
                                                accuracy: seed?.accuracy, fixAge: 0)
            transitTracker = tTracker
            startTransitLiveRefresh()
        } else {
            stopTransitLiveRefresh()
            transitTracker = nil
            transitProgress = nil
        }
        routeID = route.id
        progress = nil
        frame = nil
        pendingRoute = nil
        lastTripOffset = nil
        etaSourceTime = Date()
        offer = nil
        needsRefresh = false
        holdsForWaypoint = false
        recoveredStop = stationaryStop
        deviationActive = false
        waypointReached = stationaryStop?.title
        message = nil
        cues = NavigationCuePolicy()
        along.reset()
        voice.stop()
        state = pausedEdit ? .paused : stationaryStop != nil ? .stoppedAtWaypoint
            : simulated ? .simulation : .navigating
        if let seed, let update = tracker.receive(seed, now: Date(), allowArrival: stationaryStop == nil && !pausedEdit) {
            if let updated = update.progress { trackProgressDistance(updated) }
            progress = update.progress
            frame = update
        }
        if let seed {
            lastFixTime = seed.time
            gpsQuality = NavigationGPSQuality.evaluate(
                accuracy: seed.accuracy,
                fixAge: max(0, Date().timeIntervalSince(seed.time)),
                approximate: location.approximate,
                estimated: false,
                profile: NavigationProfile(mode: mode)
            )
        }
        syncActivityState(at: Date())
        persist(force: true)
    }

    private func syncActivityState(at now: Date) {
        guard guided, let progress else {
            activityState = nil
            return
        }
        activityState = NavigationActivityState(
            routeID: routeID,
            mode: mode,
            state: state,
            maneuverKind: progress.current?.kind ?? .unknown,
            instruction: progress.current?.presentationInstruction ?? "",
            roadName: progress.current?.roadName,
            maneuverDistanceMeters: progress.maneuverDistance,
            remainingDistanceMeters: progress.remainingDistance,
            remainingTimeSeconds: progress.remainingTime,
            eta: progress.eta,
            provider: activeProvider,
            offRouteState: progress.offRouteState,
            isReliable: progress.reliable,
            updatedAt: now
        )
    }

    private func accessChanged() {
        guard visible, !simulated else { return }
        if location.denied {
            road.stop()
            state = .gpsUnavailable
            message = .permission
            gpsQuality = .unavailable
        } else if location.approximate {
            road.stop()
            message = .approximate
            gpsQuality = .approximate
        }
    }

    private func refreshGPSQuality(now: Date) {
        guard visible else { gpsQuality = .unavailable; return }
        if simulated { gpsQuality = .reliable; return }
        if location.denied { gpsQuality = .unavailable; return }
        if location.approximate { gpsQuality = .approximate; return }
        if let frame, frame.isEstimated { gpsQuality = .estimated; return }
        let profile = NavigationProfile(mode: mode)
        if let lastFixTime, now.timeIntervalSince(lastFixTime) > profile.staleAfter {
            gpsQuality = .stale
            return
        }
        if let frame {
            gpsQuality = frame.gpsQuality
            return
        }
        gpsQuality = .unavailable
    }

    private func latestReliable(now: Date = Date()) -> FilteredNavigationFix? {
        guard let fix = geometry == nil && guided ? startupFilter.last : tracker.lastFix,
              !fix.raw.simulated,
              fix.raw.accuracy <= NavigationProfile(mode: mode).eventAccuracy,
              abs(now.timeIntervalSince(fix.raw.time)) <= 9 else { return nil }
        return fix
    }

    private func reach(_ arrival: NavigationUpdate.Arrival) {
        road.invalidateFix()
        switch arrival {
        case .destination:
            if let destination { recordCompletion(destination) }
            state = .arrived
            waypointReached = destination?.title
            location.stop()
            cancelRouteTask()
            parkingTask?.cancel()
            clockTask?.cancel()
            currentTripSummary = makeTripSummary(now: Date(), arrived: true)
            store.clear()
            recovery = nil
            speak(String(localized: "You have arrived."), replayable: false)
        case let .stop(index):
            if targets.indices.contains(index) { recordCompletion(targets[index]) }
            holdsForWaypoint = true
            state = .stoppedAtWaypoint
            waypointReached = targets.indices.contains(index) ? targets[index].title : nil
            cancelRouteTask()
            persist(force: true)
            speak(String(localized: "You reached a stop."), replayable: false)
            // Never advance instantly. When continueAtStops is on, continuation requires genuine
            // sustained departure evidence; an explicit Stay overrides it for this visit.
            departureStopPoint = targets.indices.contains(index) ? targets[index].point : nil
            resetDepartureMonitor()
        }
    }

    private func stepToNextLeg(automatic: Bool = false) {
        guard tracker.advance() else { return }
        if routeEditPending { cancelRouteTask() }
        cancelRemainingOptimization()
        holdsForWaypoint = false
        stayedAtWaypoint = false
        staysOverrideAuto = false
        recoveredStop = nil
        resetDepartureMonitor()
        progress = nil
        offer = nil
        state = simulated ? .simulation : .navigating
        if !automatic { waypointReached = nil }
        persist(force: true)
    }

    private func trackProgressDistance(_ progress: NavigationProgress) {
        if let lastTripOffset {
            let delta = progress.offset - lastTripOffset
            // A reroute resets the offset; never add a negative or implausibly large jump.
            if delta > 0, delta < 500 {
                observedTripDistance += delta
            }
        }
        lastTripOffset = progress.offset
    }

    private func makeTripSummary(now: Date, arrived: Bool) -> TripSummary? {
        guard guided, let startedAt = tripStartedAt else { return nil }
        let duration = max(1, now.timeIntervalSince(startedAt))
        let completed = completedTargets.map(\.title)
        let skipped = skippedTargets.map(\.title)
        let plannedDistance = activeRoute?.distance ?? geometry?.length ?? 0
        let destinationTitle = targets.last?.title ?? originalDestination?.title
        let average = observedTripDistance > 20 ? observedTripDistance / duration : nil
        let plannedVisit = completedTargets
            .filter { $0.id != destination?.id }
            .reduce(0) { $0 + $1.plannedVisit }
        return TripSummary(
            id: UUID(),
            startedAt: startedAt,
            finishedAt: now,
            plannedArrival: activeRoute?.arrival,
            plannedDistance: plannedDistance,
            observedDistance: observedTripDistance,
            plannedVisitSeconds: plannedVisit > 0 ? plannedVisit : nil,
            completedStops: completed,
            skippedStops: skipped,
            averageSpeedMetersPerSecond: average,
            modeTitle: mode.title,
            destinationTitle: destinationTitle
        )
    }

    private func persist(force: Bool, now: Date = Date()) {
        let stationaryRecord = (state == .paused && stayedAtWaypoint) ||
            (recoveredStop != nil && (state == .stoppedAtWaypoint || state == .paused))
        guard guided, !simulated, geometry != nil || stationaryRecord, state != .arrived,
              force || now.timeIntervalSince(lastPersist) >= 60 else { return }
        let signpostID = NovaSignposts.navigation.makeSignpostID()
        let interval = NovaSignposts.navigation.beginInterval("RecoveryPersist", id: signpostID)
        defer { NovaSignposts.navigation.endInterval("RecoveryPersist", interval) }
        lastPersist = now
        let arrived = recoveredStop ?? (holdsForWaypoint ? arrivedTarget : nil)
        let result = store.store(remainingTargets, arrived: arrived, completed: completedTargets,
                                 skipped: skippedTargets, mode: mode, preferences: preferences,
                                 lifecycle: recoveryLifecycle, tripStartedAt: tripStartedAt,
                                 observedDistance: observedTripDistance,
                                 originalDestination: originalDestination, now: now)
        recoveryWarning = warning(for: result)
        log.recordRecoveryWrite(result)
        recovery = store.read(now: now)
        recoveryNote = store.note(now: now)
    }

    private var recoveryLifecycle: NavigationRecoveryLifecycle {
        if state == .arrived { return .completed }
        if stayedAtWaypoint { return .stayingAtStop }
        if holdsForWaypoint || state == .stoppedAtWaypoint || recoveredStop != nil { return .arrivedAtStop }
        if state == .paused { return .paused }
        if state == .preparing || state == .recalculating || state == .startMismatch ||
            state == .gpsUnavailable { return .preparing }
        return .navigating
    }

    private func warning(for result: NavigationRecoveryWriteResult) -> String? {
        switch result {
        case let .saved(isReviewOnly):
            return isReviewOnly
                ? String(localized: "Some stops could not be fully saved. Review them before continuing.")
                : nil
        case let .preservedPrevious(titles):
            let list = titles.joined(separator: ", ")
            return String(localized: "A newer itinerary revision was not saved because these stops could not be stored: \(list). The previous valid recovery was preserved.")
        case .unsupportedMode:
            return String(localized: "Navigation recovery is unavailable for this transport mode.")
        case .futureSchemaProtected, .invalid:
            return String(localized: "Recovery could not be saved. The previous valid record was preserved.")
        }
    }

    private func speak(_ text: String, replayable: Bool = true) {
        if replayable, let current = progress?.current, let distance = progress?.maneuverDistance,
           state == .navigating || state == .simulation {
            lastManeuverCue = (text, routeID, current.id, distance, Date())
        }
        if !simulated {
            voice.speak(text, settings: settings.value, paused: voicePaused,
                        replayable: replayable)
        }
    }

    /// Q9 validation: only the interrupted maneuver cue, only for the same route and maneuver, only
    /// inside its cue window, only while guidance is running and voice is permitted.
    private func replayInterruptedCue(_ text: String, priority: NavigationVoice.SpeechPriority) {
        guard !simulated, !voicePaused, settings.value.voice != .muted,
              state == .navigating || state == .simulation,
              let cue = lastManeuverCue, cue.text == text, cue.routeID == routeID,
              Date().timeIntervalSince(cue.at) <= 30,
              let current = progress?.current, current.id == cue.maneuverID,
              let distance = progress?.maneuverDistance, distance >= 2,
              distance <= max(650, cue.distance + 150) else { return }
        voice.speak(text, settings: settings.value, paused: false, priority: priority,
                    replayable: true)
    }

    private func targetIdentity(_ targets: [RouteWaypoint]) -> [UUID] {
        targets.map(\.id)
    }

    private func recordCompletion(_ waypoint: RouteWaypoint) {
        guard !completedTargets.contains(where: { $0.id == waypoint.id }) else { return }
        completedTargets.append(waypoint)
    }

    private func resetDepartureMonitor() {
        departureFixCount = 0
        departureFirstFix = nil
        departureLastFix = nil
        departureLastPoint = nil
    }

    /// Genuine departure evidence, not a timer. Six distinct reliable fixes over at least ten
    /// seconds, above the mode speed threshold and outside the stop radius. Drift inside the radius
    /// never resumes guidance.
    private func evaluateDeparture(_ input: NavigationFix, now: Date) {
        guard settings.value.continueAtStops, !staysOverrideAuto,
              state == .stoppedAtWaypoint, holdsForWaypoint, recoveredStop == nil,
              let stop = departureStopPoint,
              input.accuracy >= 0, input.accuracy <= 20 else {
            resetDepartureMonitor()
            return
        }
        let threshold: Double = mode == .walking ? 0.8 : mode == .cycling ? 1.5 : 2.3
        let radius: Double = mode == .walking ? 15 : 25
        // Core Location can report a negative speed. Fall back to displacement over the real
        // elapsed time rather than inventing movement.
        let reported = input.speed.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil }
        let implied: Double? = {
            guard let lastPoint = departureLastPoint, let lastTime = departureLastFix,
                  input.time > lastTime else { return nil }
            let elapsed = input.time.timeIntervalSince(lastTime)
            guard elapsed > 0 else { return nil }
            return lastPoint.distance(to: input.point) / elapsed
        }()
        guard max(reported ?? 0, implied ?? 0) >= threshold,
              stop.distance(to: input.point) > radius else {
            resetDepartureMonitor()
            return
        }
        if let last = departureLastFix, input.time <= last { return }
        if departureFirstFix == nil { departureFirstFix = input.time }
        departureLastFix = input.time
        departureLastPoint = input.point
        departureFixCount += 1
        guard departureFixCount >= 6, let first = departureFirstFix,
              input.time.timeIntervalSince(first) >= 10 else { return }
        resetDepartureMonitor()
        log.note(state: state, progress: progress, event: "autoContinueAfterDeparture")
        stepToNextLeg(automatic: true)
    }

    private func cancelRouteTask() {
        if let activeRequestPurpose, activeRequestPurpose.isReroute {
            lastRerouteOutcome = "cancelled"
            log.recordRerouteCancellation()
        }
        generation = UUID()
        routeTask?.cancel()
        routeTask = nil
        activeRequestPurpose = nil
        routeEditPending = false
        rerouteStartedAt = nil
    }

    private func recordRerouteOutcome(_ outcome: String, latency: TimeInterval?) {
        lastRerouteOutcome = outcome
        guard let latency, latency.isFinite, latency >= 0 else { return }
        lastRerouteLatency = latency
        rerouteLatencies.append(latency)
        if rerouteLatencies.count > 20 { rerouteLatencies.removeFirst(rerouteLatencies.count - 20) }
        averageRerouteLatency = rerouteLatencies.reduce(0, +) / Double(rerouteLatencies.count)
    }

    private func stopServices() {
        road.stop()
        clearRadarDelivery()
        cancelRouteTask()
        clockTask?.cancel()
        parkingTask?.cancel()
        recoveryTask?.cancel()
        stopTransitLiveRefresh()
        clockTask = nil
        parkingTask = nil
        recoveryTask = nil
        location.stop()
        voice.stop()
    }

    /// Bounded foreground active-trip refresh keyed by service `tripID` (TRANSIT-002).
    /// Runs only in foreground for non-simulated transit sessions; never auto-confirms boarding.
    private func startTransitLiveRefresh() {
        stopTransitLiveRefresh()
        guard active, visible, mode == .transit, !simulated else { return }
        let expectedRouteID = routeID
        let service = transitLiveService
        transitRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
                guard let self, !Task.isCancelled,
                      self.active, self.visible, self.mode == .transit,
                      self.routeID == expectedRouteID, !self.offline(),
                      let tripID = self.transitProgress?.activeLeg.tripID, !tripID.isEmpty else {
                    continue
                }
                let language = (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("cs") ? "cs" : "en"
                guard let details = try? await service.trip(id: tripID, language: language),
                      let segment = details.segments.first(where: { $0.tripID == tripID }) ?? details.segments.first,
                      !Task.isCancelled, self.routeID == expectedRouteID else {
                    continue
                }
                let boardingCall = segment.calls.first
                let alightCall = segment.calls.last
                let update = TransitLiveUpdate(
                    tripID: tripID,
                    departure: boardingCall?.updatedDeparture ?? boardingCall?.scheduledDeparture,
                    arrival: alightCall?.updatedArrival ?? alightCall?.scheduledArrival,
                    boardingPlatform: boardingCall?.platform,
                    cancelled: segment.cancelled,
                    fetchedAt: details.fetchedAt
                )
                if self.transitTracker?.applyLiveUpdate(update) == true {
                    let now = Date()
                    let fixAge = self.lastFixTime.map { now.timeIntervalSince($0) }
                    self.transitProgress = self.transitTracker?.evaluate(
                        at: now,
                        location: self.frame?.position,
                        accuracy: self.frame?.horizontalAccuracy,
                        fixAge: fixAge
                    )
                }
            }
        }
    }

    private func stopTransitLiveRefresh() {
        transitRefreshTask?.cancel()
        transitRefreshTask = nil
    }
}

private extension NavigationSession {
    enum Purpose {
        case replace, edit, alternative, park(RouteWaypoint)

        var diagnosticReason: String {
            switch self {
            case .replace: "routeReplacement"
            case .edit: "waypointEdit"
            case .park: "parkingChange"
            case .alternative: "alternativeCheck"
            }
        }

        var isAlternative: Bool {
            if case .alternative = self { return true }
            return false
        }

        var isReroute: Bool {
            if case .replace = self { return true }
            return false
        }

        var isItineraryEdit: Bool {
            switch self {
            case .edit, .park: true
            case .replace, .alternative: false
            }
        }

        var retainsCurrentRouteOnFailure: Bool {
            switch self {
            case .edit, .park, .alternative: true
            case .replace: false
            }
        }
    }

    func requestRoute(to newTargets: [RouteWaypoint], purpose: Purpose, manual: Bool,
                      allowHardConflictOverride: Bool = false, skipping skipped: RouteWaypoint? = nil) {
        guard guided, !simulated, !newTargets.isEmpty, state != .arrived else { return }
        insertionGeneration = UUID()
        if !purpose.isAlternative {
            cancelRemainingOptimization()
        }
        let now = Date()
        if !manual && !purpose.isAlternative {
            recentAutomatic.removeAll { now.timeIntervalSince($0) > 180 }
            if recentAutomatic.count >= 3 {
                automaticBlocked = true
                blockOrigin = latestReliable(now: now)?.raw.point
                message = .throttled
                return
            }
        }
        if offline() {
            if manual || !purpose.isAlternative { message = .offline }
            if geometry == nil { state = .startMismatch }
            return
        }
        guard let reliableFix = latestReliable(now: now) else {
            if manual { message = .stale }
            return
        }
        let origin = reliableFix.raw.point

        if let existing = activeRequestPurpose {
            if purpose.isAlternative { return }
            // Essential reroutes take precedence over optional comparisons and itinerary edits.
            if existing.isAlternative || (existing.isItineraryEdit && purpose.isReroute) {
                cancelRouteTask()
            } else if !manual || (existing.isReroute && purpose.isItineraryEdit) ||
                        now < (purpose.isItineraryEdit ? editGate.earliest : gate.earliest) {
                if manual { message = .throttled }
                return
            } else {
                cancelRouteTask()
            }
        }
        if purpose.isAlternative {
            nextAlternative = now.addingTimeInterval(max(90, settings.value.alternativeInterval))
        } else {
            let started = purpose.isItineraryEdit ? editGate.begin(at: now) : gate.begin(at: now)
            guard started else {
                if manual { message = .throttled }
                return
            }
            if purpose.isReroute {
                rerouteAttempts += 1
                rerouteStartedAt = now
                lastRerouteReason = purpose.diagnosticReason
                lastRerouteOutcome = "pending"
                log.recordRerouteAttempt(reason: purpose.diagnosticReason)
                voice.stop()
                state = .recalculating
                needsRefresh = true
                speak(String(localized: "Recalculating route."), replayable: false)
                consecutiveReroutes += 1
            }
            log.note(state: state, progress: progress, event: purpose.diagnosticReason)
            message = nil
        }
        if !manual && !purpose.isAlternative { recentAutomatic.append(now) }

        guard let final = newTargets.last else { return }
        let draft = RouteDraft(start: .coordinate(origin), destination: final,
                               stops: Array(newTargets.dropLast()), mode: mode, preferences: preferences)
        let token = generation
        let acceptedTargets = remainingTargets
        let activeGeometry = geometry
        let activeOffset = geometryOffset
        let currentHeading = reliableFix.course
        activeRequestPurpose = purpose
        routeEditPending = purpose.isItineraryEdit
        routeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let plan = try await self.router.calculate(draft, now: now, heading: currentHeading)
                guard self.generation == token, !Task.isCancelled else {
                    if self.generation != token {
                        self.staleRouteResponses += 1
                        self.log.recordStaleRouteResponse()
                    }
                    return
                }
                self.routeTask = nil
                self.activeRequestPurpose = nil
                self.routeEditPending = false
                if purpose.isItineraryEdit {
                    self.editGate.completed(at: Date(), failure: false)
                } else if !purpose.isAlternative {
                    self.gate.completed(at: Date(), failure: false)
                }
                let latency = self.rerouteStartedAt.map { Date().timeIntervalSince($0) }
                self.rerouteStartedAt = nil
                guard self.remainingTargets == acceptedTargets else {
                    self.staleRouteResponses += 1
                    self.log.recordStaleRouteResponse()
                    if !purpose.isAlternative { self.routeFailed(.stale, purpose: purpose) }
                    return
                }
                let currentFix = self.latestReliable()?.raw

                if purpose.isAlternative, let activeGeometry {
                    guard let currentFix, currentFix.point.distance(to: origin) <= 140 else { return }
                    self.offer = NavigationAlternativeComparator.offer(
                        plan.alternatives, activeGeometry: activeGeometry, offset: activeOffset, targets: newTargets,
                        origin: origin, at: Date(), minimumSeconds: self.settings.value.fasterMinutes * 60
                    )
                } else if let selected = plan.selected {
                    // A replacement may start slightly behind us after a slow network response,
                    // but it must still pass close to the confirmed current position. This is the
                    // real connectivity test; elapsed-time drift alone rejects usable routes.
                    let connects = currentFix.flatMap { RouteSpatial.nearest(to: $0.point, on: selected)?.distance }
                    let corridor = max(90, (currentFix?.accuracy ?? 0) * 2.2)
                    let originDrift = currentFix.map { $0.point.distance(to: origin) } ?? .infinity
                    guard let connects, connects <= corridor, originDrift <= 1_500 else {
                        if purpose.isReroute {
                            self.rerouteFailures += 1
                            self.recordRerouteOutcome("staleReplacement", latency: latency)
                            self.log.recordRerouteFailure(outcome: "staleReplacement", latency: latency)
                        }
                        self.routeFailed(.stale, purpose: purpose)
                        return
                    }
                    // Validate the complete resulting schedule before a user-initiated itinerary
                    // edit replaces the accepted route. Essential safety rerouting is never blocked
                    // here; only explicit edits and parking continuations are validated.
                    if purpose.isItineraryEdit, !allowHardConflictOverride,
                       !self.hardConflicts(selected: selected, targets: newTargets).isEmpty {
                        self.log.note(state: self.state, progress: self.progress,
                                      event: "hardConstraintRejected")
                        self.routeFailed(.constraintConflict, purpose: purpose)
                        return
                    }
                    self.consecutiveReroutes = 0
                    self.automaticBlocked = false
                    if purpose.isReroute {
                        self.rerouteSuccesses += 1
                        self.recordRerouteOutcome("installed", latency: latency)
                        self.log.recordRerouteSuccess(latency: latency)
                    }
                    self.install(selected, targets: newTargets, with: currentFix, purpose: purpose, skipping: skipped)
                } else if !purpose.isAlternative {
                    self.routeFailed(purpose.isItineraryEdit ? .editFailed : .rerouteFailed, purpose: purpose)
                }
            } catch {
                guard self.generation == token, !Task.isCancelled else {
                    if self.generation != token {
                        self.staleRouteResponses += 1
                        self.log.recordStaleRouteResponse()
                    }
                    return
                }
                self.routeTask = nil
                self.activeRequestPurpose = nil
                self.routeEditPending = false
                let issue = (error as? RoutingIssue) ?? (error as? RouteFailure)?.issue
                if purpose.isItineraryEdit {
                    self.editGate.completed(at: Date(), failure: true, throttled: issue == .throttled)
                } else if !purpose.isAlternative {
                    self.gate.completed(at: Date(), failure: true, throttled: issue == .throttled)
                }
                let latency = self.rerouteStartedAt.map { Date().timeIntervalSince($0) }
                self.rerouteStartedAt = nil
                if purpose.isReroute {
                    self.rerouteFailures += 1
                    let outcome = issue == .throttled ? "throttled" : "failed"
                    self.recordRerouteOutcome(outcome, latency: latency)
                    self.log.recordRerouteFailure(outcome: outcome, latency: latency)
                }
                if self.consecutiveReroutes >= 3 && !purpose.retainsCurrentRouteOnFailure {
                    self.automaticBlocked = true
                    self.blockOrigin = origin
                }
                let problem: NavigationMessage = issue == .throttled ? .throttled
                    : issue == .offline ? .offline
                    : purpose.retainsCurrentRouteOnFailure ? .editFailed : .rerouteFailed
                if !purpose.isAlternative || manual { self.routeFailed(problem, purpose: purpose) }
            }
        }
    }

    func routeFailed(_ problem: NavigationMessage, purpose: Purpose) {
        message = problem
        log.note(state: state, progress: progress, event: "routeRequestFailed")
        guard !purpose.retainsCurrentRouteOnFailure else { return }
        if geometry == nil {
            state = .startMismatch
        } else {
            state = holdsForWaypoint ? .stoppedAtWaypoint : .navigating
        }
    }

    private func hardConflicts(selected: RouteAlternative,
                               targets: [RouteWaypoint]) -> [ItineraryConflict] {
        let durations = selected.legs.map(\.option.duration)
        guard durations.count == targets.count,
              let schedule = ActiveItineraryScheduleProjector.project(
                remaining: targets, legDurations: durations, departure: Date()
              ) else { return [] }
        return schedule.hardConflicts
    }

    func checkParking(_ progress: NavigationProgress) {
        guard resourceDecision?.allowsParkingDiscovery ?? true,
              mode == .driving, active, settings.value.parking, !parkingRequested,
              progress.remainingStops == 0, progress.remainingDistance <= 2_000, !offline(),
              let destination = targets.last, !destination.isParking, let point = destination.point
        else { return }
        parkingRequested = true
        parkingTask = Task { [weak self] in
            guard let self else { return }
            // Apple POIs provide discovery. Photon/OSM results are kept as a separate source so an
            // Apple place is never fuzzy-matched to an OSM entity for fee/height/opening details.
            let apple = (try? await self.parkingProvider.nearby(.parking, center: point,
                                                                 radius: 1_500)) ?? []
            guard !Task.isCancelled else { return }
            let osm = (try? await self.osmParkingProvider.nearby(.parking, center: point,
                                                                  radius: 1_500)) ?? []
            guard !Task.isCancelled, self.targets.last?.id == destination.id,
                  self.state != .arrived else { return }
            let suggestions = (apple + osm).map {
                ParkingSuggestionBuilder.make(place: $0, destination: point,
                                               route: self.activeRoute)
            }
            self.parkingResults = ParkingSuggestionBuilder.rank(suggestions)
            if !self.parkingResults.isEmpty {
                self.log.note(state: self.state, progress: self.progress,
                              event: "parkingSuggestions")
            }
        }
    }
}

enum NavigationAlternativeComparator {
    static func offer(_ routes: [RouteAlternative], activeGeometry: RouteGeometryIndex, offset: Double,
                      targets: [RouteWaypoint], origin: GeoPoint, at date: Date,
                      minimumSeconds: Double) -> NavigationOffer? {
        let span = activeGeometry.length - offset
        guard span > 330 else { return nil }
        let samples = [0.19, 0.39, 0.61, 0.81].compactMap { activeGeometry.position(at: offset + $0 * span) }
        guard samples.count == 4 else { return nil }
        let ranked = routes.compactMap { route -> (route: RouteAlternative, score: Double)? in
            guard route.legs.count == targets.count else { return nil }
            let distances = samples.compactMap { RouteSpatial.nearest(to: $0, on: route)?.distance }
            guard distances.count == 4, distances.max() ?? .infinity <= 85 else { return nil }
            return (route, distances.reduce(0, +))
        }
        guard let reference = ranked.min(by: { $0.score < $1.score })?.route,
              let faster = routes.filter({ $0.id != reference.id && $0.legs.count == targets.count })
                .min(by: { $0.duration < $1.duration }),
              reference.duration - faster.duration >= max(120, minimumSeconds) else { return nil }
        return NavigationOffer(route: faster, targets: targets, origin: origin, secondsSaved: reference.duration - faster.duration,
                               distanceChange: faster.distance - reference.distance, madeAt: date)
    }
}
