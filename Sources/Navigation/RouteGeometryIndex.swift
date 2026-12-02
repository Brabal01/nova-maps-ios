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
        let maneuvers: [NavigationManeuver]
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
            let maneuvers = Self.anchor(leg.option.steps, onto: segments, grid: grid, range: range, routeID: route.id,
                                        legIndex: leg.index, finalLeg: legs.count == route.legs.count - 1)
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
        var candidates = Self.candidateSegments(near: fix.point, radius: radius, grid: grid).filter { range.contains($0) }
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

    private static func candidateSegments(near point: GeoPoint, radius: Double, grid: [Cell: [Int]]) -> Set<Int> {
        let origin = cell(point)
        let xMeters = 333.6 * max(0.01, cos(point.latitude * .pi / 180))
        let columns = min(30, 1 + Int(ceil(radius / xMeters)))
        let rows = 1 + Int(ceil(radius / 333.6))
        var result = Set<Int>()
        for y in -rows...rows {
            for x in -columns...columns {
                let longitude = (origin.longitude + x + longitudeCells) % longitudeCells
                result.formUnion(grid[Cell(latitude: origin.latitude + y, longitude: longitude)] ?? [])
            }
        }
        return result
    }

    private static func cell(_ point: GeoPoint) -> Cell {
        let latitude = min(latitudeCells - 1, max(0, Int((point.latitude + 90) / cellSize)))
        let longitude = min(longitudeCells - 1, max(0, Int((point.longitude + 180) / cellSize)))
        return Cell(latitude: latitude, longitude: longitude)
    }

    private static func anchor(_ steps: [RouteManeuver], onto segments: [Segment], grid: [Cell: [Int]], range: Range<Int>,
                               routeID: UUID, legIndex: Int, finalLeg: Bool) -> [NavigationManeuver] {
        let from = segments[range.lowerBound].start
        let to = segments[range.upperBound - 1].end
        var result: [NavigationManeuver] = []
        var cursor = range.lowerBound
        var expected: Double?
        var minimum = from
        for (stepIndex, step) in steps.enumerated() {
            guard let start = step.geometry.first else {
                // A missing shape cannot establish where the next step begins.
                expected = nil
                continue
            }
            var shapeLength = 0.0
            var distances = [0.0]
            for (a, b) in zip(step.geometry, step.geometry.dropFirst()) {
                shapeLength += a.distance(to: b)
                distances.append(shapeLength)
            }
            let sampleIndices = Set([step.geometry.count / 3, step.geometry.count * 2 / 3, step.geometry.count - 1])
                .filter { $0 > 0 }.sorted()
            var candidates: [(offset: Double, score: Double, segment: Int)] = []
            let nearby = candidateSegments(near: start, radius: 25, grid: grid).sorted()
            for index in nearby where index >= cursor && range.contains(index) {
                let segment = segments[index]
                let projection = NavigationMath.project(start, from: segment.a, to: segment.b)
                let offset = segment.start + projection.fraction * segment.length
                guard projection.distance <= 22, offset >= minimum - 3, offset + shapeLength <= to + 22 else { continue }
                let errors = sampleIndices.map { sampleIndex in
                    point(at: offset + distances[sampleIndex], in: segments, range: range)
                        .distance(to: step.geometry[sampleIndex])
                }
                guard (errors.max() ?? 0) <= 23 else { continue }
                let continuity = expected.map { min(abs(offset - $0), 250) * 0.12 } ?? 0
                let score = projection.distance + (errors.reduce(0, +) / Double(max(1, errors.count))) + continuity
                candidates.append((offset, score, index))
            }
            guard let best = candidates.min(by: { $0.score < $1.score }),
                  !candidates.contains(where: { abs($0.offset - best.offset) > 18 && $0.score < best.score + 5 }) else {
                expected = nil
                continue
            }
            let offset = max(minimum, best.offset)
            minimum = offset
            cursor = best.segment
            expected = min(to, offset + shapeLength)
            guard step.hasInstruction else { continue }
            if let previous = result.last, abs(previous.offset - offset) < 1, previous.instruction == step.instruction { continue }
            // A step instruction describes how to enter/follow its path. Compare the approach
            // and departure over several meters on each side, without sampling a later turn.
            let approachWindow = min(24, offset - from, result.last.map { (offset - $0.offset) * 0.6 } ?? 24)
            let departureWindow = min(24, to - offset, shapeLength * 0.8)
            var angle: Double?
            if approachWindow >= 7, departureWindow >= 7 {
                let before = point(at: offset - approachWindow, in: segments, range: range)
                let nearBefore = point(at: offset - 2, in: segments, range: range)
                let nearAfter = point(at: offset + 2, in: segments, range: range)
                let after = point(at: offset + departureWindow, in: segments, range: range)
                if before.distance(to: nearBefore) >= 4, nearAfter.distance(to: after) >= 4 {
                    angle = NavigationMath.delta(NavigationMath.bearing(before, nearBefore), NavigationMath.bearing(nearAfter, after))
                }
            }
            let shape = ManeuverResolver.Shape(angle: angle, circle: hasCircularArc(step.geometry, distances: distances))
            let location = point(at: offset, in: segments, range: range)
            result.append(ManeuverResolver.resolve(step, routeID: routeID, legIndex: legIndex, stepIndex: stepIndex,
                                                   location: location, offset: offset, shape: shape,
                                                   endsLeg: to - offset < 9, finalLeg: finalLeg))
        }
        return result
    }

    private static func hasCircularArc(_ shape: [GeoPoint], distances: [Double]) -> Bool {
        let indices = distances.indices.filter { distances[$0] <= 105 }
        let points = indices.map { shape[$0] }
        let bearings = zip(points, points.dropFirst()).compactMap { a, b in
            a.distance(to: b) >= 2 ? NavigationMath.bearing(a, b) : nil
        }
        let bends = zip(bearings, bearings.dropFirst()).map { NavigationMath.delta($0, $1) }
        let clockwise = bends.filter { (10...85).contains($0) }
        let counterclockwise = bends.filter { (-85 ... -10).contains($0) }
        return (clockwise.count >= 3 && clockwise.reduce(0, +) >= 105) ||
            (counterclockwise.count >= 3 && counterclockwise.reduce(0, +) <= -105)
    }

    private static func point(at offset: Double, in segments: [Segment], range: Range<Int>) -> GeoPoint {
        var low = range.lowerBound
        var high = range.upperBound - 1
        while low < high {
            let middle = (low + high) / 2
            if segments[middle].end < offset { low = middle + 1 } else { high = middle }
        }
        let segment = segments[low]
        return NavigationMath.interpolate(segment.a, segment.b, (offset - segment.start) / segment.length)
    }
}
