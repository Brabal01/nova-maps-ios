import Foundation

struct NavigationMatch: Equatable, Sendable {
    let point: GeoPoint
    let offset: Double
    let distance: Double
    let bearing: Double
    let segment: Int
    let reliable: Bool
    var confidence: Double = 1.0
    var headingDelta: Double? = nil
    var isContested: Bool = false
    var withinPedestrianCorridor: Bool = false
    /// False when the candidate would require more travel than the elapsed time and reported
    /// speed can explain. A GPS jump must never advance confirmed route progress.
    var plausibleTravel: Bool = true
    var continuityFactor: Double = 1.0
}

/// Adaptive lateral tolerance model for pedestrian navigation (sidewalks, opposite side of wide roads, plazas)
/// while keeping tight divergence detection for genuine wrong turns.
enum PedestrianCorridorModel {
    static func corridorLimit(
        baseCorridor: Double,
        accuracy: Double,
        headingDelta: Double?,
        isProgressingForward: Bool
    ) -> Double {
        let clampedAccuracy = max(0, min(40, accuracy))
        if let headingDelta, headingDelta > 65 {
            // Sharp divergence (e.g. turning onto a cross street): tighten corridor for fast rerouting.
            return max(11.0, min(17.0, 9.5 + clampedAccuracy * 0.42))
        }
        let alignmentBonus: Double = if let headingDelta, headingDelta <= 45, isProgressingForward {
            4.5
        } else if isProgressingForward {
            2.0
        } else {
            0.0
        }
        let adaptive = max(baseCorridor, 14.0 + clampedAccuracy * 0.72) + alignmentBonus
        return min(32.0, adaptive)
    }
}

struct RouteGeometryIndex {
    struct Segment {
        let a: GeoPoint
        let b: GeoPoint
        let leg: Int
        let start: Double
        let length: Double
        let bearing: Double
        let startTime: TimeInterval
        let duration: TimeInterval

        var end: Double { start + length }
        var endTime: TimeInterval { startTime + duration }
    }

    struct Leg {
        let route: RouteLeg
        let from: Double
        let to: Double
        let segments: Range<Int>
        let maneuvers: [NavigationManeuver]
        let totalTime: TimeInterval
        let paintStart: Double
        let paintLength: Double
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
        var paintOffset: Double = 0

        for leg in route.legs {
            let first = segments.count
            let start = offset
            var rawSegments: [(a: GeoPoint, b: GeoPoint, start: Double, length: Double, bearing: Double)] = []
            var originalIndexToOffset: [Int: Double] = [0: offset]
            var paintLength = 0.0

            for (pointIdx, (a, b)) in zip(leg.option.geometry, leg.option.geometry.dropFirst()).enumerated() {
                let length = a.distance(to: b)
                guard length >= 0.25, length.isFinite else {
                    originalIndexToOffset[pointIdx + 1] = offset
                    continue
                }
                paintLength += length
                let count = min(5_000, max(1, Int(ceil(length / 145))))
                for part in 0..<count {
                    let p = NavigationMath.interpolate(a, b, Double(part) / Double(count))
                    let q = NavigationMath.interpolate(a, b, Double(part + 1) / Double(count))
                    let stepLength = p.distance(to: q)
                    rawSegments.append((p, q, offset, stepLength, NavigationMath.bearing(p, q)))
                    offset += stepLength
                }
                originalIndexToOffset[pointIdx + 1] = offset
            }
            guard !rawSegments.isEmpty else { return nil }

            let legLength = max(1, offset - start)
            let legDuration = max(0, leg.option.duration)
            let stepDurations = Self.buildStepTimeProfile(steps: leg.option.steps, legLength: legLength, legDuration: legDuration)

            var cumulativeTime: TimeInterval = 0
            for raw in rawSegments {
                let relativeMid = (raw.start - start) + raw.length * 0.5
                let rate = Self.secondsPerMeter(at: relativeMid, profile: stepDurations, fallback: legDuration / legLength)
                let segDuration = raw.length * rate
                let seg = Segment(
                    a: raw.a, b: raw.b, leg: leg.index,
                    start: raw.start, length: raw.length, bearing: raw.bearing,
                    startTime: cumulativeTime, duration: segDuration
                )
                let cells = Set([Self.cell(raw.a), Self.cell(raw.b), Self.cell(NavigationMath.interpolate(raw.a, raw.b, 0.5))])
                for cell in cells { grid[cell, default: []].append(segments.count) }
                segments.append(seg)
                cumulativeTime += segDuration
            }

            // Normalize cumulative segment durations so leg total matches provider duration exactly.
            if cumulativeTime > 0 && legDuration > 0 {
                let scale = legDuration / cumulativeTime
                var scaledTime: TimeInterval = 0
                for idx in first..<segments.count {
                    let s = segments[idx]
                    let d = s.duration * scale
                    segments[idx] = Segment(
                        a: s.a, b: s.b, leg: s.leg, start: s.start, length: s.length,
                        bearing: s.bearing, startTime: scaledTime, duration: d
                    )
                    scaledTime += d
                }
            }

            let range = first..<segments.count
            let maneuvers = Self.anchor(
                leg.option.steps, onto: segments, grid: grid, range: range,
                indexOffsets: originalIndexToOffset, routeID: route.id,
                legIndex: leg.index, finalLeg: legs.count == route.legs.count - 1
            )
            legs.append(Leg(route: leg, from: start, to: offset, segments: range, maneuvers: maneuvers, totalTime: legDuration,
                            paintStart: paintOffset, paintLength: paintLength))
            paintOffset += paintLength
        }

        guard !legs.isEmpty else { return nil }
        self.segments = segments
        self.legs = legs
        self.grid = grid
    }

    func remainingTime(in legIndex: Int, from offset: Double) -> TimeInterval {
        guard legs.indices.contains(legIndex) else { return 0 }
        let leg = legs[legIndex]
        if offset <= leg.from { return leg.totalTime }
        if offset >= leg.to { return 0 }
        guard let seg = segment(at: offset) else {
            let fraction = max(0, min(1, (leg.to - offset) / max(1, leg.to - leg.from)))
            return leg.totalTime * fraction
        }
        let segFrac = max(0, min(1, (offset - seg.start) / max(0.01, seg.length)))
        let elapsed = seg.startTime + seg.duration * segFrac
        return max(0, leg.totalTime - elapsed)
    }

    func match(_ fix: FilteredNavigationFix, leg: Int, previous: NavigationMatch?,
               elapsed: TimeInterval, profile: NavigationProfile) -> NavigationMatch? {
        guard legs.indices.contains(leg) else { return nil }
        let range = legs[leg].segments
        let radius = max(120, fix.raw.accuracy * 3)
        var candidates = Self.candidateSegments(near: fix.point, radius: radius, grid: grid).filter { range.contains($0) }
        if let previous, range.contains(previous.segment) {
            let start = max(range.lowerBound, previous.segment - 10)
            let end = min(range.upperBound, previous.segment + 24)
            candidates.formUnion(start..<end)
        }

        let moving = !fix.isStationary && (fix.speed ?? 0) >= profile.courseSpeed
        let effectiveCourse = profile.walking ? (fix.movementCourse ?? fix.course) : fix.course
        let course = moving ? effectiveCourse : (profile.walking ? fix.movementCourse : nil)
        let expectedTravel = max(0, elapsed) * max(fix.speed ?? 0, profile.walking ? 1.5 : profile.cycling ? 5 : 10)
        let continuity = max(45, expectedTravel + max(0, elapsed) * (profile.walking ? 3 : 8) + fix.raw.accuracy * 2)

        var ranked: [(match: NavigationMatch, score: Double)] = []
        ranked.reserveCapacity(candidates.count)

        for index in candidates {
            let segment = segments[index]
            let projection = NavigationMath.project(fix.point, from: segment.a, to: segment.b)
            let offset = segment.start + projection.fraction * segment.length

            // True directed heading penalty (0..180 deg). Opposite carriageway / return leg is strongly penalized.
            let headingDelta: Double?
            let directionalPenalty: Double
            if let course {
                let diff = abs(NavigationMath.delta(course, segment.bearing))
                headingDelta = diff
                if diff <= 35 {
                    directionalPenalty = diff * 0.18
                } else if diff <= 85 {
                    directionalPenalty = 6.3 + (diff - 35) * 0.55
                } else {
                    directionalPenalty = 33.8 + (diff - 85) * 1.10
                }
            } else {
                headingDelta = nil
                directionalPenalty = 0
            }

            // Continuity & forward-progression hysteresis to handle self-crossing & out-and-back routes.
            let continuityPenalty: Double
            let plausibleTravel: Bool
            if let previous {
                let deltaOffset = offset - previous.offset
                if deltaOffset < -12 {
                    // Penalize jumping backwards unless clearly moving that way.
                    continuityPenalty = min(140, abs(deltaOffset) * 0.45)
                } else {
                    let gap = max(0, deltaOffset - continuity)
                    continuityPenalty = gap * 1.1
                }
                let expected = max(0, elapsed) * max(fix.speed ?? 0, profile.walking ? 1.5 : profile.cycling ? 5 : 10)
                let maximum = expected + max(55, fix.raw.accuracy * 2.5)
                plausibleTravel = deltaOffset <= maximum
            } else {
                let gap = max(0, abs(offset - legs[leg].from) - continuity)
                continuityPenalty = gap * 0.14
                plausibleTravel = true
            }

            // A geographically near future segment must not win merely because the route crosses
            // itself or runs on a parallel carriageway. The penalty keeps a plausible candidate
            // ahead of an implausible one, while the final reliability check still rejects it.
            let plausibilityPenalty: Double
            if let previous, !plausibleTravel {
                let expected = max(0, elapsed) * max(fix.speed ?? 0, profile.walking ? 1.5 : profile.cycling ? 5 : 10)
                let maximum = expected + max(55, fix.raw.accuracy * 2.5)
                plausibilityPenalty = 120 + max(0, offset - previous.offset - maximum) * 0.8
            } else {
                plausibilityPenalty = 0
            }

            let score = projection.distance + directionalPenalty + continuityPenalty + plausibilityPenalty
            let match = NavigationMatch(
                point: NavigationMath.interpolate(segment.a, segment.b, projection.fraction),
                offset: offset,
                distance: projection.distance,
                bearing: segment.bearing,
                segment: index,
                reliable: false,
                confidence: 0,
                headingDelta: headingDelta,
                isContested: false,
                plausibleTravel: plausibleTravel
            )
            ranked.append((match, score))
        }

        guard let best = ranked.min(by: { $0.score < $1.score }) else { return nil }
        let match = best.match
        let contested = ranked.contains {
            abs($0.match.offset - match.offset) > 80 &&
                $0.score - best.score < max(8, fix.raw.accuracy * 0.35)
        }
        let isProgressingForward = previous.map { match.offset >= $0.offset - 4 } ?? true
        let corridorLimit: Double
        if profile.walking {
            corridorLimit = PedestrianCorridorModel.corridorLimit(
                baseCorridor: profile.baseCorridor,
                accuracy: fix.raw.accuracy,
                headingDelta: match.headingDelta,
                isProgressingForward: isProgressingForward
            )
        } else {
            corridorLimit = max(profile.baseCorridor * 0.80, fix.raw.accuracy * 0.85)
        }
        let grounded = match.distance <= corridorLimit
        let continuous = previous.map { abs(match.offset - $0.offset) <= continuity + 42 } ?? true
        let headingAcceptable = match.headingDelta.map { $0 < 105 } ?? true
        let isReliable = grounded && continuous && !contested && headingAcceptable && match.plausibleTravel
        let withinPedestrianCorridor = profile.walking && isReliable && match.distance > 4.5

        // Compute normalized confidence score in 0...1. Continuity is part of confidence so a
        // weak but geometrically close match cannot masquerade as a trustworthy route position.
        let distFactor = max(0, min(1, 1 - match.distance / max(1, corridorLimit * 1.5)))
        let headingFactor = match.headingDelta.map { max(0, min(1, 1 - $0 / 135)) } ?? 0.85
        let contestFactor = contested ? 0.45 : 1.0
        let continuityFactor = match.plausibleTravel ? 1.0 : 0.2
        let confidence = max(0, min(1, distFactor * headingFactor * contestFactor * continuityFactor))

        return NavigationMatch(
            point: match.point,
            offset: match.offset,
            distance: match.distance,
            bearing: match.bearing,
            segment: match.segment,
            reliable: isReliable,
            confidence: confidence,
            headingDelta: match.headingDelta,
            isContested: contested,
            withinPedestrianCorridor: withinPedestrianCorridor,
            plausibleTravel: match.plausibleTravel,
            continuityFactor: continuityFactor
        )
    }

    func resolvedRoundabout(_ maneuver: NavigationManeuver, topology: RoadGraph?) -> NavigationManeuver {
        guard let details = maneuver.roundabout, details.exitNumber == nil else { return maneuver }
        guard let topology else {
            var unresolved = maneuver
            unresolved.roundabout = details.resolving(reason: details.unresolvedReason ?? "topologyUnavailable",
                                                      topologyAvailable: false, candidateExitCount: nil)
            return unresolved
        }
        guard maneuver.step.structuredKind == .roundaboutEnter,
              maneuver.step.source == .valhalla || maneuver.step.source == .osrm,
              let leg = legs.first(where: { $0.route.index == maneuver.legIndex }),
              [.valhalla, .osrm].contains(leg.route.option.providerMetadata.provider),
              GlobalRegionEngine.profile(at: maneuver.location).countryCode != nil,
              let index = leg.maneuvers.firstIndex(where: { $0.id == maneuver.id }) else {
            var unresolved = maneuver
            unresolved.roundabout = details.resolving(reason: "topologyNotEligible",
                                                      topologyAvailable: true, candidateExitCount: nil)
            return unresolved
        }
        let topologyAge = max(0, Int(Date().timeIntervalSince(topology.fetchedAt).rounded()))
        let next = leg.maneuvers.dropFirst(index + 1).first
        let departureOffset = next?.step.structuredKind == .roundaboutExit ? next?.offset : maneuver.stepEndOffset
        guard let departureOffset, departureOffset >= maneuver.offset,
              maneuver.offset - 12 >= leg.from, departureOffset + 12 <= leg.to,
              let entry = position(at: maneuver.offset), let departure = position(at: departureOffset),
              let before = position(at: maneuver.offset - 12), let after = position(at: departureOffset + 12) else {
            var unresolved = maneuver
            unresolved.roundabout = details.resolving(reason: "topologyRoutePositionsUnavailable",
                                                      topologyAvailable: true, candidateExitCount: nil,
                                                      topologyAgeSeconds: topologyAge)
            return unresolved
        }
        let result = RoundaboutResolver.countExitResult(
            in: topology, entryPoint: entry, departurePoint: departure, drivingSide: details.drivingSide,
            approachBearing: NavigationMath.bearing(before, entry),
            departureBearing: NavigationMath.bearing(departure, after)
        )
        guard let exit = result.exitNumber else {
            var unresolved = maneuver
            unresolved.roundabout = details.resolving(reason: result.reason,
                                                      topologyAvailable: true,
                                                      candidateExitCount: result.candidateExits,
                                                      topologyAgeSeconds: topologyAge)
            return unresolved
        }

        let turnAngle = NavigationMath.delta(NavigationMath.bearing(before, entry), NavigationMath.bearing(departure, after))
        var verified = maneuver
        verified.exitNumber = exit
        verified.roadName = next?.step.structuredKind == .roundaboutExit ? (next?.roadName ?? maneuver.roadName) : maneuver.roadName
        verified.roundabout = RoundaboutResolver.resolveDetails(
            exitNumber: exit, turnAngleDegrees: turnAngle, location: maneuver.location,
            drivingSideOverride: details.drivingSide, kind: entry == departure ? .mini : details.kind,
            confidence: .topologyVerified
        ).resolving(reason: nil, topologyAvailable: true, candidateExitCount: result.candidateExits,
                    topologyAgeSeconds: topologyAge)
        return verified
    }

    /// Roundabout maneuvers ahead of the current route offset, used only to warm independent
    /// topology tiles during active OSRM/Valhalla guidance. Never used for Apple route data.
    func roundaboutManeuvers(aheadOf offset: Double, within distance: Double = 3_000) -> [NavigationManeuver] {
        guard distance.isFinite, distance > 0 else { return [] }
        return legs.flatMap(\.maneuvers)
            .filter { $0.kind == .roundabout && $0.offset >= offset && $0.offset <= offset + distance }
            .sorted { $0.offset < $1.offset }
    }

    func paintOffset(at offset: Double) -> Double {
        guard let leg = legs.first(where: { $0.to >= offset }) ?? legs.last, leg.to > leg.from else { return 0 }
        let fraction = min(1, max(0, (offset - leg.from) / (leg.to - leg.from)))
        return leg.paintStart + fraction * leg.paintLength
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

    private static func buildStepTimeProfile(steps: [RouteManeuver], legLength: Double, legDuration: TimeInterval) -> [(endOffset: Double, rate: Double)] {
        var cursor = 0.0
        var profile: [(Double, Double)] = []
        let fallbackRate = legDuration / max(1, legLength)
        for step in steps where step.distance > 1 {
            let rate: Double
            if let duration = step.duration, duration > 0 {
                rate = min(max(duration / step.distance, 0.015), 2.5)
            } else {
                rate = fallbackRate
            }
            cursor += step.distance
            profile.append((cursor, rate))
        }
        return profile
    }

    private static func secondsPerMeter(at offset: Double, profile: [(endOffset: Double, rate: Double)], fallback: Double) -> Double {
        for entry in profile where offset <= entry.endOffset {
            return entry.rate
        }
        return fallback
    }

    private static func candidateSegments(near point: GeoPoint, radius: Double, grid: [Cell: [Int]]) -> Set<Int> {
        guard radius.isFinite, radius >= 0 else { return [] }
        let safeRadius = min(25_000, radius)
        let origin = cell(point)
        let xMeters = max(1.0, 333.6 * max(0.01, cos(point.latitude * .pi / 180)))
        let columns = min(30, 1 + Int(ceil(safeRadius / xMeters)))
        let rows = min(200, 1 + Int(ceil(safeRadius / 333.6)))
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
                               indexOffsets: [Int: Double], routeID: UUID, legIndex: Int, finalLeg: Bool) -> [NavigationManeuver] {
        let from = segments[range.lowerBound].start
        let to = segments[range.upperBound - 1].end

        // Structured providers (Valhalla / OSRM / Transitous) supply exact maneuver coordinates or shape indices.
        if steps.contains(where: { $0.structuredKind != nil }) {
            return anchorStructured(steps, onto: segments, grid: grid, range: range,
                                    indexOffsets: indexOffsets, from: from, to: to,
                                    routeID: routeID, legIndex: legIndex, finalLeg: finalLeg)
        }

        var alignments: [StepAlignment] = []
        var cursor = range.lowerBound
        var expected: Double?
        var minimum = from
        for (stepIndex, step) in steps.enumerated() {
            guard let start = step.geometry.first else {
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
            } else if confirmsStart && confirmsEnd {
                // Both boundaries confirm the same direction: choose start so guidance fires in time.
                selected = pair.start
            } else if pair.start.confidence == .providerOnly {
                selected = pair.start
            } else {
                selected = pair.start
                if pair.start.kind != .unknown || pair.end.kind != .unknown {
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

    private static func anchorStructured(_ steps: [RouteManeuver], onto segments: [Segment], grid: [Cell: [Int]],
                                         range: Range<Int>, indexOffsets: [Int: Double], from: Double, to: Double,
                                         routeID: UUID, legIndex: Int, finalLeg: Bool) -> [NavigationManeuver] {
        var result: [NavigationManeuver] = []
        var minimum = from
        for (stepIndex, step) in steps.enumerated() where step.hasInstruction {
            let resolvedOffset: Double
            if let shapeIndex = step.shapeIndex, let exact = indexOffsets[shapeIndex] {
                resolvedOffset = max(minimum, min(to, exact))
            } else if let anchorPoint = step.maneuverPoint ?? step.geometry.first {
                let nearby = candidateSegments(near: anchorPoint, radius: 35, grid: grid).filter { range.contains($0) }
                let best = nearby.compactMap { idx -> (offset: Double, dist: Double)? in
                    let seg = segments[idx]
                    let proj = NavigationMath.project(anchorPoint, from: seg.a, to: seg.b)
                    let off = seg.start + proj.fraction * seg.length
                    guard off >= minimum - 5 else { return nil }
                    return (off, proj.distance)
                }.min(by: { $0.dist < $1.dist })
                resolvedOffset = max(minimum, min(to, best?.offset ?? minimum))
            } else {
                resolvedOffset = minimum
            }
            minimum = resolvedOffset
            let location = point(at: resolvedOffset, in: segments, range: range)
            let endsLeg = (to - resolvedOffset) < 12 || stepIndex == steps.count - 1
            let stepEnd = min(to, resolvedOffset + step.distance)
            var roundaboutAngle: Double?
            if step.structuredKind == .roundaboutEnter, resolvedOffset - from >= 12 {
                let next = steps.dropFirst(stepIndex + 1).first
                let exitOffset = (next?.structuredKind == .roundaboutExit ? next?.shapeIndex.flatMap { indexOffsets[$0] } : nil)
                    ?? stepEnd
                if exitOffset >= resolvedOffset, to - exitOffset >= 12 {
                    let before = point(at: resolvedOffset - 12, in: segments, range: range)
                    let exit = point(at: exitOffset, in: segments, range: range)
                    let after = point(at: exitOffset + 12, in: segments, range: range)
                    roundaboutAngle = NavigationMath.delta(NavigationMath.bearing(before, location), NavigationMath.bearing(exit, after))
                }
            }
            var maneuver = ManeuverResolver.resolve(
                step, routeID: routeID, legIndex: legIndex, stepIndex: stepIndex,
                location: location, offset: resolvedOffset, shape: .init(angle: roundaboutAngle, circle: false),
                endsLeg: endsLeg, finalLeg: finalLeg
            )
            maneuver.stepStartOffset = resolvedOffset
            maneuver.stepEndOffset = stepEnd
            result.append(maneuver)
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
