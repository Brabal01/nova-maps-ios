import Foundation

enum NavigationInsertionMethod: String, Equatable, Sendable {
    /// Directed travel-time matrix from an authorized Valhalla/OSRM deployment.
    case matrix
    /// Permitted local route-position suggestion validated by one real route calculation.
    case routePosition

    var title: String {
        switch self {
        case .matrix: String(localized: "Directed travel-time estimate")
        case .routePosition: String(localized: "Suggested by route position")
        }
    }
}

struct NavigationInsertionRecommendation: Equatable, Sendable {
    let index: Int
    let additionalDrivingTime: TimeInterval?
    let additionalDistance: Double?
    let finalArrival: Date?
    let waiting: TimeInterval
    let method: NavigationInsertionMethod

    var isTimeOptimal: Bool { method == .matrix }
}

/// One directed-matrix pass evaluates every insertion position. Positions that project a hard
/// conflict are rejected instead of ranked by travel time. The rejected positions are kept so the
/// UI can explain which stop/constraint is affected and require an explicit override before any
/// manual commit.
struct NavigationInsertionAssessment: Equatable, Sendable {
    let recommendation: NavigationInsertionRecommendation?
    let conflictsByPosition: [Int: [ItineraryConflict]]

    var bestConflicts: [ItineraryConflict] {
        conflictsByPosition.values.flatMap { $0 }
    }

    func conflicts(at index: Int) -> [ItineraryConflict] {
        conflictsByPosition[index] ?? []
    }
}

/// Pure direction-aware insertion planning for an active navigation route.
///
/// The tapped place is projected against the current route geometry, not ranked by straight-line
/// distance to remaining stops. The result is the index in `remaining` before which the new stop
/// should be inserted; the destination always stays last.
enum NavigationInsertionPlanner {
    static func nearestRouteOffset(to point: GeoPoint,
                                   in geometry: RouteGeometryIndex) -> Double? {
        var best: (distance: Double, offset: Double)?
        for segment in geometry.segments {
            let middle = NavigationMath.interpolate(segment.a, segment.b, 0.5)
            let distance = middle.distance(to: point)
            if best == nil || distance < best!.distance {
                best = (distance, segment.start + segment.length * 0.5)
            }
        }
        return best?.offset
    }

    static func bestIndex(for point: GeoPoint, remaining: [RouteWaypoint],
                          geometry: RouteGeometryIndex) -> Int {
        guard remaining.count > 1 else { return 0 }
        guard let placeOffset = nearestRouteOffset(to: point, in: geometry) else {
            return max(0, remaining.count - 1)
        }
        for index in 0..<(remaining.count - 1) {
            guard let targetPoint = remaining[index].point,
                  let offset = nearestRouteOffset(to: targetPoint, in: geometry) else { continue }
            if offset > placeOffset { return index }
        }
        return remaining.count - 1
    }

    /// Evaluates every eligible insertion position from one directed matrix. The matrix point order
    /// must be `[origin] + remaining + [candidate]`; the candidate is never placed after the
    /// destination. Missing matrix entries reject the candidate instead of inventing a detour.
    static func bestMatrixInsertion(candidate: RouteWaypoint,
                                    remaining: [RouteWaypoint],
                                    matrix: TravelTimeMatrix,
                                    departure: Date) -> NavigationInsertionRecommendation? {
        assessMatrixInsertion(candidate: candidate, remaining: remaining,
                              matrix: matrix, departure: departure)?.recommendation
    }

    static func assessMatrixInsertion(candidate: RouteWaypoint,
                                      remaining: [RouteWaypoint],
                                      matrix: TravelTimeMatrix,
                                      departure: Date) -> NavigationInsertionAssessment? {
        guard !remaining.isEmpty,
              remaining.count <= RouteDraft.maxStops,
              matrix.isUsable,
              matrix.count == remaining.count + 2,
              remaining.allSatisfy({ $0.point != nil }),
              candidate.point != nil else { return nil }
        let candidateIndex = remaining.count + 1
        let currentOrder = Array(0...remaining.count)
        guard let currentDuration = duration(of: currentOrder, matrix: matrix) else { return nil }
        let currentDistance = distance(of: currentOrder, matrix: matrix)

        var best: NavigationInsertionRecommendation?
        var conflictsByPosition: [Int: [ItineraryConflict]] = [:]
        for insertion in 0..<remaining.count {
            var order = [0]
            if insertion > 0 {
                order.append(contentsOf: 1...insertion)
            }
            order.append(candidateIndex)
            if insertion + 1 <= remaining.count {
                order.append(contentsOf: (insertion + 1)...remaining.count)
            }
            guard order.count == remaining.count + 2,
                  let total = duration(of: order, matrix: matrix),
                  let legDurations = legDurations(of: order, matrix: matrix) else { continue }
            var inserted = remaining
            inserted.insert(candidate, at: insertion)
            guard let schedule = ActiveItineraryScheduleProjector.project(
                remaining: inserted, legDurations: legDurations, departure: departure
            ) else { continue }
            if !schedule.hardConflicts.isEmpty {
                conflictsByPosition[insertion] = schedule.hardConflicts
                continue
            }
            let recommendation = NavigationInsertionRecommendation(
                index: insertion,
                additionalDrivingTime: max(0, total - currentDuration),
                additionalDistance: distance(of: order, matrix: matrix).flatMap { totalDistance in
                    currentDistance.map { max(0, totalDistance - $0) }
                },
                finalArrival: schedule.finalArrival,
                waiting: schedule.totalWaiting,
                method: .matrix
            )
            if best == nil || isBetter(recommendation, than: best!) {
                best = recommendation
            }
        }
        return NavigationInsertionAssessment(recommendation: best,
                                             conflictsByPosition: conflictsByPosition)
    }

    private static func isBetter(_ lhs: NavigationInsertionRecommendation,
                                 than rhs: NavigationInsertionRecommendation) -> Bool {
        let leftTime = lhs.additionalDrivingTime ?? .infinity
        let rightTime = rhs.additionalDrivingTime ?? .infinity
        if abs(leftTime - rightTime) > 1 { return leftTime < rightTime }
        let leftDistance = lhs.additionalDistance ?? .infinity
        let rightDistance = rhs.additionalDistance ?? .infinity
        if abs(leftDistance - rightDistance) > 1 { return leftDistance < rightDistance }
        return lhs.index < rhs.index
    }

    private static func duration(of order: [Int], matrix: TravelTimeMatrix) -> TimeInterval? {
        var total: TimeInterval = 0
        for (from, to) in zip(order, order.dropFirst()) {
            guard let value = matrix.duration(from: from, to: to) else { return nil }
            total += value
        }
        return total
    }

    private static func distance(of order: [Int], matrix: TravelTimeMatrix) -> Double? {
        var total: Double = 0
        for (from, to) in zip(order, order.dropFirst()) {
            guard let value = matrix.distance(from: from, to: to) else { return nil }
            total += value
        }
        return total
    }

    private static func legDurations(of order: [Int], matrix: TravelTimeMatrix) -> [TimeInterval]? {
        var values: [TimeInterval] = []
        for (from, to) in zip(order, order.dropFirst()) {
            guard let value = matrix.duration(from: from, to: to) else { return nil }
            values.append(value)
        }
        return values
    }
}
