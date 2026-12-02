import Foundation

struct RoadMatch: Sendable {
    let edge: RoadEdge
    let direction: RoadDirection
    let fraction: Double
    let distance: Double

    var position: GeoPoint { NavigationMath.interpolate(edge.start, edge.end, fraction) }
    var travelFraction: Double { direction == .forward ? fraction : 1 - fraction }

    func isSameRoad(as other: RoadMatch) -> Bool {
        edge.wayID == other.edge.wayID && direction == other.direction
    }
}

/// Independent of the Apple route, the camera's extrapolation and the phone compass.
struct RoadNetworkMatcher {
    private var previous: RoadMatch?
    private var previousTime: Date?
    private var pending: RoadMatch?
    private var pendingStart: GeoPoint?
    private var samples = 0
    private var needsExtraEvidence = false

    mutating func receive(_ fix: NavigationFix, graph: RoadGraph, now: Date) -> RoadMatch? {
        if let time = previousTime, fix.time.timeIntervalSince(time) > 5 { self = Self() }
        guard (0.01...22).contains(fix.accuracy), abs(now.timeIntervalSince(fix.time)) <= 4 else {
            clearPending()
            return nil
        }
        if let time = previousTime, fix.time <= time { return nil }
        previousTime = fix.time

        let moving = (fix.speed ?? 0) >= 3
        let course = fix.course.flatMap { heading -> Double? in
            guard moving, (0..<360).contains(heading), let error = fix.courseAccuracy,
                  (0...27).contains(error) else { return nil }
            return heading
        }
        let radius = max(15, fix.accuracy * 1.55)
        var ranked = [RoadMatch]()
        for edge in graph.candidates(at: fix.point, radius: radius) {
            let project = NavigationMath.project(fix.point, from: edge.start, to: edge.end)
            guard project.distance <= radius else { continue }
            if let course {
                let offset = NavigationMath.delta(edge.bearing, course)
                guard min(abs(offset), 180 - abs(offset)) <= 48 else { continue }
                let direction: RoadDirection = abs(offset) < 90 ? .forward : .backward
                ranked.append(RoadMatch(edge: edge, direction: direction, fraction: project.fraction, distance: project.distance))
            } else if let previous {
                // Stationary fixes can only retain a previously established direction.
                let direction: RoadDirection = edge.wayID == previous.edge.wayID ? previous.direction : .forward
                ranked.append(RoadMatch(edge: edge, direction: direction, fraction: project.fraction, distance: project.distance))
            }
        }
        func score(_ match: RoadMatch) -> Double {
            let courseCost = course.map { heading in
                let bearing = match.edge.bearing + (match.direction == .forward ? 0 : 180)
                return abs(NavigationMath.delta(bearing, heading)) * 0.35
            } ?? 0
            return match.distance + courseCost
        }
        guard let best = ranked.min(by: { score($0) < score($1) }),
              let way = graph.ways[best.edge.wayID], way.allowsDriving(best.direction),
              best.distance <= max(7, fix.accuracy),
              !ranked.contains(where: { other in
                  let distinct = !other.isSameRoad(as: best) ||
                      (abs(other.edge.index - best.edge.index) > 1 && other.position.distance(to: best.position) > 18)
                  return distinct && score(other) - score(best) < max(7, fix.accuracy * 0.85)
              }) else {
            clearPending()
            return nil
        }
        if let previous, best.isSameRoad(as: previous),
           previous.position.distance(to: best.position) <= max(32, min(160, (fix.speed ?? 0) * 5 + fix.accuracy)) {
            self.previous = best
            clearPending()
            return best
        }
        guard course != nil else { return nil }
        if pending?.isSameRoad(as: best) != true {
            pending = best
            pendingStart = best.position
            needsExtraEvidence = previous.map { !graph.connected($0, best) } ?? false
            samples = 1
            return nil
        }
        samples += 1
        guard samples >= (needsExtraEvidence ? 4 : 2),
              (pendingStart?.distance(to: best.position) ?? 0) >= (needsExtraEvidence ? 25 : 5) else { return nil }
        previous = best
        clearPending()
        return best
    }

    private mutating func clearPending() {
        pending = nil
        pendingStart = nil
        samples = 0
        needsExtraEvidence = false
    }
}

extension RoadGraph {
    func connected(_ from: RoadMatch, _ to: RoadMatch) -> Bool {
        let via = from.edge.exit(from.direction)
        guard via == to.edge.entry(to.direction) else { return false }
        for relation in relations where relation.tags?["type"] == "restriction" {
            guard let members = relation.members,
                  members.contains(where: { $0.role == "from" && $0.ref == from.edge.wayID }) else { continue }
            let viaMembers = members.filter { $0.role == "via" }
            // Unknown/conditional and via-way restrictions cannot prove a legal transition.
            if viaMembers.count != 1 || viaMembers.first?.type != "node" { return false }
            guard viaMembers.first?.ref == via else { continue }
            guard let tags = relation.tags, !tags.keys.contains(where: { $0.contains(":conditional") }),
                  tags["except"] == nil,
                  let rule = tags["restriction:motorcar"] ?? tags["restriction:motor_vehicle"] ?? tags["restriction"],
                  let target = members.first(where: { $0.role == "to" && $0.type == "way" }) else { return false }
            if rule.hasPrefix("only_") && target.ref != to.edge.wayID { return false }
            if rule.hasPrefix("no_") && target.ref == to.edge.wayID { return false }
        }
        return true
    }
}
