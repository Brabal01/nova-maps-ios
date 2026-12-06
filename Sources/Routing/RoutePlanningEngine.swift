import Foundation

struct LegRequest: Equatable, Sendable {
    let start: GeoPoint
    let end: GeoPoint
    let mode: RouteMode
    let preferences: RoutePreferences
    let schedule: RouteSchedule
    let wantsAlternatives: Bool
    var heading: Double? = nil
}

@MainActor
protocol RoutingProvider {
    func options(for request: LegRequest) async throws -> [LegOption]
}

@MainActor
final class RoutePlanningEngine {
    private let provider: any RoutingProvider

    init(provider: any RoutingProvider) {
        self.provider = provider
    }

    func calculate(_ draft: RouteDraft, now: Date = Date(), heading: Double? = nil) async throws -> RoutePlan {
        guard RouteMode.supported.contains(draft.mode) else { throw RoutingIssue.unsupportedMode }
        guard draft.start != nil, draft.destination != nil,
              draft.stops.count <= RouteDraft.maxStops else { throw RoutingIssue.pointUnavailable }
        let waypoints = draft.ordered
        let points = waypoints.compactMap(\.point)
        guard points.count == waypoints.count else { throw RoutingIssue.pointUnavailable }
        if let date = draft.schedule.date, date <= now { throw RoutingIssue.invalidSchedule }

        let pairs = Array(zip(points, points.dropFirst()))
        let order = draft.schedule.isArriveBy ? Array(pairs.indices.reversed()) : Array(pairs.indices)
        let pivot = order.max { pairs[$0].0.distance(to: pairs[$0].1) < pairs[$1].0.distance(to: pairs[$1].1) }
        var primary: [RouteLeg] = []
        var pivotOptions: [LegOption] = []
        var date = draft.schedule.date ?? now

        for index in order {
            do {
                let legHeading = index == 0 ? heading : nil
                let options = try await request(pairs[index], draft: draft, date: date,
                                                alternatives: index == pivot, heading: legHeading)
                let leg = buildLeg(index, option: options[0], date: date, arriveBy: draft.schedule.isArriveBy)
                primary.append(leg)
                date = boundaryIncludingVisit(afterLeg: index, date: boundary(of: leg, draft: draft), draft: draft)
                if index == pivot { pivotOptions = options }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                throw RouteFailure(legIndex: index, issue: (error as? RoutingIssue) ?? .unavailable,
                                   completedLegs: primary.sorted { $0.index < $1.index })
            }
        }

        let first = RouteAlternative(legs: primary.sorted { $0.index < $1.index })
        var plan = RoutePlan(calculatedAt: now, waypoints: waypoints, alternatives: [first], selectedID: first.id)
        guard let pivot, let pivotOffset = order.firstIndex(of: pivot) else {
            return finalized(plan, draft: draft, now: now)
        }
        // Only one leg branches. Recompute the affected tail so scheduled dates stay consistent.
        for option in pivotOptions.dropFirst().prefix(pairs.count == 1 ? 3 : 1) {
            var legs = Array(primary.prefix(pivotOffset))
            let pivotDate = legs.last.map { boundaryIncludingVisit(afterLeg: $0.index, date: boundary(of: $0, draft: draft), draft: draft) }
                ?? draft.schedule.date ?? now
            let pivotLeg = buildLeg(pivot, option: option, date: pivotDate, arriveBy: draft.schedule.isArriveBy)
            legs.append(pivotLeg)
            var cursor = boundaryIncludingVisit(afterLeg: pivot, date: boundary(of: pivotLeg, draft: draft), draft: draft)
            do {
                for index in order.dropFirst(pivotOffset + 1) {
                    let result = try await request(pairs[index], draft: draft, date: cursor, alternatives: false, heading: nil)
                    let leg = buildLeg(index, option: result[0], date: cursor, arriveBy: draft.schedule.isArriveBy)
                    legs.append(leg)
                    cursor = boundaryIncludingVisit(afterLeg: index, date: boundary(of: leg, draft: draft), draft: draft)
                }
                let alternative = RouteAlternative(legs: legs.sorted { $0.index < $1.index })
                if !plan.alternatives.contains(where: { isDuplicate($0, alternative) }) {
                    plan.alternatives.append(alternative)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                plan.alternativeSearchLimited = true
            }
        }
        try Task.checkCancellation()
        // Apply the complete itinerary schedule (visit durations, waiting, windows) to the dates
        // navigation will use. The alternative identity is preserved so selection and overlays stay
        // stable across the adjustment.
        return finalized(plan, draft: draft, now: now)
    }

    private func finalized(_ plan: RoutePlan, draft: RouteDraft, now: Date) -> RoutePlan {
        var plan = plan
        plan.alternatives = plan.alternatives.map { alternative in
            guard let schedule = ItineraryScheduler.schedule(draft: draft, legs: alternative.legs, now: now) else {
                return alternative
            }
            return RouteAlternative(id: alternative.id,
                                    legs: ItineraryScheduler.adjusting(alternative.legs, to: schedule))
        }
        plan.itinerarySchedule = plan.selected.flatMap {
            ItineraryScheduler.schedule(draft: draft, legs: $0.legs, now: now)
        }
        return plan
    }

    private func request(_ pair: (GeoPoint, GeoPoint), draft: RouteDraft, date: Date,
                         alternatives: Bool, heading: Double?) async throws -> [LegOption] {
        try Task.checkCancellation()
        guard pair.0.distance(to: pair.1) >= 1 else { throw RoutingIssue.identicalPoints }
        let schedule: RouteSchedule = draft.schedule.isArriveBy ? .arrive(date) : .depart(date)
        let options = try await provider.options(for: LegRequest(
            start: pair.0, end: pair.1, mode: draft.mode, preferences: draft.preferences,
            schedule: schedule, wantsAlternatives: alternatives, heading: heading
        ))
        try Task.checkCancellation()
        let usable = options.compactMap { RouteValidator.normalize($0, start: pair.0, end: pair.1).option }
        guard !usable.isEmpty else { throw RoutingIssue.noRoute }
        return usable
    }

    private func buildLeg(_ index: Int, option: LegOption, date: Date, arriveBy: Bool) -> RouteLeg {
        RouteLeg(index: index, option: option,
                 departure: arriveBy ? date.addingTimeInterval(-option.duration) : date,
                 arrival: arriveBy ? date : date.addingTimeInterval(option.duration))
    }

    private func boundaryIncludingVisit(afterLeg index: Int, date: Date, draft: RouteDraft) -> Date {
        let waypoints = draft.ordered
        if draft.schedule.isArriveBy {
            guard index > 0, waypoints.indices.contains(index) else { return date }
            return date.addingTimeInterval(-waypoints[index].plannedVisit)
        }
        guard index + 1 < waypoints.count - 1, waypoints.indices.contains(index + 1) else { return date }
        return date.addingTimeInterval(waypoints[index + 1].plannedVisit)
    }

    private func boundary(of leg: RouteLeg, draft: RouteDraft) -> Date {
        draft.schedule.isArriveBy ? leg.departure : leg.arrival
    }

    private func isDuplicate(_ a: RouteAlternative, _ b: RouteAlternative) -> Bool {
        guard a.duration == b.duration,
              a.legs.map(\.option.geometry) == b.legs.map(\.option.geometry) else { return false }
        let first = a.transitLegs
        let second = b.transitLegs
        guard first.count == second.count else { return false }
        return zip(first, second).allSatisfy { lhs, rhs in
            lhs.kind == rhs.kind && lhs.tripID == rhs.tripID && lhs.shortName == rhs.shortName &&
                lhs.start == rhs.start && lhs.end == rhs.end &&
                lhs.boardingStop.id == rhs.boardingStop.id && lhs.alightStop.id == rhs.alightStop.id
        }
    }
}
