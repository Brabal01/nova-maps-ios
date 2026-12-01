import Foundation

struct NavigationMatch: Equatable, Sendable {
    let point: GeoPoint
    let offset: Double
    let distance: Double
    let bearing: Double
    let segment: Int
    let reliable: Bool
}

struct RouteGeometryIndex {
    struct Segment {
        let a: GeoPoint
        let b: GeoPoint
        let leg: Int
        let start: Double
        let length: Double
        let bearing: Double

        var end: Double { start + length }
    }

    struct Leg {
        let route: RouteLeg
        let from: Double
        let to: Double
        let segments: Range<Int>
        let maneuvers: [Maneuver]
    }

    struct Maneuver {
        let step: RouteManeuver
        let at: Double
    }

    private struct Cell: Hashable {
        let latitude: Int
        let longitude: Int
    }

    private static let cellSize = 0.003
    private static let longitudeCells = 120_000
    private static let latitudeCells = 60_000
    let segments: [Segment]
    let legs: [Leg]
    private let grid: [Cell: [Int]]

    var length: Double { segments.last?.end ?? 0 }

    init?(_ route: RouteAlternative) {
        var segments: [Segment] = []
        var legs: [Leg] = []
        var grid: [Cell: [Int]] = [:]
        var offset: Double = 0

        for leg in route.legs {
            let first = segments.count
            let start = offset
            for (a, b) in zip(leg.option.geometry, leg.option.geometry.dropFirst()) {
                let length = a.distance(to: b)
                guard length >= 0.25, length.isFinite else { continue }
                let count = max(1, Int(ceil(length / 145)))
                for part in 0..<count {
                    let p = NavigationMath.interpolate(a, b, Double(part) / Double(count))
                    let q = NavigationMath.interpolate(a, b, Double(part + 1) / Double(count))
                    let stepLength = p.distance(to: q)
                    let segment = Segment(a: p, b: q, leg: leg.index, start: offset, length: stepLength,
                                          bearing: NavigationMath.bearing(p, q))
                    let cells = Set([Self.cell(p), Self.cell(q), Self.cell(NavigationMath.interpolate(p, q, 0.5))])
                    for cell in cells { grid[cell, default: []].append(segments.count) }
                    segments.append(segment)
                    offset += stepLength
                }
            }
            guard first < segments.count else { return nil }
            let range = first..<segments.count
            let maneuvers = Self.anchor(leg.option.steps, onto: segments, range: range)
            legs.append(Leg(route: leg, from: start, to: offset, segments: range, maneuvers: maneuvers))
        }

        guard !legs.isEmpty else { return nil }
        self.segments = segments
        self.legs = legs
        self.grid = grid
    }

    func match(_ fix: FilteredNavigationFix, leg: Int, previous: NavigationMatch?,
               elapsed: TimeInterval, profile: NavigationProfile) -> NavigationMatch? {
        guard legs.indices.contains(leg) else { return nil }
        let range = legs[leg].segments
        let radius = max(120, fix.raw.accuracy * 3)
        let anchor = Self.cell(fix.point)
        let xMeters = 333.6 * max(0.01, cos(fix.point.latitude * .pi / 180))
        let xCount = min(30, 1 + Int(ceil(radius / xMeters)))
        let yCount = 1 + Int(ceil(radius / 333.6))
        var candidates = Set<Int>()
        for y in -yCount...yCount {
            for x in -xCount...xCount {
                let longitude = (anchor.longitude + x + Self.longitudeCells) % Self.longitudeCells
                let cell = Cell(latitude: anchor.latitude + y, longitude: longitude)
                for index in grid[cell] ?? [] where range.contains(index) { candidates.insert(index) }
            }
        }
        if let previous, range.contains(previous.segment) {
            let start = max(range.lowerBound, previous.segment - 8)
            let end = min(range.upperBound, previous.segment + 20)
            candidates.formUnion(start..<end)
        }

        let course = (fix.speed ?? 0) >= profile.courseSpeed ? fix.course : nil
        let continuity = max(50, max(0, elapsed) * (max(fix.speed ?? 0, profile.walking ? 3 : 10) + 10) +
                             fix.raw.accuracy * 2)
        var ranked: [(match: NavigationMatch, score: Double)] = []
        for index in candidates.sorted() {
            let segment = segments[index]
            let projection = NavigationMath.project(fix.point, from: segment.a, to: segment.b)
            let offset = segment.start + projection.fraction * segment.length
            let directionalPenalty: Double
            if let course {
                let difference = abs(NavigationMath.delta(course, segment.bearing))
                directionalPenalty = min(difference, 180 - difference) * 0.24
            } else {
                directionalPenalty = 0
            }
            let change = previous.map { abs(offset - $0.offset) } ?? abs(offset - legs[leg].from)
            let gap = max(0, change - continuity)
            let score = projection.distance + directionalPenalty + gap * (previous == nil ? 0.16 : 1)
            let match = NavigationMatch(point: NavigationMath.interpolate(segment.a, segment.b, projection.fraction),
                                        offset: offset, distance: projection.distance, bearing: segment.bearing,
                                        segment: index, reliable: false)
            ranked.append((match, score))
        }
        guard let best = ranked.min(by: { $0.score < $1.score }) else { return nil }
        let match = best.match
        let contested = ranked.contains {
            abs($0.match.offset - match.offset) > 85 && $0.score - best.score < max(7, fix.raw.accuracy * 0.33)
        }
        let grounded = match.distance <= max(profile.baseCorridor * 0.77, fix.raw.accuracy * 0.82)
        let continuous = previous.map { abs(match.offset - $0.offset) <= continuity + 38 } ?? true
        return NavigationMatch(point: match.point, offset: match.offset, distance: match.distance,
                               bearing: match.bearing, segment: match.segment,
                               reliable: grounded && continuous && !contested)
    }

    func position(at offset: Double) -> GeoPoint? {
        guard let segment = segment(at: offset) else { return nil }
        return NavigationMath.interpolate(segment.a, segment.b, (offset - segment.start) / segment.length)
    }

    func bearing(at offset: Double) -> Double? { segment(at: offset)?.bearing }

    private func segment(at offset: Double) -> Segment? {
        guard !segments.isEmpty else { return nil }
        var lo = 0
        var hi = segments.count - 1
        while lo < hi {
            let mid = (lo + hi) / 2
            if segments[mid].end < offset { lo = mid + 1 } else { hi = mid }
        }
        return segments[lo]
    }

    func paths(from low: Double, through high: Double) -> [[GeoPoint]] {
        guard high > low else { return [] }
        return legs.compactMap { leg in
            guard leg.to > low, leg.from < high else { return nil }
            var points: [GeoPoint] = []
            for index in leg.segments {
                let segment = segments[index]
                guard segment.end > low, segment.start < high else { continue }
                if points.isEmpty {
                    points.append(NavigationMath.interpolate(segment.a, segment.b, (low - segment.start) / segment.length))
                }
                points.append(NavigationMath.interpolate(segment.a, segment.b, (high - segment.start) / segment.length))
            }
            return points.count >= 2 ? points : nil
        }
    }

    private static func cell(_ point: GeoPoint) -> Cell {
        let latitude = min(latitudeCells - 1, max(0, Int((point.latitude + 90) / cellSize)))
        let longitude = min(longitudeCells - 1, max(0, Int((point.longitude + 180) / cellSize)))
        return Cell(latitude: latitude, longitude: longitude)
    }

    private static func anchor(_ steps: [RouteManeuver], onto segments: [Segment],
                               range: Range<Int>) -> [Maneuver] {
        var result: [Maneuver] = []
        var cursor = range.lowerBound
        var offset = segments[cursor].start
        for step in steps {
            guard !step.instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let point = step.geometry.first else { continue }
            var best: (index: Int, distance: Double, offset: Double)?
            for index in cursor..<range.upperBound {
                let segment = segments[index]
                let projection = NavigationMath.project(point, from: segment.a, to: segment.b)
                let target = segment.start + segment.length * projection.fraction
                guard target >= offset - 2 else { continue }
                if best == nil || projection.distance + 1.5 < (best?.distance ?? .infinity) {
                    best = (index, projection.distance, target)
                }
                if projection.distance < 2 { break }
            }
            guard let best, best.distance <= 50 else { continue }
            if let previous = result.last, abs(previous.at - best.offset) < 3 { continue }
            offset = max(offset, best.offset)
            cursor = best.index
            result.append(Maneuver(step: step, at: offset))
        }
        return result
    }
}
