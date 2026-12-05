import Foundation

enum NavigationDeviation: Equatable, Sendable {
    case offRoute, oppositeDirection
}

enum OffRouteState: String, Equatable, Sendable {
    case onRoute, uncertain, likelyOffRoute, confirmedOffRoute, recalculating, returnedToRoute
}

struct DeviationDetector {
    private var offSince: Date?
    private var offCount = 0
    private var previousDistance: Double?
    private var increasingCount = 0
    private var reverseOrigin: (time: Date, offset: Double)?
    private var lastReverseOffset: Double?
    private var reverseCount = 0
    private var wasOffRoute = false
    private(set) var state: OffRouteState = .onRoute
    private(set) var lastRerouteReason: String?
    private(set) var lastSuppressedReason: String?

    mutating func update(_ fix: FilteredNavigationFix, match: NavigationMatch?,
                         profile: NavigationProfile,
                         upcoming: NavigationManeuver? = nil,
                         upcomingDistance: Double? = nil) -> NavigationDeviation? {
        lastRerouteReason = nil
        lastSuppressedReason = nil
        let trustworthy = fix.raw.accuracy <= profile.eventAccuracy
        let moving = !fix.isStationary && (fix.speed ?? 0) >= (profile.walking ? 0.65 : profile.cycling ? 1.5 : 2.3)
        // In pedestrian mode, derive movement direction from GPS trajectory (never raw phone compass orientation).
        let travelCourse = profile.walking ? (fix.movementCourse ?? fix.course) : fix.course
        let disagreement = match.flatMap { match in
            travelCourse.map { abs(NavigationMath.delta(match.bearing, $0)) }
        }
        let headingMargin: Double = if let disagreement {
            if disagreement > 55 && disagreement < 135 {
                profile.walking ? 0.62 : 0.85
            } else {
                1.0
            }
        } else {
            1.0
        }
        let threshold: Double
        if profile.walking {
            let adaptiveCorridor = PedestrianCorridorModel.corridorLimit(
                baseCorridor: profile.baseCorridor,
                accuracy: fix.raw.accuracy,
                headingDelta: disagreement,
                isProgressingForward: match?.reliable == true
            )
            threshold = adaptiveCorridor * headingMargin
        } else {
            threshold = (profile.baseCorridor + min(26, fix.raw.accuracy * 1.12)) * headingMargin
        }
        let distance = match?.distance ?? .infinity
        let time = fix.raw.time

        if !trustworthy {
            state = .uncertain
            offSince = nil
            offCount = 0
            increasingCount = 0
            previousDistance = nil
            lastSuppressedReason = "reducedGPSAccuracy"
            return nil
        }

        // Pedestrian corridor protection: parallel walking on a sidewalk or opposite side of road
        // in the right direction never triggers false off-route.
        if profile.walking, let match, match.withinPedestrianCorridor,
           (disagreement == nil || (disagreement ?? 0) <= 55),
           distance <= threshold {
            state = .onRoute
            offSince = nil
            offCount = 0
            increasingCount = 0
            previousDistance = nil
            lastSuppressedReason = "withinPedestrianCorridor"
            return nil
        }

        if moving && distance > threshold {
            if let prev = previousDistance, distance > prev + 1.5 {
                increasingCount += 1
            } else {
                increasingCount = 0
            }
            previousDistance = distance
            offSince = offSince ?? time
            offCount += 1
            state = .likelyOffRoute
        } else if !moving || distance <= threshold * 0.77 {
            if wasOffRoute && distance <= threshold * 0.77 && match?.reliable == true {
                state = .returnedToRoute
                wasOffRoute = false
            } else {
                state = match?.reliable == true ? .onRoute : .uncertain
            }
            offSince = nil
            offCount = 0
            increasingCount = 0
            previousDistance = nil
        } else {
            state = .uncertain
        }

        // Faster roads need a shorter confirmation window: at 130 km/h four seconds is already
        // ~145 m past the turn. The three-sample requirement still prevents a single bad fix from
        // triggering a reroute. Slow urban traffic keeps the conservative window.
        let movingSpeed = fix.speed ?? 0
        let requiredDuration: TimeInterval = profile.walking ? 4.5
            : profile.cycling ? 4.5
            : (movingSpeed >= 22 ? 3.0 : 4.0)
        let fastDivergence = increasingCount >= 2 && distance > threshold * 1.45
        if let offSince, offCount >= 3, (time.timeIntervalSince(offSince) >= requiredDuration || fastDivergence) {
            state = .confirmedOffRoute
            wasOffRoute = true
            let passedManeuver = upcoming.flatMap { maneuver in
                match.map { $0.offset > maneuver.offset + 8 }
            } ?? false
            let likelyMissedTurn = passedManeuver || (upcomingDistance ?? .infinity) < 12
            lastRerouteReason = fastDivergence ? "fastDivergence"
                : likelyMissedTurn ? "missedTurn"
                : "lateralOffRoute"
            return .offRoute
        }

        if let match, let disagreement, disagreement >= 135,
           (fix.speed ?? 0) >= (profile.walking ? 0.95 : profile.cycling ? 2.5 : 4.0) {
            if let lastReverseOffset, match.offset > lastReverseOffset + 8 {
                reverseOrigin = nil
                reverseCount = 0
            }
            reverseOrigin = reverseOrigin ?? (time, match.offset)
            lastReverseOffset = match.offset
            reverseCount += 1
            if let origin = reverseOrigin, reverseCount >= 3,
               origin.offset - match.offset >= (profile.walking ? 14 : profile.cycling ? 20 : 28),
               time.timeIntervalSince(origin.time) >= (profile.walking ? 6 : 5) {
                state = .confirmedOffRoute
                wasOffRoute = true
                lastRerouteReason = "oppositeDirection"
                return .oppositeDirection
            }
        } else {
            reverseOrigin = nil
            lastReverseOffset = nil
            reverseCount = 0
        }
        return nil
    }
}

struct NavigationProgress: Equatable, Sendable {
    let legIndex: Int
    let offset: Double
    let previousDistance: Double
    let remainingDistance: Double
    let remainingTime: TimeInterval
    let waypointTime: TimeInterval
    let eta: Date
    var current: NavigationManeuver?
    var following: NavigationManeuver?
    let maneuverDistance: Double?
    let waypoint: RouteWaypoint
    let remainingStops: Int
    let reliable: Bool
    var matchConfidence: Double = 1.0
    var distanceFromRoute: Double = 0
    var offRouteState: OffRouteState = .onRoute
    var currentSegment: Int? = nil
    var maneuverChangeReason: String? = nil
    var gpsValidity: GPSValidityState = .valid
    var gpsQuality: NavigationGPSQuality = .reliable
    var routeMatchState: RouteMatchState = .onRoute
    var rerouteReason: String? = nil
    var rerouteSuppressedReason: String? = nil
    var matchingStrategy: String = "standard"
    /// Maneuver-associated OSM lanes computed from the current road graph. This is never a
    /// current-road fallback: the resolver must establish the approach/departure connection.
    var contextualLanes: LaneGuidance? = nil
    /// Contextual straight-through lanes for a verified junction that is not a canonical maneuver.
    var straightThroughLanes: LaneGuidance? = nil
    var straightThroughDistance: Double? = nil
    var straightThroughContextID: String? = nil
    var laneTimingMultiplier: Double = 1.0

    var activeLaneDistance: Double? {
        guard let lanes = activeLanes else { return nil }
        if let contextID = lanes.contextID, contextID == straightThroughContextID {
            return straightThroughDistance
        }
        return maneuverDistance
    }

    var activeLanes: LaneGuidance? {
        guard reliable, let current, let distance = maneuverDistance,
              ![.stale, .estimated, .unavailable].contains(gpsQuality) else { return nil }
        // Provider-native lanes are attached to the maneuver step. Independent OSM lanes must
        // carry the exact maneuver identity before they are allowed onto the live HUD. A
        // current-road layout has no maneuver identity and therefore cannot appear here.
        var candidates: [(lanes: LaneGuidance, distance: Double)] = []
        if let native = current.lanes {
            candidates.append((native, distance))
        }
        if let contextual = contextualLanes, contextual.maneuverID == current.id {
            candidates.append((contextual, distance))
        }
        if let straight = straightThroughLanes,
           let contextID = straight.contextID,
           contextID == straightThroughContextID,
           let straightDistance = straightThroughDistance {
            candidates.append((straight, straightDistance))
        }
        // A nearer straight-through junction outranks a farther canonical maneuver. Ties keep
        // the canonical/provider-native candidate because it was appended first.
        guard let selected = candidates.min(by: { $0.distance < $1.distance }) else { return nil }
        let lanes = selected.lanes
        let lead = selected.distance
        guard lanes.hasKnownMovement || lanes.hasRecommendation else { return nil }
        let maxLead = (lanes.appliesBeforeMeters ?? 350) * max(0.5, min(1.6, laneTimingMultiplier))
        guard lead <= maxLead && lead >= 0 else { return nil }
        return lanes
    }
}

struct NavigationUpdate: Equatable, Sendable {
    let position: GeoPoint
    let raw: GeoPoint
    let filtered: GeoPoint
    let heading: Double
    let speed: Double?
    let progress: NavigationProgress?
    let deviation: NavigationDeviation?
    let arrival: Arrival?
    var isEstimated: Bool = false
    var compass: Double? = nil
    var horizontalAccuracy: Double? = nil
    var gpsQuality: NavigationGPSQuality = .reliable

    enum Arrival: Equatable, Sendable {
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
    private var smoothedRemainingTime: TimeInterval?
    private var backwardSamples = 0
    private var arrivalSince: Date?
    private var arrivalCount = 0
    private var leg = 0
    private var arrivalReported = false
    private var maneuverIndex = 0
    private var passageSamples = 0
    private var hasGuidanceFix = false
    private var lastChangeReason: String?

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
    var offRouteState: OffRouteState { detector.state }

    mutating func receive(_ input: NavigationFix, now: Date, allowArrival: Bool = true) -> NavigationUpdate? {
        guard let fix = filter.accept(input, now: now, profile: profile, simulation: simulated) else { return nil }
        guard let index, index.legs.indices.contains(leg), targets.indices.contains(leg) else {
            let quality = NavigationGPSQuality.evaluate(
                accuracy: input.accuracy, fixAge: max(0, now.timeIntervalSince(input.time)),
                approximate: false, estimated: false, profile: profile
            )
            return NavigationUpdate(position: fix.point, raw: input.point, filtered: fix.point,
                                    heading: heading.resolve(fix, matchedBearing: nil, profile: profile), speed: fix.speed,
                                    progress: nil, deviation: nil, arrival: nil, compass: input.compass,
                                    gpsQuality: quality)
        }

        let currentLeg = index.legs[leg]
        let elapsed = lastMatchTime.map { input.time.timeIntervalSince($0) } ?? 0
        let upcomingManeuver = currentLeg.maneuvers.dropFirst(maneuverIndex).first
        let upcomingDistance = upcomingManeuver.map { max(0, $0.offset - lastOffset) }
        let match = index.match(fix, leg: leg, previous: lastMatch, elapsed: elapsed, profile: profile)
        let deviation = detector.update(fix, match: match, profile: profile,
                                        upcoming: upcomingManeuver, upcomingDistance: upcomingDistance)
        let reliable = match?.reliable == true
        let plausible = match?.plausibleTravel ?? true
        let travelCourse = profile.walking ? (fix.movementCourse ?? fix.course) : fix.course
        let opposed = match.flatMap { match in
            travelCourse.map { abs(NavigationMath.delta(match.bearing, $0)) >= 120 }
        } == true && (fix.speed ?? 0) >= profile.courseSpeed
        let gpsQuality = NavigationGPSQuality.evaluate(
            accuracy: input.accuracy,
            fixAge: max(0, now.timeIntervalSince(input.time)),
            approximate: false,
            estimated: false,
            profile: profile
        )
        let gpsValidity: GPSValidityState
        switch gpsQuality {
        case .reliable: gpsValidity = .valid
        case .reducedAccuracy, .approximate, .estimated: gpsValidity = .reducedAccuracy
        case .stale: gpsValidity = .stale
        case .unavailable: gpsValidity = .unavailable
        }
        let guidanceQuality = reliable && plausible && deviation == nil && !opposed && input.accuracy <= profile.eventAccuracy

        if let match, reliable, plausible, input.accuracy <= profile.eventAccuracy {
            lastMatch = match
            lastMatchTime = input.time
        }

        lastChangeReason = nil
        if reliable && !plausible {
            lastChangeReason = "implausibleProgressJump"
        }
        if let match, guidanceQuality {
            let moving = !hasGuidanceFix || !fix.isStationary || (fix.speed ?? 0) > 0.38
            if moving {
                if match.offset >= lastOffset - 3 {
                    backwardSamples = 0
                    lastOffset = max(lastOffset, match.offset)
                } else if lastOffset - match.offset > 20 && match.confidence >= 0.72 {
                    // Allow controlled backward re-anchor if 3 consecutive high-confidence matches agree.
                    backwardSamples += 1
                    if backwardSamples >= 3 {
                        lastOffset = match.offset
                        backwardSamples = 0
                        maneuverIndex = currentLeg.maneuvers.prefix { $0.offset + 12 < lastOffset }.count
                        lastChangeReason = "reanchoredBackward"
                    }
                }
                updateManeuver(offset: lastOffset, fix: fix, in: currentLeg)
            }
        } else {
            passageSamples = 0
            backwardSamples = 0
        }

        let arrival = allowArrival && guidanceQuality ? checkArrival(fix, match: match, currentLeg: currentLeg) : nil
        let routeMatchState: RouteMatchState
        if deviation != nil || detector.state == .confirmedOffRoute {
            routeMatchState = .confirmedOffRoute
        } else if detector.state == .likelyOffRoute {
            routeMatchState = .temporaryDeviation
        } else if !plausible {
            routeMatchState = .matchingUncertain
        } else if match?.withinPedestrianCorridor == true && guidanceQuality {
            routeMatchState = .withinPedestrianCorridor
        } else if guidanceQuality {
            routeMatchState = .onRoute
        } else {
            routeMatchState = .matchingUncertain
        }
        let progress = makeProgress(currentLeg, now: input.time, reliable: guidanceQuality, match: match,
                                    gpsValidity: gpsValidity, gpsQuality: gpsQuality,
                                    routeMatchState: routeMatchState)
        // Protect true user position while walking: show true filtered GPS position on the sidewalk
        // rather than forcibly snapping the pedestrian marker onto the vehicle road centerline.
        let presentedPosition: GeoPoint = profile.walking
            ? fix.point
            : (reliable ? match?.point ?? fix.point : fix.point)
        return NavigationUpdate(
            position: presentedPosition,
            raw: input.point,
            filtered: fix.point,
            heading: heading.resolve(fix, matchedBearing: reliable ? match?.bearing : nil, profile: profile),
            speed: fix.speed,
            progress: progress,
            deviation: deviation,
            arrival: arrival,
            isEstimated: false,
            compass: input.compass,
            horizontalAccuracy: input.accuracy,
            gpsQuality: gpsQuality
        )
    }

    /// Display-only dead reckoning for a short GPS outage. The returned point must never be used
    /// to advance confirmed progress, trigger maneuvers, complete a waypoint or finish a section.
    func estimatedDisplayPosition(at time: Date) -> (point: GeoPoint, heading: Double?)? {
        guard let last = filter.last,
              let point = filter.estimatedPosition(at: time, profile: profile) else { return nil }
        return (point, heading.value ?? last.course)
    }

    mutating func advance() -> Bool {
        guard let index, hasNextLeg else { return false }
        leg += 1
        lastOffset = index.legs[leg].from
        lastMatch = nil
        lastMatchTime = nil
        smoothedRemainingTime = nil
        backwardSamples = 0
        detector = DeviationDetector()
        arrivalSince = nil
        arrivalCount = 0
        arrivalReported = false
        maneuverIndex = 0
        passageSamples = 0
        hasGuidanceFix = false
        lastChangeReason = "legAdvanced"
        return true
    }

    private mutating func makeProgress(_ active: RouteGeometryIndex.Leg, now: Date, reliable: Bool,
                                       match: NavigationMatch?, gpsValidity: GPSValidityState,
                                       gpsQuality: NavigationGPSQuality,
                                       routeMatchState: RouteMatchState) -> NavigationProgress {
        let later = index.map { Array($0.legs.dropFirst(leg + 1)) } ?? []
        let length = max(1, active.to - active.from)
        let remainingFraction = min(1, max(0, (active.to - lastOffset) / length))

        // Non-linear remaining time from per-segment cumulative duration table.
        let rawWaypointTime = index?.remainingTime(in: leg, from: lastOffset) ?? (active.route.option.duration * remainingFraction)
        let rawRemainingTime = rawWaypointTime + later.reduce(0) { $0 + $1.route.option.duration }
        let finalRemainingTime: TimeInterval
        if let previous = smoothedRemainingTime, abs(rawRemainingTime - previous) < 300 {
            finalRemainingTime = previous * 0.35 + rawRemainingTime * 0.65
        } else {
            finalRemainingTime = rawRemainingTime
        }
        smoothedRemainingTime = finalRemainingTime

        let remainingDistance = active.route.option.distance * remainingFraction +
            later.reduce(0) { $0 + $1.route.option.distance }
        let traveled = (index?.legs.prefix(leg).reduce(0) { $0 + $1.route.option.distance } ?? 0) +
            active.route.option.distance * (1 - remainingFraction)
        let maneuvers = active.maneuvers.dropFirst(maneuverIndex)
        let current = maneuvers.first
        // V6.2 Milestone 11.2: "Then" panel must never repeat the current maneuver or split a single roundabout.
        let following = maneuvers.dropFirst().first { candidate in
            guard let current else { return true }
            if candidate.id == current.id { return false }
            if abs(candidate.offset - current.offset) < 5 { return false }
            if candidate.presentationInstruction.caseInsensitiveCompare(current.presentationInstruction) == .orderedSame {
                return false
            }
            if current.kind == .roundabout && candidate.kind == .roundabout &&
                (candidate.offset - current.offset) < 65 &&
                (candidate.step.structuredKind == .roundaboutExit || candidate.exitNumber == current.exitNumber) {
                return false
            }
            return true
        }
        return NavigationProgress(
            legIndex: leg,
            offset: lastOffset,
            previousDistance: traveled,
            remainingDistance: remainingDistance,
            remainingTime: finalRemainingTime,
            waypointTime: rawWaypointTime,
            eta: now.addingTimeInterval(finalRemainingTime),
            current: current,
            following: following,
            maneuverDistance: current.map { max(0, $0.offset - lastOffset) },
            waypoint: targets[leg],
            remainingStops: max(0, targets.count - leg - 1),
            reliable: reliable,
            matchConfidence: match?.confidence ?? 0,
            distanceFromRoute: match?.distance ?? .infinity,
            offRouteState: detector.state,
            currentSegment: match?.segment,
            maneuverChangeReason: lastChangeReason,
            gpsValidity: gpsValidity,
            gpsQuality: gpsQuality,
            routeMatchState: routeMatchState,
            rerouteReason: detector.lastRerouteReason,
            rerouteSuppressedReason: detector.lastSuppressedReason,
            matchingStrategy: profile.walking ? "pedestrianCorridor2" : "standard"
        )
    }

    private mutating func updateManeuver(offset: Double, fix: FilteredNavigationFix, in leg: RouteGeometryIndex.Leg) {
        if !hasGuidanceFix {
            hasGuidanceFix = true
            // Only skip maneuvers already clearly behind us at startup.
            maneuverIndex = leg.maneuvers.prefix { $0.offset + 14 < offset }.count
            if maneuverIndex > 0 { lastChangeReason = "initialSync" }
        }
        guard leg.maneuvers.indices.contains(maneuverIndex) else { return }
        let margin = min(profile.walking ? 5 : profile.cycling ? 7 : 10, max(3, fix.raw.accuracy * 0.65))
        let passed = leg.maneuvers.dropFirst(maneuverIndex).prefix { $0.offset + margin < offset }
        guard !passed.isEmpty else { passageSamples = 0; return }
        passageSamples += 1
        // Confirm passage on 2 consecutive moving fixes (or 1 fix if already > 25m past and aligned).
        let farPast = (offset - leg.maneuvers[maneuverIndex].offset) > max(25, margin * 3)
        guard passageSamples >= 2 || farPast else { return }
        maneuverIndex += passed.count
        passageSamples = 0
        lastChangeReason = "passedManeuver"
    }

    private mutating func checkArrival(_ fix: FilteredNavigationFix, match: NavigationMatch?,
                                       currentLeg: RouteGeometryIndex.Leg) -> NavigationUpdate.Arrival? {
        guard !arrivalReported, let match, match.reliable, fix.raw.accuracy <= profile.eventAccuracy else {
            arrivalSince = nil
            arrivalCount = 0
            return nil
        }
        let remainingAlongRoute = currentLeg.to - match.offset
        let routeEndMargin = profile.walking ? 14.0 : profile.cycling ? 14.0 : 18.0
        guard remainingAlongRoute <= routeEndMargin else {
            arrivalSince = nil
            arrivalCount = 0
            return nil
        }
        // Ensure no unpassed non-arrival maneuvers remain far ahead.
        let unpassedTurns = currentLeg.maneuvers.dropFirst(maneuverIndex).filter {
            $0.kind != .destination && $0.kind != .waypoint && ($0.offset - match.offset) > 20
        }
        let target = targets[leg].point ?? currentLeg.route.option.geometry.last
        let strictRadius = profile.arrivalRadius + min(9, fix.raw.accuracy * 0.45)
        // Large venues, parks and imprecise destination coordinates can leave the route endpoint
        // tens of metres from the pin. Once the route endpoint is reached and the vehicle has
        // actually stopped, accept a bounded venue radius. Never do this while still moving.
        let stopped = fix.isStationary || (fix.speed ?? 0) < 1.5
        let venueRadius = max(strictRadius, min(70, profile.arrivalRadius + fix.raw.accuracy * 1.6))
        let acceptedRadius = stopped ? venueRadius : strictRadius
        guard unpassedTurns.isEmpty, let target,
              fix.raw.point.distance(to: target) <= acceptedRadius else {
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

enum NavigationVoiceMode: String, CaseIterable, Codable, Sendable {
    case full, alerts, muted
}

enum CueStage: Int, Hashable, Sendable {
    case far, preparatory, immediate
}

struct NavigationCuePolicy {
    private struct Key: Hashable {
        let route: UUID
        let maneuver: UUID
        let stage: CueStage
    }

    private struct LaneKey: Hashable {
        let route: UUID
        let context: String
        let stage: CueStage
    }

    private var spoken: Set<Key> = []
    private var spokenLanes: Set<LaneKey> = []

    mutating func cue(route: UUID, progress: NavigationProgress, speed: Double?, walking: Bool,
                      mode: NavigationVoiceMode, units: DistanceUnits = .system, locale: Locale = .current,
                      routeMode: RouteMode? = nil) -> String? {
        guard mode != .muted, progress.reliable, let step = progress.current, step.routeID == route,
              let instruction = step.voiceInstruction, progress.offset <= step.offset + 2,
              let distance = progress.maneuverDistance else { return nil }

        let activeMode = routeMode ?? (walking ? .walking : .driving)
        let pace = max(speed ?? 0, activeMode == .walking ? 1.2 : activeMode == .cycling ? 4.5 : 6.0)
        let isHighway = activeMode == .driving && pace >= 20.0 // >= 72 km/h

        let immediateThreshold: Double
        let preparatoryThreshold: Double
        let farThreshold: Double?

        switch activeMode {
        case .walking:
            immediateThreshold = min(24, max(14, pace * 5.0))
            preparatoryThreshold = min(80, max(55, pace * 22.0))
            farThreshold = nil
        case .cycling:
            immediateThreshold = min(45, max(22, pace * 4.0))
            preparatoryThreshold = min(200, max(120, pace * 16.0))
            farThreshold = nil
        case .driving:
            if isHighway {
                immediateThreshold = min(180, max(90, pace * 4.0))
                preparatoryThreshold = min(600, max(350, pace * 14.0))
                farThreshold = min(1_500, max(900, pace * 35.0))
            } else {
                immediateThreshold = min(110, max(38, pace * 3.5))
                preparatoryThreshold = min(450, max(200, pace * 15.0))
                farThreshold = nil
            }
        case .transit:
            return nil
        }

        let stage: CueStage?
        if distance <= immediateThreshold {
            stage = .immediate
        } else if mode == .full && distance <= preparatoryThreshold {
            stage = .preparatory
        } else if mode == .full, let far = farThreshold, distance <= far, step.kind.isTurn {
            stage = .far
        } else {
            stage = nil
        }

        guard let stage else { return nil }
        let key = Key(route: route, maneuver: step.id, stage: stage)
        guard spoken.insert(key).inserted else { return nil }

        // Suppress earlier stages once a closer stage fires.
        if stage == .immediate {
            spoken.insert(Key(route: route, maneuver: step.id, stage: .preparatory))
            spoken.insert(Key(route: route, maneuver: step.id, stage: .far))
            let primary = step.kind == .roundabout && step.roundabout != nil
                ? RoundaboutVoiceFormatter.prompt(
                    exitNumber: step.roundabout?.exitNumber ?? step.exitNumber,
                    roadName: step.primaryRoadLabel,
                    distanceMeters: nil,
                    units: units,
                    locale: locale
                )
                : instruction
            return combineWithFollowUp(primary, next: progress.following, current: step, locale: locale)
        }
        if stage == .preparatory {
            spoken.insert(Key(route: route, maneuver: step.id, stage: .far))
        }

        if step.kind == .roundabout, step.roundabout != nil {
            return RoundaboutVoiceFormatter.prompt(
                exitNumber: step.roundabout?.exitNumber ?? step.exitNumber,
                roadName: step.primaryRoadLabel,
                distanceMeters: distance,
                units: units,
                locale: locale
            )
        }

        let spokenDistance = NavigationValueFormatter.distance(distance, units: units, locale: locale, spoken: true)
        let body = lowercaseLeadingForClause(instruction, locale: locale)
        return String(localized: "In \(spokenDistance), \(body)", locale: locale)
    }

    /// Lane speech is deliberately conservative: only a verified recommendation is spoken, never
    /// a compatible-only layout. Alerts Only and Muted modes stay silent. The preparatory cue is
    /// emitted once per maneuver/context; an immediate cue is only used when the preparatory cue
    /// has not already fired.
    mutating func laneCue(route: UUID, progress: NavigationProgress,
                          lanes: LaneGuidance?, distance: Double?, speed: Double?,
                          mode: NavigationVoiceMode, road: NavigationSettings.RoadValues,
                          locale: Locale) -> String? {
        guard mode == .full, road.laneVoice, road.showLaneGuidance,
              progress.reliable, let lanes, lanes.lanesInTravelOrder.count > 1,
              let distance, distance >= 0, lanes.hasRecommendation,
              let current = progress.current else { return nil }

        let window = (lanes.appliesBeforeMeters ?? 350) *
            max(0.5, min(1.6, road.laneAdvanceTiming.multiplier))
        guard distance <= window else { return nil }

        let context = lanes.contextID ?? lanes.maneuverID?.uuidString ?? current.id.uuidString
        let preparatory = LaneKey(route: route, context: context, stage: .preparatory)
        let immediate = LaneKey(route: route, context: context, stage: .immediate)
        let immediateThreshold = min(90, max(25, (speed ?? 0) * 3.0))

        let stage: CueStage
        if distance <= immediateThreshold, !spokenLanes.contains(preparatory), !spokenLanes.contains(immediate) {
            stage = .immediate
        } else if distance <= window * 0.6, !spokenLanes.contains(preparatory) {
            stage = .preparatory
        } else {
            return nil
        }

        guard let phrase = lanePhrase(lanes: lanes, current: current, locale: locale) else { return nil }
        spokenLanes.insert(preparatory)
        if stage == .immediate { spokenLanes.insert(immediate) }
        return phrase
    }

    private enum LanePosition { case left, middle, right, marked }

    private func lanePhrase(lanes: LaneGuidance, current: NavigationManeuver,
                            locale: Locale) -> String? {
        let language = locale.language.languageCode?.identifier ?? "en"
        let bundle = Bundle.main.path(forResource: language, ofType: "lproj")
            .flatMap { Bundle(path: $0) } ?? .main
        let recommended = lanes.lanesInTravelOrder.enumerated().filter {
            $0.element.evidence.isRecommendation
        }
        guard !recommended.isEmpty else { return nil }
        let preferred = recommended.filter { $0.element.evidence == .preferred }
        let selected = preferred.isEmpty ? recommended : preferred
        let total = lanes.lanesInTravelOrder.count
        let indices = selected.map(\.offset)
        let highwayExit = lanes.contextID == nil && current.step.isHighway == true &&
            [.exit, .rampOn, .fork].contains(current.kind)

        if selected.count == 1, let (index, lane) = selected.first {
            let recommendedMovements = lane.allowed.filter {
                $0 != .unknown && lane.evidence(for: $0).isRecommendation
            }
            let continuesStraight = recommendedMovements == [.straight]
            if total == 1 {
                return continuesStraight
                    ? String(localized: "Continue straight", bundle: bundle, locale: locale)
                    : String(localized: "Keep in the marked lane", bundle: bundle, locale: locale)
            }

            let position: LanePosition
            if index == 0 { position = .left }
            else if index == total - 1 { position = .right }
            else if total == 3 && index == 1 { position = .middle }
            else { position = .marked }

            let phrase: String
            if continuesStraight {
                switch position {
                case .left: phrase = String(localized: "Continue straight in the left lane", bundle: bundle, locale: locale)
                case .middle: phrase = String(localized: "Continue straight in the middle lane", bundle: bundle, locale: locale)
                case .right: phrase = String(localized: "Continue straight in the right lane", bundle: bundle, locale: locale)
                case .marked: phrase = String(localized: "Continue straight in the marked lane", bundle: bundle, locale: locale)
                }
            } else {
                switch position {
                case .left: phrase = String(localized: "Keep in the left lane", bundle: bundle, locale: locale)
                case .middle: phrase = String(localized: "Keep in the middle lane", bundle: bundle, locale: locale)
                case .right: phrase = String(localized: "Keep in the right lane", bundle: bundle, locale: locale)
                case .marked: phrase = String(localized: "Keep in the marked lane", bundle: bundle, locale: locale)
                }
            }
            if highwayExit {
                return String(localized: "Prepare for the motorway exit", bundle: bundle, locale: locale) + " " + phrase
            }
            return phrase
        }

        let count = selected.count
        let isRight = Set(indices) == Set((total - count)..<total)
        let isLeft = Set(indices) == Set(0..<count)
        let isMiddle = !isLeft && !isRight && indices.min().map { $0 > 0 } == true &&
            indices.max().map { $0 < total - 1 } == true
        let phrase: String
        if isRight {
            if count == 2 {
                phrase = String(localized: "Use one of the two right lanes", bundle: bundle, locale: locale)
            } else {
                phrase = String(localized: "Use one of the right lanes", bundle: bundle, locale: locale)
            }
        } else if isLeft {
            if count == 2 {
                phrase = String(localized: "Use one of the two left lanes", bundle: bundle, locale: locale)
            } else {
                phrase = String(localized: "Use one of the left lanes", bundle: bundle, locale: locale)
            }
        } else if isMiddle {
            if count == 2 {
                phrase = String(localized: "Keep in one of the two middle lanes", bundle: bundle, locale: locale)
            } else {
                phrase = String(localized: "Keep in one of the middle lanes", bundle: bundle, locale: locale)
            }
        } else {
            phrase = String(localized: "Use one of the marked lanes", bundle: bundle, locale: locale)
        }
        if highwayExit {
            return String(localized: "Prepare for the motorway exit", bundle: bundle, locale: locale) + " " + phrase
        }
        return phrase
    }

    private func combineWithFollowUp(_ primary: String, next: NavigationManeuver?, current: NavigationManeuver,
                                     locale: Locale) -> String {
        guard let next, let nextInstruction = next.voiceInstruction,
              next.offset - current.offset <= 110, next.kind.isTurn else {
            return primary
        }
        let body = lowercaseLeadingForClause(nextInstruction, locale: locale)
        let cleanedPrimary = primary.hasSuffix(".") ? String(primary.dropLast()) : primary
        return String(localized: "\(cleanedPrimary), then \(body)", locale: locale)
    }

    private func lowercaseLeadingForClause(_ text: String, locale: Locale) -> String {
        guard let first = text.first, first.isUppercase else { return text }
        let prefix = String(first).lowercased(with: locale)
        return prefix + text.dropFirst()
    }
}
