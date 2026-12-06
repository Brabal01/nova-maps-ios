import Foundation
import Observation

enum WaypointTarget: Hashable {
    case start, destination, stop(UUID), newStop
}

struct RouteCameraRequest {
    let id = UUID()
    let points: [GeoPoint]
    var maneuver = false
}

struct OptimizationPreview: Equatable, Identifiable {
    let originalDraft: RouteDraft
    let candidateDraft: RouteDraft
    let originalPlan: RoutePlan
    let candidatePlan: RoutePlan
    let result: ItineraryOptimizationResult
    let originalSchedule: ItinerarySchedule?
    let suggestedSchedule: ItinerarySchedule?
    let matrixProvider: RoutingProviderKind
    let routeProvider: RoutingProviderKind
    let matrixIsStatic: Bool

    var id: UUID { candidatePlan.selectedID }
}

enum RouteOptimizationState: Equatable {
    case idle
    case consentRequired(RoutingProviderKind)
    case loading
    case preview(OptimizationPreview)
    case noImprovement
    case failed(ItineraryOptimizationError)
}

@MainActor @Observable
final class RoutePlanningSession {
    @ObservationIgnored private let engine: RoutePlanningEngine
    @ObservationIgnored private let draftStore: RouteDraftRecoveryStore
    @ObservationIgnored private var calculation: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var autoRecalculate = false
    @ObservationIgnored private var optimizationTask: Task<Void, Never>?
    @ObservationIgnored private var optimizationGeneration = UUID()
    @ObservationIgnored private var undoStack: [RouteDraft] = []
    @ObservationIgnored var currentPosition: () -> GeoPoint? = { nil }
    @ObservationIgnored var isOffline: () -> Bool = { false }

    let library: RouteLibrary
    private(set) var draft = RouteDraft()
    private(set) var state: RoutePlanningState = .editing
    private(set) var resolvedWaypoints: [RouteWaypoint] = []
    private(set) var camera: RouteCameraRequest?
    private(set) var fitsOverview = false
    private(set) var optimizationState: RouteOptimizationState = .idle
    private(set) var canUndo = false
    private(set) var lastAcceptedPlan: RoutePlan?
    private(set) var recoverableDraft: RouteDraftSnapshot?

    private static let maximumUndoDepth = 20

    init(engine: RoutePlanningEngine, library: RouteLibrary,
         defaults: UserDefaults = .standard) {
        self.engine = engine
        self.library = library
        self.draftStore = RouteDraftRecoveryStore(defaults: defaults)
    }

    var selected: RouteAlternative? {
        if case let .ready(plan) = state { return plan.selected }
        return nil
    }

    /// Last successfully validated route. Used only to keep the map useful while a replacement is
    /// being calculated; it never enables starting an obsolete navigation session.
    var displayedAlternative: RouteAlternative? {
        selected ?? lastAcceptedPlan?.selected
    }

    var displayedAlternatives: [RouteAlternative] {
        let current = alternatives
        return current.isEmpty ? (lastAcceptedPlan?.alternatives ?? []) : current
    }

    var isDisplayingStaleRoute: Bool {
        selected == nil && lastAcceptedPlan != nil
    }

    var alternatives: [RouteAlternative] {
        if case let .ready(plan) = state { return plan.alternatives }
        return []
    }

    var showsLimitedAlternatives: Bool {
        if case let .ready(plan) = state { return plan.alternativeSearchLimited }
        return false
    }

    var partialLegs: [RouteLeg] {
        if case let .partial(failure) = state { return failure.completedLegs }
        return []
    }

    var itinerarySchedule: ItinerarySchedule? {
        if case let .ready(plan) = state { return plan.itinerarySchedule }
        return nil
    }

    var usesCurrentPosition: Bool { draft.ordered.contains { $0.reference == .currentLocation } }

    func open(destination: RouteWaypoint? = nil) {
        stopWork()
        cancelOptimization()
        undoStack.removeAll()
        canUndo = false
        autoRecalculate = false
        lastAcceptedPlan = nil
        recoverableDraft = draftStore.read()
        draft = RouteDraft(start: Self.currentWaypoint(), destination: destination, preferences: library.preferences)
        resolvedWaypoints = []
        camera = nil
        fitsOverview = false
        state = .editing
    }

    func restoreRecoverableDraft() {
        guard let snapshot = recoverableDraft else { return }
        var restored = snapshot.draft
        if let position = currentPosition(), restored.start?.reference == .currentLocation {
            restored.start?.point = position
        }
        draft = restored
        resolvedWaypoints = draft.ordered
        state = .editing
        autoRecalculate = false
        recoverableDraft = nil
    }

    func discardRecoverableDraft() {
        recoverableDraft = nil
        draftStore.clear()
    }

    func waypoint(for target: WaypointTarget) -> RouteWaypoint? {
        switch target {
        case .start: draft.start
        case .destination: draft.destination
        case let .stop(id): draft.stops.first { $0.id == id }
        case .newStop: nil
        }
    }

    func setWaypoint(_ waypoint: RouteWaypoint, target: WaypointTarget) {
        pushUndo(draft)
        switch target {
        case .start: draft.start = waypoint
        case .destination: draft.destination = waypoint
        case let .stop(id):
            guard let index = draft.stops.firstIndex(where: { $0.id == id }) else { return }
            draft.stops[index] = waypoint
        case .newStop:
            draft.insert(waypoint, beforeStop: draft.stops.count)
        }
        changed()
    }

    func useCurrentPosition(for target: WaypointTarget) {
        setWaypoint(Self.currentWaypoint(), target: target)
    }

    func removeStop(_ id: UUID) {
        guard draft.stops.contains(where: { $0.id == id }) else { return }
        pushUndo(draft)
        draft.stops.removeAll { $0.id == id }
        changed()
    }

    func moveStop(from: Int, to: Int) {
        var next = draft
        next.moveStop(from: from, to: to)
        guard next != draft else { return }
        pushUndo(draft)
        draft = next
        changed()
    }

    @discardableResult
    func moveWaypoint(id: UUID, to index: Int) -> Bool {
        var next = draft
        guard next.moveWaypoint(id: id, to: index), next != draft else { return false }
        pushUndo(draft)
        draft = next
        changed()
        return true
    }

    @discardableResult
    func setAsOrigin(_ id: UUID) -> Bool {
        var next = draft
        guard next.setAsOrigin(id), next != draft else { return false }
        pushUndo(draft)
        draft = next
        changed()
        return true
    }

    @discardableResult
    func setAsDestination(_ id: UUID) -> Bool {
        var next = draft
        guard next.setAsDestination(id), next != draft else { return false }
        pushUndo(draft)
        draft = next
        changed()
        return true
    }

    func reverseItinerary() {
        var next = draft
        next.reverseItinerary()
        guard next != draft else { return }
        pushUndo(draft)
        draft = next
        changed()
    }

    func toggleLock(_ id: UUID) {
        guard draft.ordered.contains(where: { $0.id == id }) else { return }
        pushUndo(draft)
        draft.toggleLock(id)
        cancelOptimization()
    }

    func setFixedEndpoints(origin: Bool, destination: Bool) {
        guard draft.fixOrigin != origin || draft.fixDestination != destination else { return }
        draft.fixOrigin = origin
        draft.fixDestination = destination
        cancelOptimization()
    }

    func updateWaypoint(_ waypoint: RouteWaypoint) {
        guard let existing = draft.ordered.first(where: { $0.id == waypoint.id }),
              existing != waypoint else { return }
        pushUndo(draft)
        draft.updateWaypoint(waypoint)
        changed()
    }

    func setVisitDuration(_ seconds: TimeInterval?, for id: UUID) {
        guard var waypoint = draft.ordered.first(where: { $0.id == id }) else { return }
        let clamped: TimeInterval? = seconds.map { max(0, min(86_400, $0)) }
        guard waypoint.plannedVisitSeconds != clamped else { return }
        waypoint.plannedVisitSeconds = clamped
        updateWaypoint(waypoint)
    }

    func setTimeWindow(_ window: WaypointTimeWindow?, for id: UUID) {
        guard var waypoint = draft.ordered.first(where: { $0.id == id }) else { return }
        guard waypoint.timeWindow != window else { return }
        waypoint.timeWindow = window
        updateWaypoint(waypoint)
    }

    func setNotes(_ notes: String?, for id: UUID) {
        guard var waypoint = draft.ordered.first(where: { $0.id == id }) else { return }
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = (trimmed?.isEmpty ?? true) ? nil : String(trimmed!.prefix(500))
        guard waypoint.notes != value else { return }
        waypoint.notes = value
        updateWaypoint(waypoint)
    }

    func setOpeningHoursRequirement(_ requirement: OpeningHoursRequirement, for id: UUID) {
        guard var waypoint = draft.ordered.first(where: { $0.id == id }) else { return }
        guard waypoint.openingHoursRequirement != requirement else { return }
        waypoint.openingHoursRequirement = requirement
        updateWaypoint(waypoint)
    }

    /// Batch update from the waypoint detail editor so one confirmed edit produces one undo entry
    /// and one route recalculation.
    func updateWaypointDetails(id: UUID, visitSeconds: TimeInterval?, timeWindow: WaypointTimeWindow?,
                               notes: String?, locked: Bool,
                               openingHoursRequirement: OpeningHoursRequirement) {
        guard var waypoint = draft.ordered.first(where: { $0.id == id }) else { return }
        let clampedVisit = visitSeconds.map { max(0, min(86_400, $0)) }
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        waypoint.plannedVisitSeconds = clampedVisit
        waypoint.timeWindow = timeWindow
        waypoint.notes = (trimmed?.isEmpty ?? true) ? nil : String(trimmed!.prefix(500))
        waypoint.isLocked = locked
        waypoint.openingHoursRequirement = openingHoursRequirement
        updateWaypoint(waypoint)
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        draft = previous
        canUndo = !undoStack.isEmpty
        changed()
    }

    private func pushUndo(_ value: RouteDraft) {
        undoStack.append(value)
        if undoStack.count > Self.maximumUndoDepth { undoStack.removeFirst() }
        canUndo = true
    }

    func addAlongRoute(_ waypoint: RouteWaypoint, onLeg legIndex: Int) {
        pushUndo(draft)
        draft.insert(waypoint, beforeStop: legIndex)
        changed()
    }

    func swapEndpoints() {
        guard draft.start != nil, draft.destination != nil else { return }
        pushUndo(draft)
        let previous = draft.start
        draft.start = draft.destination
        draft.destination = previous
        draft.stops.reverse()
        changed()
    }

    func setMode(_ mode: RouteMode) {
        guard draft.mode != mode else { return }
        stopWork()
        cancelOptimization()
        draft.mode = mode
        // Switching transport mode must immediately invalidate any previously accepted route
        // so Start and displayed alternatives never belong to a different mode.
        lastAcceptedPlan = nil
        state = .editing
        if draft.start != nil && draft.destination != nil && autoRecalculate {
            schedule(delay: nil)
        } else {
            changed()
        }
    }

    func setSchedule(_ schedule: RouteSchedule) {
        guard draft.schedule != schedule else { return }
        draft.schedule = schedule
        changed()
    }

    func setPreferences(_ preferences: RoutePreferences) {
        guard self.draft.preferences != preferences else { return }
        library.preferences = preferences
        draft.preferences = preferences
        changed()
    }

    func replaceDraft(_ newDraft: RouteDraft) {
        stopWork()
        cancelOptimization()
        undoStack.removeAll()
        canUndo = false
        draft = newDraft
        resolvedWaypoints = []
        lastAcceptedPlan = nil
        state = .editing
        start()
    }

    func start() {
        cancelOptimization()
        autoRecalculate = true
        schedule(delay: nil)
    }

    func locationBecameAvailable() {
        if state == .waitingForLocation { start() }
    }

    func cancel() {
        stopWork()
        cancelOptimization()
        autoRecalculate = false
        camera = nil
        fitsOverview = false
        state = .cancelled
    }

    func close() {
        cancel()
        undoStack.removeAll()
        canUndo = false
        draft = RouteDraft()
        resolvedWaypoints = []
        lastAcceptedPlan = nil
    }

    func select(_ id: RouteAlternative.ID) {
        guard case var .ready(plan) = state, plan.selectedID != id else { return }
        plan.select(id)
        lastAcceptedPlan = plan
        state = .ready(plan)
    }

    func showOverview() {
        let geometry = selected?.legs.flatMap(\.option.geometry) ?? partialLegs.flatMap(\.option.geometry)
        let points = geometry + resolvedWaypoints.compactMap(\.point)
        if !points.isEmpty {
            fitsOverview = true
            camera = RouteCameraRequest(points: points)
        }
    }

    func showManeuver(_ step: RouteManeuver) {
        guard let point = step.geometry.first else { return }
        fitsOverview = false
        camera = RouteCameraRequest(points: [point], maneuver: true)
    }

    func manualMapMove() {
        fitsOverview = false
        camera = nil
    }

    // MARK: - Stop order optimization

    var canOptimize: Bool {
        draft.stops.count >= 2 && draft.start != nil && draft.destination != nil &&
            draft.mode != .transit && selected != nil
    }

    func requestOptimization() {
        guard canOptimize, let currentPlan = planSnapshot else { return }
        guard let startPoint = draft.start?.point, let destinationPoint = draft.destination?.point,
              startPoint.latitude.isFinite, startPoint.longitude.isFinite,
              destinationPoint.latitude.isFinite, destinationPoint.longitude.isFinite else {
            optimizationState = .failed(.missingLocation)
            return
        }

        let routeProvider = currentPlan.selected?.providerMetadata.provider
            ?? RoutingSettingsStore.preferredProvider()
        let matrixProvider: RoutingProviderKind
        switch routeProvider {
        case .osrm:
            matrixProvider = .osrm
        case .valhalla, .automatic:
            matrixProvider = .valhalla
        case .apple:
            guard OptimizationSettings.crossProviderConsent() else {
                optimizationState = .consentRequired(.apple)
                return
            }
            matrixProvider = .valhalla
        case .transitous:
            optimizationState = .failed(.unsupportedProvider)
            return
        }

        var resolved = draft
        if let start = draft.start { resolved.start = resolveLocation(in: start) }
        if let destination = draft.destination { resolved.destination = resolveLocation(in: destination) }
        resolved.stops = draft.stops.map(resolveLocation)
        let points = resolved.ordered.compactMap(\.point)
        guard points.count == resolved.ordered.count else {
            optimizationState = .failed(.missingLocation)
            return
        }
        guard points.count >= 3 else { return }
        guard points.count <= RouteDraft.maximumPositions else {
            optimizationState = .failed(.tooManyLocations)
            return
        }
        guard points.allSatisfy({ $0.latitude.isFinite && $0.longitude.isFinite }) else {
            optimizationState = .failed(.missingLocation)
            return
        }

        optimizationTask?.cancel()
        let token = UUID()
        optimizationGeneration = token
        optimizationState = .loading
        let provider: any TravelTimeMatrixProviding
        switch matrixProvider {
        case .osrm:
            provider = OSRMMatrixProvider()
        default:
            provider = ValhallaMatrixProvider()
        }
        let mode = resolved.mode
        let preferences = resolved.preferences
        let now = Date()
        let scheduleSnapshot = resolved
        optimizationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let matrix = try await provider.matrix(for: points, mode: mode, preferences: preferences)
                try Task.checkCancellation()
                let result = try ItineraryOptimizer.optimize(draft: scheduleSnapshot, matrix: matrix, now: now)
                guard self.optimizationGeneration == token, !Task.isCancelled else { return }
                guard result.isMeaningful, result.hardConstraintsSatisfied else {
                    self.optimizationState = .noImprovement
                    return
                }
                guard let candidate = scheduleSnapshot.reordered(ids: result.order) else {
                    self.optimizationState = .failed(.invalidMatrix)
                    return
                }
                let candidatePlan = try await self.engine.calculate(candidate)
                guard self.optimizationGeneration == token, !Task.isCancelled else { return }
                if let schedule = candidatePlan.itinerarySchedule, schedule.hasHardConflicts {
                    self.optimizationState = .failed(.noFeasibleOrder)
                    return
                }
                let originalSchedule = currentPlan.itinerarySchedule
                    ?? ItineraryScheduler.schedule(draft: scheduleSnapshot,
                                                    legs: currentPlan.selected?.legs ?? [],
                                                    now: currentPlan.calculatedAt)
                let preview = OptimizationPreview(
                    originalDraft: scheduleSnapshot,
                    candidateDraft: candidate,
                    originalPlan: currentPlan,
                    candidatePlan: candidatePlan,
                    result: result,
                    originalSchedule: originalSchedule,
                    suggestedSchedule: candidatePlan.itinerarySchedule,
                    matrixProvider: matrixProvider,
                    routeProvider: candidatePlan.selected?.providerMetadata.provider ?? routeProvider,
                    matrixIsStatic: matrix.isStaticEstimate
                )
                self.optimizationState = .preview(preview)
            } catch is CancellationError {
                // A newer edit or cancellation owns the state.
            } catch let failure as RouteFailure {
                guard self.optimizationGeneration == token else { return }
                _ = failure
                self.optimizationState = .failed(.routeValidationFailed)
            } catch let error as ItineraryOptimizationError {
                guard self.optimizationGeneration == token else { return }
                self.optimizationState = .failed(error)
            } catch {
                guard self.optimizationGeneration == token else { return }
                self.optimizationState = .failed(.providerUnavailable)
            }
        }
    }

    func allowCrossProviderOptimizationAndRetry() {
        OptimizationSettings.setCrossProviderConsent(true)
        requestOptimization()
    }

    func cancelOptimization() {
        optimizationTask?.cancel()
        optimizationTask = nil
        optimizationGeneration = UUID()
        optimizationState = .idle
    }

    func applyOptimization() {
        guard case let .preview(preview) = optimizationState else { return }
        guard draft.ordered.map(\.id) == preview.originalDraft.ordered.map(\.id) else {
            cancelOptimization()
            return
        }
        pushUndo(draft)
        draft = preview.candidateDraft
        if let snapshot = RouteDraftSnapshot(draft) { draftStore.store(snapshot) }
        resolvedWaypoints = draft.ordered
        lastAcceptedPlan = preview.candidatePlan
        state = .ready(preview.candidatePlan)
        optimizationState = .idle
        autoRecalculate = true
        if let itinerary = RouteItinerary(draft: draft) {
            library.record(itinerary, now: Date())
        }
        showOverview()
    }

    private var planSnapshot: RoutePlan? {
        if case let .ready(plan) = state { return plan }
        return nil
    }

    private func changed() {
        cancelOptimization()
        if let snapshot = RouteDraftSnapshot(draft) {
            draftStore.store(snapshot)
        } else {
            draftStore.clear()
        }
        if autoRecalculate {
            schedule(delay: .milliseconds(450))
        } else {
            stopWork()
            resolvedWaypoints = []
            state = .editing
        }
    }

    private func schedule(delay: Duration?) {
        cancelOptimization()
        stopWork()
        resolvedWaypoints = []
        camera = nil
        fitsOverview = false
        guard draft.start != nil, draft.destination != nil else { state = .editing; return }
        let snapshot = draft
        let token = generation
        state = .loading
        calculation = Task { [weak self] in
            if let delay {
                do { try await Task.sleep(for: delay) } catch { return }
            }
            guard let self, self.generation == token, !Task.isCancelled else { return }
            await self.calculate(snapshot, token: token)
        }
    }

    private func calculate(_ snapshot: RouteDraft, token: UUID) async {
        CrashBreadcrumbs.mark("route.calculate.begin")
        if isOffline() { state = .failed(.offline); CrashBreadcrumbs.mark("route.calculate.offline"); return }
        var resolved = snapshot
        if let start = snapshot.start { resolved.start = resolveLocation(in: start) }
        if let destination = snapshot.destination { resolved.destination = resolveLocation(in: destination) }
        resolved.stops = snapshot.stops.map(resolveLocation)
        resolvedWaypoints = resolved.ordered
        if resolved.ordered.contains(where: { $0.reference == .currentLocation && $0.point == nil }) {
            state = .waitingForLocation
            CrashBreadcrumbs.mark("route.calculate.waitingForLocation")
            return
        }
        do {
            let plan = try await engine.calculate(resolved)
            guard generation == token, !Task.isCancelled else { return }
            lastAcceptedPlan = plan
            state = .ready(plan)
            CrashBreadcrumbs.mark("route.calculate.ready")
            if let itinerary = RouteItinerary(draft: snapshot) { library.record(itinerary, now: plan.calculatedAt) }
            showOverview()
        } catch {
            guard generation == token, !Task.isCancelled else { return }
            if let failure = error as? RouteFailure {
                state = failure.completedLegs.isEmpty ? .legFailed(failure) : .partial(failure)
                CrashBreadcrumbs.mark("route.calculate.partialFailure")
                if !failure.completedLegs.isEmpty { showOverview() }
            } else if error is CancellationError {
                state = .cancelled
                CrashBreadcrumbs.mark("route.calculate.cancelled")
            } else {
                state = .failed((error as? RoutingIssue) ?? .unavailable)
                CrashBreadcrumbs.mark("route.calculate.failed")
            }
        }
    }

    private func resolveLocation(in waypoint: RouteWaypoint) -> RouteWaypoint {
        guard waypoint.reference == .currentLocation else { return waypoint }
        var resolved = waypoint
        resolved.point = currentPosition()
        return resolved
    }

    private func stopWork() {
        generation = UUID()
        calculation?.cancel()
        calculation = nil
    }

    static func currentWaypoint() -> RouteWaypoint {
        RouteWaypoint(reference: .currentLocation, title: String(localized: "Current location"))
    }
}
