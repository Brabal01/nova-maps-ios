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

    private struct StepAlignment {
        let step: RouteManeuver
        let index: Int
        let start: Double
        let end: Double
        let outgoingArc: Bool
    }

    private static func anchor(_ steps: [RouteManeuver], onto segments: [Segment], grid: [Cell: [Int]], range: Range<Int>,
                               routeID: UUID, legIndex: Int, finalLeg: Bool) -> [NavigationManeuver] {
        let from = segments[range.lowerBound].start
        let to = segments[range.upperBound - 1].end
        var alignments: [StepAlignment] = []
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
            let end = min(to, offset + shapeLength)
            expected = end
            alignments.append(StepAlignment(step: step, index: stepIndex, start: offset, end: end,
                                             outgoingArc: hasCircularArc(step.geometry, distances: distances)))
        }

        let pairs = alignments.indices.compactMap { index -> (start: NavigationManeuver, end: NavigationManeuver)? in
            let alignment = alignments[index]
            let step = alignment.step
            guard step.hasInstruction else { return nil }
            let lower = index > 0 ? alignments[index - 1].start : from
            let upper = index + 1 < alignments.count ? alignments[index + 1].end : to
            func resolve(offset: Double, before: Double, after: Double, circle: Bool) -> NavigationManeuver {
                let shape = ManeuverResolver.Shape(angle: turnAngle(at: offset, from: before, through: after,
                                                                    in: segments, range: range), circle: circle)
                let location = point(at: offset, in: segments, range: range)
                return ManeuverResolver.resolve(step, routeID: routeID, legIndex: legIndex, stepIndex: alignment.index,
                                               location: location, offset: offset, shape: shape,
                                               endsLeg: to - offset < 9, finalLeg: finalLeg)
            }
            let start = resolve(offset: alignment.start, before: lower, after: alignment.end, circle: alignment.outgoingArc)
            let nextArc = index + 1 < alignments.count &&
                abs(alignments[index + 1].start - alignment.end) < 8 && alignments[index + 1].outgoingArc
            let end = resolve(offset: alignment.end, before: alignment.start, after: upper, circle: nextArc)
            return (start, end)
        }
        // Apple provides a step shape and text. The text may belong to either junction
        // bounding that shape. Use exclusive evidence from ordinary turns on this leg
        // to resolve cases where consecutive junctions have the same direction.
        let ordinaryTurns: Set<NavigationManeuver.Kind> = [.left, .right, .slightLeft, .slightRight, .sharpLeft, .sharpRight, .uTurn]
        var preference = 0
        for pair in pairs where pair.start.step.source == .appleDirections && pair.end.offset - pair.start.offset > 8 {
            let atStart = pair.start.confidence == .confirmed && ordinaryTurns.contains(pair.start.kind)
            let atEnd = pair.end.confidence == .confirmed && ordinaryTurns.contains(pair.end.kind)
            if atStart != atEnd { preference += atEnd ? 1 : -1 }
        }
        var result: [NavigationManeuver] = []
        for pair in pairs {
            let samePlace = pair.end.offset - pair.start.offset <= 3
            let confirmsStart = pair.start.confidence == .confirmed
            let confirmsEnd = pair.end.confidence == .confirmed
            var selected: NavigationManeuver
            if pair.end.kind == .destination || pair.end.kind == .waypoint {
                selected = pair.end
            } else if confirmsStart != confirmsEnd {
                selected = confirmsEnd ? pair.end : pair.start
            } else if samePlace || pair.start.step.source == .fixture || preference < 0 {
                selected = pair.start
            } else if preference > 0 {
                selected = pair.end
            } else {
                selected = pair.start
                if confirmsStart || pair.start.kind != .unknown || pair.end.kind != .unknown ||
                    pair.start.confidence == .providerOnly || pair.end.confidence == .providerOnly {
                    selected.kind = .unknown
                    selected.confidence = .conflict
                    selected.exitNumber = nil
                }
            }
            if let previous = result.last {
                guard selected.offset >= previous.offset else { continue }
                if abs(previous.offset - selected.offset) < 1, previous.instruction == selected.instruction { continue }
            }
            selected.stepStartOffset = pair.start.offset
            selected.stepEndOffset = pair.end.offset
            result.append(selected)
        }
        return result
    }

    private static func turnAngle(at offset: Double, from lower: Double, through upper: Double,
                                  in segments: [Segment], range: Range<Int>) -> Double? {
        let before = min(18, offset - lower)
        let after = min(18, upper - offset)
        guard before >= 7, after >= 7 else { return nil }
        let approach = point(at: offset - before, in: segments, range: range)
        let approachEdge = point(at: offset - 2, in: segments, range: range)
        let departureEdge = point(at: offset + 2, in: segments, range: range)
        let departure = point(at: offset + after, in: segments, range: range)
        guard approach.distance(to: approachEdge) >= 4, departureEdge.distance(to: departure) >= 4 else { return nil }
        return NavigationMath.delta(NavigationMath.bearing(approach, approachEdge),
                                    NavigationMath.bearing(departureEdge, departure))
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
