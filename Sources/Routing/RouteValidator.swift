import Foundation

enum RouteValidator {
    struct ValidationResult: Equatable, Sendable {
        let option: LegOption?
        let warnings: [String]
    }

    static func normalize(_ option: LegOption, start: GeoPoint, end: GeoPoint, rejectStraightLine: Bool = false) -> ValidationResult {
        guard option.distance.isFinite, option.distance >= 0,
              option.duration.isFinite, option.duration >= 0 else {
            return ValidationResult(option: nil, warnings: ["Non-finite route metrics"])
        }

        let cleanedGeometry = deduplicate(option.geometry)
        guard cleanedGeometry.count >= 2 else {
            return ValidationResult(option: nil, warnings: ["Insufficient route geometry points"])
        }

        let geometryLength = polylineLength(cleanedGeometry)
        guard geometryLength.isFinite, geometryLength >= 0.5 else {
            return ValidationResult(option: nil, warnings: ["Degenerate zero-length geometry"])
        }

        var warnings: [String] = []
        let straightLine = start.distance(to: end)
        if rejectStraightLine && straightLine > 250 && cleanedGeometry.count == 2 && option.transitLegs.isEmpty {
            return ValidationResult(option: nil, warnings: ["Rejected straight-line non-road geometry"])
        }

        if let first = cleanedGeometry.first, first.distance(to: start) > 2_500, option.transitLegs.isEmpty {
            warnings.append("Route origin snapped far from requested start")
        }
        if let last = cleanedGeometry.last, last.distance(to: end) > 2_500, option.transitLegs.isEmpty {
            warnings.append("Route destination snapped far from requested end")
        }

        let cleanedSteps = option.steps.map { step -> RouteManeuver in
            var copy = step
            let deduped = deduplicate(step.geometry)
            if !deduped.isEmpty {
                copy = RouteManeuver(
                    instruction: step.instruction,
                    notice: step.notice,
                    distance: max(0, step.distance.isFinite ? step.distance : 0),
                    geometry: deduped,
                    lanes: step.lanes,
                    source: step.source,
                    structuredKind: step.structuredKind,
                    maneuverPoint: step.maneuverPoint ?? deduped.first,
                    shapeIndex: step.shapeIndex,
                    exitNumber: step.exitNumber,
                    roadName: step.roadName,
                    roadRef: step.roadRef,
                    signpost: step.signpost,
                    duration: step.duration.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil },
                    roadAliases: step.roadAliases,
                    roadReferences: step.roadReferences,
                    beginRoadName: step.beginRoadName,
                    beginRoadRef: step.beginRoadRef,
                    beginRoadReference: step.beginRoadReference,
                    isHighway: step.isHighway,
                    isToll: step.isToll
                )
            }
            return copy
        }

        let normalizedDistance = option.distance > 0 ? option.distance : geometryLength
        let normalized = LegOption(
            name: option.name,
            distance: normalizedDistance,
            duration: option.duration,
            geometry: cleanedGeometry,
            steps: cleanedSteps,
            notices: option.notices,
            tolls: option.tolls,
            highways: option.highways,
            providerMetadata: option.providerMetadata,
            transitLegs: option.transitLegs
        )
        return ValidationResult(option: normalized, warnings: warnings)
    }

    static func deduplicate(_ points: [GeoPoint]) -> [GeoPoint] {
        var result: [GeoPoint] = []
        result.reserveCapacity(points.count)
        for point in points {
            guard point.latitude.isFinite, point.longitude.isFinite else { continue }
            if let last = result.last, last.distance(to: point) < 0.25 { continue }
            result.append(point)
        }
        if result.count == 1, let last = points.last, let first = result.first, first != last {
            result.append(last)
        }
        return result
    }

    static func polylineLength(_ points: [GeoPoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
    }
}
