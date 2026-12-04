import Foundation

struct ItineraryConflict: Equatable, Sendable {
    enum Kind: String, Equatable, Sendable {
        case timeWindow
        case openingHours
        case openingHoursUnknown
        case departureInPast
    }

    let waypointID: UUID
    let waypointTitle: String
    let kind: Kind
    let isHard: Bool
    let estimatedArrival: Date
    let constraintStart: Date?
    let constraintEnd: Date?
}

struct ItineraryStopSchedule: Equatable, Sendable, Identifiable {
    let index: Int
    let waypointID: UUID
    let title: String
    let arrival: Date
    let visitStart: Date
    let visitEnd: Date
    let departure: Date
    let plannedVisit: TimeInterval
    let waiting: TimeInterval
    let conflicts: [ItineraryConflict]

    var id: Int { index }
    var isOrigin: Bool { index == 0 }
}

/// Complete ordered schedule for an accepted itinerary. It is derived from provider leg durations
/// and the itinerary metadata; it is never persisted as a promise of future traffic.
struct ItinerarySchedule: Equatable, Sendable {
    let stops: [ItineraryStopSchedule]
    let departure: Date
    let finalArrival: Date
    let totalDriving: TimeInterval
    let totalVisit: TimeInterval
    let totalWaiting: TimeInterval
    let usesArriveBy: Bool

    var totalJourney: TimeInterval {
        max(0, finalArrival.timeIntervalSince(departure))
    }

    var conflicts: [ItineraryConflict] { stops.flatMap(\.conflicts) }
    var hardConflicts: [ItineraryConflict] { conflicts.filter(\.isHard) }
    var softConflicts: [ItineraryConflict] { conflicts.filter { !$0.isHard } }
    var hasHardConflicts: Bool { !hardConflicts.isEmpty }
}

enum ItineraryScheduler {
    static let maximumOpeningWait: TimeInterval = 60 * 60
    private static let backwardIterations = 5

    struct WindowEvaluation: Equatable, Sendable {
        var waiting: TimeInterval = 0
        var conflicts: [ItineraryConflict] = []
    }

    /// Forward schedule from an explicit departure instant.
    static func schedule(draft: RouteDraft, legs: [RouteLeg], now: Date = Date()) -> ItinerarySchedule? {
        let waypoints = draft.ordered
        guard waypoints.count >= 2, legs.count == waypoints.count - 1 else { return nil }
        switch draft.schedule {
        case .now:
            return forward(waypoints: waypoints, legs: legs, start: now,
                           usesArriveBy: false, now: now)
        case let .depart(date):
            return forward(waypoints: waypoints, legs: legs, start: date,
                           usesArriveBy: false, now: now)
        case let .arrive(deadline):
            return backward(waypoints: waypoints, legs: legs, deadline: deadline, now: now)
        }
    }

    static func forward(waypoints: [RouteWaypoint], legs: [RouteLeg], start: Date,
                        usesArriveBy: Bool, now: Date) -> ItinerarySchedule? {
        guard waypoints.count >= 2, legs.count == waypoints.count - 1 else { return nil }
        var stops: [ItineraryStopSchedule] = []
        var cursor = start
        var totalDriving: TimeInterval = 0
        var totalVisit: TimeInterval = 0
        var totalWaiting: TimeInterval = 0

        let origin = waypoints[0]
        stops.append(ItineraryStopSchedule(
            index: 0, waypointID: origin.id, title: origin.title,
            arrival: start, visitStart: start, visitEnd: start, departure: start,
            plannedVisit: 0, waiting: 0, conflicts: []
        ))

        for (legIndex, leg) in legs.enumerated() {
            let waypoint = waypoints[legIndex + 1]
            let duration = max(0, leg.option.duration)
            totalDriving += duration
            let arrival = cursor.addingTimeInterval(duration)
            let evaluation = evaluate(waypoint: waypoint, index: legIndex + 1, arrival: arrival)
            let visitStart = arrival.addingTimeInterval(evaluation.waiting)
            let visit = waypoint.plannedVisit
            let visitEnd = visitStart.addingTimeInterval(visit)
            totalWaiting += evaluation.waiting
            totalVisit += (legIndex == legs.count - 1 ? 0 : visit)
            stops.append(ItineraryStopSchedule(
                index: legIndex + 1, waypointID: waypoint.id, title: waypoint.title,
                arrival: arrival, visitStart: visitStart, visitEnd: visitEnd,
                departure: visitEnd, plannedVisit: visit,
                waiting: evaluation.waiting, conflicts: evaluation.conflicts
            ))
            cursor = visitEnd
        }

        var conflicts: [ItineraryConflict] = []
        if start < now.addingTimeInterval(-1) {
            conflicts.append(ItineraryConflict(
                waypointID: origin.id, waypointTitle: origin.title,
                kind: .departureInPast, isHard: true,
                estimatedArrival: start, constraintStart: now, constraintEnd: nil
            ))
        }
        if !conflicts.isEmpty {
            let first = stops[0]
            stops[0] = ItineraryStopSchedule(
                index: first.index, waypointID: first.waypointID, title: first.title,
                arrival: first.arrival, visitStart: first.visitStart, visitEnd: first.visitEnd,
                departure: first.departure, plannedVisit: first.plannedVisit,
                waiting: first.waiting, conflicts: first.conflicts + conflicts
            )
        }

        return ItinerarySchedule(
            stops: stops,
            departure: start,
            finalArrival: stops.last?.arrival ?? start,
            totalDriving: totalDriving,
            totalVisit: totalVisit,
            totalWaiting: totalWaiting,
            usesArriveBy: usesArriveBy
        )
    }

    /// Arrive-by is solved against static leg durations. The public Valhalla deployment used by
    /// V6.7 does not provide future traffic prediction, so this is an estimate, not a guarantee.
    static func backward(waypoints: [RouteWaypoint], legs: [RouteLeg], deadline: Date,
                         now: Date) -> ItinerarySchedule? {
        guard waypoints.count >= 2, legs.count == waypoints.count - 1 else { return nil }
        var nominal = legs.reduce(0) { $0 + max(0, $1.option.duration) }
        for waypoint in waypoints.dropFirst().dropLast() {
            nominal += waypoint.plannedVisit
        }
        var start = deadline.addingTimeInterval(-nominal)

        var result: ItinerarySchedule?
        for _ in 0..<backwardIterations {
            guard let forward = forward(waypoints: waypoints, legs: legs, start: start,
                                        usesArriveBy: true, now: now) else { return nil }
            result = forward
            let delta = forward.finalArrival.timeIntervalSince(deadline)
            if abs(delta) < 1 { break }
            start = start.addingTimeInterval(-delta)
            // Do not let a pathological waiting chain push the estimated departure absurdly far.
            start = max(start, now.addingTimeInterval(-86_400))
        }
        return result
    }

    /// Applies the schedule dates to legs so navigation, ETA and instructions use the same timeline
    /// as the planner.
    static func adjusting(_ legs: [RouteLeg], to schedule: ItinerarySchedule) -> [RouteLeg] {
        guard schedule.stops.count == legs.count + 1 else { return legs }
        return legs.enumerated().map { index, leg in
            RouteLeg(index: leg.index, option: leg.option,
                     departure: schedule.stops[index].departure,
                     arrival: schedule.stops[index + 1].arrival)
        }
    }

    static func evaluate(waypoint: RouteWaypoint, index: Int, arrival: Date) -> WindowEvaluation {
        var evaluation = WindowEvaluation()
        let visit = waypoint.plannedVisit

        if let window = waypoint.timeWindow, window.isValid {
            switch window.kind {
            case .after:
                if arrival < window.start {
                    evaluation.waiting += window.start.timeIntervalSince(arrival)
                }
            case .before:
                if arrival > window.start {
                    evaluation.conflicts.append(conflict(
                        waypoint: waypoint, kind: .timeWindow, hard: window.isHard,
                        arrival: arrival, start: window.start, end: nil
                    ))
                }
            case .between:
                let end = window.end ?? window.start
                if arrival < window.start {
                    evaluation.waiting += window.start.timeIntervalSince(arrival)
                } else if arrival > end {
                    evaluation.conflicts.append(conflict(
                        waypoint: waypoint, kind: .timeWindow, hard: window.isHard,
                        arrival: arrival, start: window.start, end: end
                    ))
                }
            case .preferred:
                if arrival < window.start {
                    evaluation.waiting += window.start.timeIntervalSince(arrival)
                } else if arrival > window.start {
                    evaluation.conflicts.append(conflict(
                        waypoint: waypoint, kind: .timeWindow, hard: window.isHard,
                        arrival: arrival, start: window.start, end: nil
                    ))
                }
            }
        }

        guard waypoint.openingHoursRequirement != .none else { return evaluation }
        guard let hours = waypoint.verifiedOpeningHours, hours.isUsable else {
            if waypoint.openingHoursRequirement == .requireOpen {
                evaluation.conflicts.append(conflict(
                    waypoint: waypoint, kind: .openingHoursUnknown, hard: true,
                    arrival: arrival, start: nil, end: nil
                ))
            }
            return evaluation
        }

        var visitStart = arrival.addingTimeInterval(evaluation.waiting)
        if case nil = hours.openInterval(containing: visitStart),
           let next = hours.nextOpening(after: visitStart) {
            let wait = next.timeIntervalSince(visitStart)
            if wait > 0 && wait <= maximumOpeningWait {
                evaluation.waiting += wait
                visitStart = next
            }
        }

        guard let interval = hours.openInterval(containing: visitStart) else {
            evaluation.conflicts.append(conflict(
                waypoint: waypoint, kind: .openingHours,
                hard: waypoint.openingHoursRequirement == .requireOpen,
                arrival: arrival, start: nil, end: nil
            ))
            return evaluation
        }

        // A verified hard requirement covers the complete planned visit. A soft preference checks
        // the arrival instant and warns when the visit would run past closing.
        let requiresWholeVisit = waypoint.openingHoursRequirement == .requireOpen
        let visitEnd = visitStart.addingTimeInterval(requiresWholeVisit ? visit : 0)
        if visitEnd > interval.end {
            evaluation.conflicts.append(conflict(
                waypoint: waypoint, kind: .openingHours,
                hard: waypoint.openingHoursRequirement == .requireOpen,
                arrival: arrival, start: interval.start, end: interval.end
            ))
        }
        return evaluation
    }

    private static func conflict(waypoint: RouteWaypoint, kind: ItineraryConflict.Kind,
                                 hard: Bool, arrival: Date, start: Date?, end: Date?) -> ItineraryConflict {
        ItineraryConflict(waypointID: waypoint.id, waypointTitle: waypoint.title,
                          kind: kind, isHard: hard, estimatedArrival: arrival,
                          constraintStart: start, constraintEnd: end)
    }
}
