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

@MainActor @Observable
final class RoutePlanningSession {
    @ObservationIgnored private let engine: RoutePlanningEngine
    @ObservationIgnored private var calculation: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var autoRecalculate = false
    @ObservationIgnored var currentPosition: () -> GeoPoint? = { nil }
    @ObservationIgnored var isOffline: () -> Bool = { false }

    let library: RouteLibrary
    private(set) var draft = RouteDraft()
    private(set) var state: RoutePlanningState = .editing
    private(set) var resolvedWaypoints: [RouteWaypoint] = []
    private(set) var camera: RouteCameraRequest?
    private(set) var fitsOverview = false

    init(engine: RoutePlanningEngine, library: RouteLibrary) {
        self.engine = engine
        self.library = library
    }

    var selected: RouteAlternative? {
        if case let .ready(plan) = state { return plan.selected }
        return nil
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

    var usesCurrentPosition: Bool { draft.ordered.contains { $0.reference == .currentLocation } }

    func open(destination: RouteWaypoint? = nil) {
        stopWork()
        autoRecalculate = false
        draft = RouteDraft(start: Self.currentWaypoint(), destination: destination, preferences: library.preferences)
        resolvedWaypoints = []
        camera = nil
        fitsOverview = false
        state = .editing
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
        draft.stops.removeAll { $0.id == id }
        changed()
    }

    func moveStop(from: Int, to: Int) {
        draft.moveStop(from: from, to: to)
        changed()
    }

    func addAlongRoute(_ waypoint: RouteWaypoint, onLeg legIndex: Int) {
        draft.insert(waypoint, beforeStop: legIndex)
        changed()
    }

    func swapEndpoints() {
        let previous = draft.start
        draft.start = draft.destination
        draft.destination = previous
        draft.stops.reverse()
        changed()
    }

    func setMode(_ mode: RouteMode) {
        guard draft.mode != mode else { return }
        draft.mode = mode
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
        draft = newDraft
        resolvedWaypoints = []
        state = .editing
        start()
    }

    func start() {
        autoRecalculate = true
        schedule(delay: nil)
    }

    func locationBecameAvailable() {
        if state == .waitingForLocation { start() }
    }

    func cancel() {
        stopWork()
        autoRecalculate = false
        camera = nil
        fitsOverview = false
        state = .cancelled
    }

    func close() {
        cancel()
        draft = RouteDraft()
        resolvedWaypoints = []
    }

    func select(_ id: RouteAlternative.ID) {
        guard case var .ready(plan) = state, plan.selectedID != id else { return }
        plan.select(id)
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

    private func changed() {
        if autoRecalculate {
            schedule(delay: .milliseconds(450))
        } else {
            stopWork()
            resolvedWaypoints = []
            state = .editing
        }
    }

    private func schedule(delay: Duration?) {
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
