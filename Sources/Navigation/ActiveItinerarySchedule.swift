import Foundation

/// One projected stop in the remaining active itinerary. The projection uses the same scheduling
/// rules as the planner: planned visits, waiting, soft/hard time windows and verified opening hours.
struct ActiveItineraryStop: Identifiable, Equatable, Sendable {
    let waypointID: UUID
    /// Zero-based position within the remaining itinerary.
    let index: Int
    let title: String
    let arrival: Date
    let waiting: TimeInterval
    let plannedVisit: TimeInterval
    let conflicts: [ItineraryConflict]

    var id: UUID { waypointID }
    var hasHardConflict: Bool { conflicts.contains(where: \.isHard) }
}

struct ActiveItinerarySchedule: Equatable, Sendable {
    let stops: [ActiveItineraryStop]
    let departure: Date
    let finalArrival: Date
    let totalDriving: TimeInterval
    let totalWaiting: TimeInterval

    var conflicts: [ItineraryConflict] { stops.flatMap(\.conflicts) }
    var hardConflicts: [ItineraryConflict] { conflicts.filter(\.isHard) }
    var hasHardConflicts: Bool { !hardConflicts.isEmpty }
}

/// Pure projection for the remaining active trip. It never changes the route and never claims
/// future traffic prediction; leg durations come from the accepted route and the current fix.
enum ActiveItineraryScheduleProjector {
    static func project(remaining: [RouteWaypoint], legDurations: [TimeInterval],
                        departure: Date) -> ActiveItinerarySchedule? {
        guard !remaining.isEmpty, legDurations.count == remaining.count else { return nil }
        var stops: [ActiveItineraryStop] = []
        var cursor = departure
        var totalDriving: TimeInterval = 0
        var totalWaiting: TimeInterval = 0

        for (index, waypoint) in remaining.enumerated() {
            let duration = max(0, legDurations[index])
            totalDriving += duration
            let arrival = cursor.addingTimeInterval(duration)
            let evaluation = ItineraryScheduler.evaluate(waypoint: waypoint, index: index + 1,
                                                         arrival: arrival)
            totalWaiting += evaluation.waiting
            let visitEnd = arrival.addingTimeInterval(evaluation.waiting + waypoint.plannedVisit)
            stops.append(ActiveItineraryStop(
                waypointID: waypoint.id,
                index: index,
                title: waypoint.title,
                arrival: arrival,
                waiting: evaluation.waiting,
                plannedVisit: waypoint.plannedVisit,
                conflicts: evaluation.conflicts
            ))
            cursor = visitEnd
        }

        return ActiveItinerarySchedule(
            stops: stops,
            departure: departure,
            finalArrival: stops.last?.arrival ?? departure,
            totalDriving: totalDriving,
            totalWaiting: totalWaiting
        )
    }
}
