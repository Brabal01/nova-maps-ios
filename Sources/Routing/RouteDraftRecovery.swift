import Foundation

/// Codable snapshot of an unfinished planning draft. It is deliberately separate from saved trips
/// and from active-navigation recovery. Coordinates are stored only for waypoints the user already
/// selected; no continuous location trace is kept.
struct RouteDraftSnapshot: Codable, Equatable, Sendable {
    struct Waypoint: Codable, Equatable, Sendable {
        var id: UUID?
        var reference: RouteReference?
        var point: GeoPoint?
        var title: String
        var customName: String?
        var isParking: Bool
        var plannedVisitSeconds: TimeInterval?
        var timeWindow: WaypointTimeWindow?
        var isLocked: Bool
        var notes: String?
        var openingHoursRequirement: OpeningHoursRequirement
        var verifiedOpeningHours: WaypointOpeningHours?

        init(_ waypoint: RouteWaypoint) {
            id = waypoint.id
            reference = waypoint.reference
            point = waypoint.point
            title = waypoint.title
            customName = waypoint.customName
            isParking = waypoint.isParking
            plannedVisitSeconds = waypoint.plannedVisitSeconds
            timeWindow = waypoint.timeWindow
            isLocked = waypoint.isLocked
            notes = waypoint.notes
            openingHoursRequirement = waypoint.openingHoursRequirement
            verifiedOpeningHours = waypoint.verifiedOpeningHours
        }

        var routeWaypoint: RouteWaypoint {
            var waypoint = RouteWaypoint(
                reference: reference,
                point: point,
                title: title,
                customName: customName,
                isParking: isParking,
                plannedVisitSeconds: plannedVisitSeconds,
                timeWindow: timeWindow,
                isLocked: isLocked,
                notes: notes,
                openingHoursRequirement: openingHoursRequirement,
                verifiedOpeningHours: verifiedOpeningHours
            )
            if let id { waypoint.id = id }
            return waypoint
        }
    }

    var start: Waypoint?
    var destination: Waypoint?
    var stops: [Waypoint]
    var mode: RouteMode
    var preferences: RoutePreferences
    var schedule: RouteSchedule
    var fixOrigin: Bool
    var fixDestination: Bool

    init?(_ draft: RouteDraft) {
        guard let start = draft.start, let destination = draft.destination,
              draft.ordered.count >= 2, draft.ordered.count <= RouteDraft.maximumPositions else {
            return nil
        }
        self.start = Waypoint(start)
        self.destination = Waypoint(destination)
        stops = draft.stops.map(Waypoint.init)
        mode = draft.mode
        preferences = draft.preferences
        schedule = draft.schedule
        fixOrigin = draft.fixOrigin
        fixDestination = draft.fixDestination
    }

    var ordered: [Waypoint] {
        [start].compactMap { $0 } + stops + [destination].compactMap { $0 }
    }

    var draft: RouteDraft {
        RouteDraft(
            start: start?.routeWaypoint,
            destination: destination?.routeWaypoint,
            stops: stops.map(\.routeWaypoint),
            mode: mode,
            preferences: preferences,
            schedule: schedule,
            fixOrigin: fixOrigin,
            fixDestination: fixDestination
        )
    }
}

@MainActor
struct RouteDraftRecoveryStore {
    let defaults: UserDefaults
    private let key = "routing.unfinishedDraft.v1"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func store(_ snapshot: RouteDraftSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: key)
        }
    }

    func read() -> RouteDraftSnapshot? {
        guard let data = defaults.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(RouteDraftSnapshot.self, from: data),
              snapshot.mode != .transit,
              (2...RouteDraft.maximumPositions).contains(snapshot.ordered.count) else {
            clear()
            return nil
        }
        return snapshot
    }

    func clear() { defaults.removeObject(forKey: key) }
}
