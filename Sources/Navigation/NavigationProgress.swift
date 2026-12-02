import Foundation

enum NavigationDeviation: Equatable {
    case offRoute, oppositeDirection
}

struct DeviationDetector {
    private var offSince: Date?
    private var offCount = 0
    private var reverseOrigin: (time: Date, offset: Double)?
    private var lastReverseOffset: Double?
    private var reverseCount = 0

    mutating func update(_ fix: FilteredNavigationFix, match: NavigationMatch?,
                         profile: NavigationProfile) -> NavigationDeviation? {
        let trustworthy = fix.raw.accuracy <= profile.eventAccuracy
        let moving = (fix.speed ?? 0) >= (profile.walking ? 0.7 : 2.3)
        let disagreement = match.flatMap { match in
            fix.course.map { abs(NavigationMath.delta(match.bearing, $0)) }
        }
        let headingMargin = disagreement.map { $0 > 50 && $0 < 135 ? 0.9 : 1.0 } ?? 1
        let threshold = (profile.baseCorridor + min(26, fix.raw.accuracy * 1.12)) * headingMargin
        let distance = match?.distance ?? .infinity
        let time = fix.raw.time
        if trustworthy && moving && distance > threshold {
            offSince = offSince ?? time
            offCount += 1
        } else if !trustworthy || !moving || distance <= threshold * 0.77 {
            offSince = nil
            offCount = 0
        }

        if let offSince, offCount >= 3, time.timeIntervalSince(offSince) >= (profile.walking ? 5 : 4) {
            return .offRoute
        }

        if trustworthy, let match, match.reliable, let disagreement, disagreement >= 135,
           (fix.speed ?? 0) >= (profile.walking ? 1.0 : 4.0) {
            if let lastReverseOffset, match.offset > lastReverseOffset + 8 {
                reverseOrigin = nil
                reverseCount = 0
            }
            reverseOrigin = reverseOrigin ?? (time, match.offset)
            lastReverseOffset = match.offset
            reverseCount += 1
            if let origin = reverseOrigin, reverseCount >= 3,
               origin.offset - match.offset >= (profile.walking ? 15 : 28),
               time.timeIntervalSince(origin.time) >= (profile.walking ? 7 : 5) { return .oppositeDirection }
        } else {
            reverseOrigin = nil
            lastReverseOffset = nil
            reverseCount = 0
        }
        return nil
    }
}

struct NavigationProgress: Equatable {
    let legIndex: Int
    let offset: Double
    let previousDistance: Double
    let remainingDistance: Double
    let remainingTime: TimeInterval
    let waypointTime: TimeInterval
    let eta: Date
    let current: NavigationManeuver?
    let following: NavigationManeuver?
    let maneuverDistance: Double?
    let waypoint: RouteWaypoint
    let remainingStops: Int
    let reliable: Bool
}

struct NavigationUpdate {
    let position: GeoPoint
    let raw: GeoPoint
    let filtered: GeoPoint
    let heading: Double
    let speed: Double?
    let progress: NavigationProgress?
    let deviation: NavigationDeviation?
    let arrival: Arrival?

    enum Arrival: Equatable {
        case stop(Int), destination
    }
}

struct NavigationTracker {
    let profile: NavigationProfile
    let index: RouteGeometryIndex?
    let targets: [RouteWaypoint]
    let simulated: Bool
    private(set) var filter = NavigationLocationFilter()
    private var heading = NavigationHeading()
    private var detector = DeviationDetector()
    private var lastMatch: NavigationMatch?
    private var lastMatchTime: Date?
    private var lastOffset: Double = 0
    private var arrivalSince: Date?
    private var arrivalCount = 0
    private var leg = 0
    private var arrivalReported = false
    private var maneuverIndex = 0
    private var passageSamples = 0
    private var hasGuidanceFix = false

    init(mode: RouteMode, index: RouteGeometryIndex? = nil, targets: [RouteWaypoint] = [], simulated: Bool = false) {
        profile = NavigationProfile(mode: mode)
        self.index = index
        self.targets = targets
        self.simulated = simulated
    }

    var activeLeg: Int { leg }
    var offset: Double { lastOffset }
    var lastFix: FilteredNavigationFix? { filter.last }
    var hasNextLeg: Bool { index.map { $0.legs.indices.contains(leg + 1) } ?? false }

    mutating func receive(_ input: NavigationFix, now: Date, allowArrival: Bool = true) -> NavigationUpdate? {
        guard let fix = filter.accept(input, now: now, profile: profile, simulation: simulated) else { return nil }
        guard let index, index.legs.indices.contains(leg), targets.indices.contains(leg) else {
            return NavigationUpdate(position: fix.point, raw: input.point, filtered: fix.point,
                                    heading: heading.resolve(fix, matchedBearing: nil, profile: profile), speed: fix.speed,
                                    progress: nil, deviation: nil, arrival: nil)
        }

        let currentLeg = index.legs[leg]
        let elapsed = lastMatchTime.map { input.time.timeIntervalSince($0) } ?? 0
        let match = index.match(fix, leg: leg, previous: lastMatch, elapsed: elapsed, profile: profile)
        let deviation = detector.update(fix, match: match, profile: profile)
        let reliable = match?.reliable == true
        let opposed = match.flatMap { match in
            fix.course.map { abs(NavigationMath.delta(match.bearing, $0)) >= 120 }
        } == true && (fix.speed ?? 0) >= profile.courseSpeed
        let guidanceQuality = reliable && deviation == nil && !opposed && input.accuracy <= profile.eventAccuracy
        if let match, reliable, input.accuracy <= profile.eventAccuracy {
            lastMatch = match
            lastMatchTime = input.time
        }
        if let match, guidanceQuality {
            if !hasGuidanceFix || (fix.speed ?? 0) > 0.38 {
                updateManeuver(offset: match.offset, accuracy: input.accuracy, in: currentLeg)
                lastOffset = max(lastOffset, match.offset)
            }
        } else {
            passageSamples = 0
        }

        let arrival = allowArrival && guidanceQuality ? checkArrival(fix, match: match, currentLeg: currentLeg) : nil
        let progress = makeProgress(currentLeg, now: input.time, reliable: guidanceQuality)
        return NavigationUpdate(position: reliable ? match?.point ?? fix.point : fix.point,
                                raw: input.point, filtered: fix.point,
                                heading: heading.resolve(fix, matchedBearing: reliable ? match?.bearing : nil, profile: profile),
                                speed: fix.speed, progress: progress, deviation: deviation, arrival: arrival)
    }

    mutating func advance() -> Bool {
        guard let index, hasNextLeg else { return false }
        leg += 1
        lastOffset = index.legs[leg].from
        lastMatch = nil
        lastMatchTime = nil
        detector = DeviationDetector()
        arrivalSince = nil
        arrivalCount = 0
        arrivalReported = false
        maneuverIndex = 0
        passageSamples = 0
        hasGuidanceFix = false
        return true
    }

    private func makeProgress(_ active: RouteGeometryIndex.Leg, now: Date, reliable: Bool) -> NavigationProgress {
        let later = index.map { Array($0.legs.dropFirst(leg + 1)) } ?? []
        let length = max(1, active.to - active.from)
        let remainingFraction = min(1, max(0, (active.to - lastOffset) / length))
        let waypointTime = active.route.option.duration * remainingFraction
        let remainingTime = waypointTime + later.reduce(0) { $0 + $1.route.option.duration }
        let remainingDistance = active.route.option.distance * remainingFraction +
            later.reduce(0) { $0 + $1.route.option.distance }
        let traveled = (index?.legs.prefix(leg).reduce(0) { $0 + $1.route.option.distance } ?? 0) +
            active.route.option.distance * (1 - remainingFraction)
        let maneuvers = active.maneuvers.dropFirst(maneuverIndex)
        let current = maneuvers.first
        let following = maneuvers.dropFirst().first
        return NavigationProgress(legIndex: leg, offset: lastOffset, previousDistance: traveled,
                                  remainingDistance: remainingDistance, remainingTime: remainingTime,
                                  waypointTime: waypointTime, eta: now.addingTimeInterval(remainingTime),
                                  current: current, following: following,
                                  maneuverDistance: current.map { max(0, $0.offset - lastOffset) },
                                  waypoint: targets[leg], remainingStops: max(0, targets.count - leg - 1),
                                  reliable: reliable)
    }

    private mutating func updateManeuver(offset: Double, accuracy: Double, in leg: RouteGeometryIndex.Leg) {
        if !hasGuidanceFix {
            hasGuidanceFix = true
            maneuverIndex = leg.maneuvers.prefix { $0.offset + 18 < offset }.count
        }
        guard leg.maneuvers.indices.contains(maneuverIndex) else { return }
        let margin = min(profile.walking ? 5 : 10, max(3, accuracy * 0.65))
        let passed = leg.maneuvers.dropFirst(maneuverIndex).prefix { $0.offset + margin < offset }
        guard !passed.isEmpty else { passageSamples = 0; return }
        passageSamples += 1
        guard passageSamples >= 2 else { return }
        maneuverIndex += passed.count
        passageSamples = 0
    }

    private mutating func checkArrival(_ fix: FilteredNavigationFix, match: NavigationMatch?,
                                       currentLeg: RouteGeometryIndex.Leg) -> NavigationUpdate.Arrival? {
        guard !arrivalReported, let match, match.reliable, fix.raw.accuracy <= profile.eventAccuracy,
              currentLeg.to - match.offset <= (profile.walking ? 7 : 12),
              let target = targets[leg].point ?? currentLeg.route.option.geometry.last,
              fix.raw.point.distance(to: target) <= profile.arrivalRadius + min(9, fix.raw.accuracy * 0.45) else {
            arrivalSince = nil
            arrivalCount = 0
            return nil
        }
        arrivalSince = arrivalSince ?? fix.raw.time
        arrivalCount += 1
        guard arrivalCount >= 2, let arrivalSince, fix.raw.time.timeIntervalSince(arrivalSince) >= 1.2 else { return nil }
        arrivalReported = true
        return hasNextLeg ? .stop(leg) : .destination
    }
}

enum NavigationVoiceMode: String, CaseIterable, Codable {
    case full, alerts, muted
}

struct NavigationCuePolicy {
    private struct Key: Hashable {
        let route: UUID
        let maneuver: UUID
        let near: Bool
    }

    private var spoken: Set<Key> = []

    mutating func cue(route: UUID, progress: NavigationProgress, speed: Double?, walking: Bool,
                      mode: NavigationVoiceMode, units: DistanceUnits = .system, locale: Locale = .current) -> String? {
        guard mode != .muted, progress.reliable, let step = progress.current, step.routeID == route,
              let instruction = step.voiceInstruction, progress.offset <= step.offset + 2,
              let distance = progress.maneuverDistance else { return nil }
        let pace = max(speed ?? 0, walking ? 1.2 : 5)
        let near = distance <= min(walking ? 22 : 120, max(walking ? 14 : 42, pace * 3.2))
        let early = distance <= min(walking ? 75 : 590, max(walking ? 65 : 240, pace * 16))
        guard near || (early && mode == .full) else { return nil }
        let key = Key(route: route, maneuver: step.id, near: near)
        guard spoken.insert(key).inserted else { return nil }
        if near {
            spoken.insert(Key(route: route, maneuver: step.id, near: false))
            return instruction
        }
        let spokenDistance = NavigationValueFormatter.distance(distance, units: units, locale: locale, spoken: true)
        return String(localized: "In \(spokenDistance), \(instruction)", locale: locale)
    }
}
