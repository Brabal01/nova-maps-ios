import Foundation

struct NavigationRecovery: Codable, Equatable {
    let waypoints: [RouteItinerary.Waypoint]
    /// Completed stops remain historical. They are never re-optimized or routed again.
    var completedWaypoints: [RouteItinerary.Waypoint]? = nil
    /// Explicitly skipped stops are kept separate from completed visits.
    var skippedWaypoints: [RouteItinerary.Waypoint]? = nil
    let mode: RouteMode
    let preferences: RoutePreferences
    let updatedAt: Date
    let stoppedAtWaypoint: Bool
    var stayedAtWaypoint: Bool? = nil
    var tripStartedAt: Date? = nil
    var observedDistance: Double? = nil

    init(waypoints: [RouteItinerary.Waypoint],
         completedWaypoints: [RouteItinerary.Waypoint]?,
         skippedWaypoints: [RouteItinerary.Waypoint]?,
         mode: RouteMode,
         preferences: RoutePreferences,
         updatedAt: Date,
         stoppedAtWaypoint: Bool,
         stayedAtWaypoint: Bool?,
         tripStartedAt: Date?,
         observedDistance: Double?) {
        self.waypoints = waypoints
        self.completedWaypoints = completedWaypoints
        self.skippedWaypoints = skippedWaypoints
        self.mode = mode
        self.preferences = preferences
        self.updatedAt = updatedAt
        self.stoppedAtWaypoint = stoppedAtWaypoint
        self.stayedAtWaypoint = stayedAtWaypoint
        self.tripStartedAt = tripStartedAt
        self.observedDistance = observedDistance
    }
}

@MainActor
struct NavigationSessionStore {
    let defaults: UserDefaults
    private let key = "navigation.recovery.v1"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// Backward-compatible entry point used by existing callers and tests.
    func store(_ waypoints: [RouteWaypoint], mode: RouteMode, preferences: RoutePreferences,
               stoppedAtWaypoint: Bool, now: Date = Date()) {
        store(waypoints, completed: [], skipped: [], mode: mode, preferences: preferences,
              stoppedAtWaypoint: stoppedAtWaypoint, stayedAtWaypoint: false,
              tripStartedAt: nil, observedDistance: 0, now: now)
    }

    func store(_ waypoints: [RouteWaypoint], completed: [RouteWaypoint],
               skipped: [RouteWaypoint], mode: RouteMode, preferences: RoutePreferences,
               stoppedAtWaypoint: Bool, stayedAtWaypoint: Bool,
               tripStartedAt: Date?, observedDistance: Double, now: Date = Date()) {
        let inputs = waypoints.compactMap(recoveryWaypoint)
        guard !inputs.isEmpty, inputs.count == waypoints.count,
              inputs.allSatisfy({ $0.reference != .currentLocation }) else { clear(); return }
        let record = NavigationRecovery(
            waypoints: inputs,
            completedWaypoints: completed.compactMap(recoveryWaypoint),
            skippedWaypoints: skipped.compactMap(recoveryWaypoint),
            mode: mode,
            preferences: preferences,
            updatedAt: now,
            stoppedAtWaypoint: stoppedAtWaypoint,
            stayedAtWaypoint: stayedAtWaypoint,
            tripStartedAt: tripStartedAt,
            observedDistance: observedDistance
        )
        if let data = try? JSONEncoder().encode(record) { defaults.set(data, forKey: key) }
    }

    func read(now: Date = Date()) -> NavigationRecovery? {
        guard let data = defaults.data(forKey: key),
              let record = try? JSONDecoder().decode(NavigationRecovery.self, from: data),
              (0...43_200).contains(now.timeIntervalSince(record.updatedAt)),
              record.mode != .cycling,
              (1...(RouteDraft.maxStops + 2)).contains(record.waypoints.count)
        else { clear(); return nil }
        return record
    }

    func clear() { defaults.removeObject(forKey: key) }

    private func recoveryWaypoint(_ point: RouteWaypoint) -> RouteItinerary.Waypoint? {
        guard let reference = point.reference else { return nil }
        return RouteItinerary.Waypoint(
            reference: reference,
            customName: point.customName,
            plannedVisitSeconds: point.plannedVisitSeconds,
            timeWindow: point.timeWindow,
            isLocked: point.isLocked ? true : nil,
            notes: point.notes,
            openingHoursRequirement: point.openingHoursRequirement == .none
                ? nil : point.openingHoursRequirement,
            verifiedOpeningHours: point.verifiedOpeningHours,
            publicTitle: point.title
        )
    }
}

struct NavigationRequestGate {
    private(set) var earliest = Date.distantPast
    private var failures = 0

    mutating func begin(at time: Date) -> Bool {
        guard time >= earliest else { return false }
        earliest = time.addingTimeInterval(12)
        return true
    }

    mutating func completed(at time: Date, failure: Bool, throttled: Bool = false) {
        failures = failure ? min(5, failures + 1) : 0
        let delay = failure ? max(throttled ? 90 : 0, min(180, 12 * pow(2, Double(failures)))) : 12
        earliest = max(earliest, time.addingTimeInterval(delay))
    }
}
