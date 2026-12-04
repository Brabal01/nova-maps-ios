import Foundation

struct NavigationRecovery: Codable, Equatable {
    let waypoints: [RouteItinerary.Waypoint]
    let mode: RouteMode
    let preferences: RoutePreferences
    let updatedAt: Date
    let stoppedAtWaypoint: Bool
}

@MainActor
struct NavigationSessionStore {
    let defaults: UserDefaults
    private let key = "navigation.recovery.v1"

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    func store(_ waypoints: [RouteWaypoint], mode: RouteMode, preferences: RoutePreferences,
               stoppedAtWaypoint: Bool, now: Date = Date()) {
        let inputs = waypoints.compactMap { point in
            point.reference.map {
                RouteItinerary.Waypoint(
                    reference: $0,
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
        guard !inputs.isEmpty, inputs.count == waypoints.count,
              inputs.allSatisfy({ $0.reference != .currentLocation }) else { clear(); return }
        let record = NavigationRecovery(waypoints: inputs, mode: mode, preferences: preferences,
                                        updatedAt: now, stoppedAtWaypoint: stoppedAtWaypoint)
        if let data = try? JSONEncoder().encode(record) { defaults.set(data, forKey: key) }
    }

    func read(now: Date = Date()) -> NavigationRecovery? {
        guard let data = defaults.data(forKey: key),
              let record = try? JSONDecoder().decode(NavigationRecovery.self, from: data),
              (0...43_200).contains(now.timeIntervalSince(record.updatedAt)),
              record.mode != .cycling,
              (2...(RouteDraft.maxStops + 2)).contains(record.waypoints.count)
        else { clear(); return nil }
        return record
    }

    func clear() { defaults.removeObject(forKey: key) }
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
