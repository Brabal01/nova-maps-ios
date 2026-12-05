import XCTest
@testable import NovaMaps

@MainActor
final class NavigationEngineV5Tests: XCTestCase {
    private func makeStraightEastRoute(lengthMeters: Double = 1_000, duration: TimeInterval = 100, steps: [RouteManeuver] = []) -> RouteAlternative {
        let origin = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        var points: [GeoPoint] = []
        let count = 20
        for i in 0...count {
            points.append(NavigationMath.offset(origin, bearingDegrees: 90, meters: lengthMeters * Double(i) / Double(count)))
        }
        let option = LegOption(
            name: "Main Road", distance: lengthMeters, duration: duration,
            geometry: points, steps: steps, notices: [], tolls: .absent, highways: .absent
        )
        let now = Date()
        return RouteAlternative(legs: [RouteLeg(index: 0, option: option, departure: now, arrival: now.addingTimeInterval(duration))])
    }

    func testDirectedMapMatchingRejectsOppositeDirectionTravel() throws {
        let route = makeStraightEastRoute()
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        let mid = try XCTUnwrap(index.position(at: 400))
        let now = Date()

        // Driving WEST (270 deg) on an EAST-bound (90 deg) segment -> 180 deg opposite!
        let oppositeFix = FilteredNavigationFix(
            raw: NavigationFix(point: mid, time: now, accuracy: 6, speed: 14, speedAccuracy: 1, course: 270, courseAccuracy: 5, compass: nil, simulated: false),
            point: mid, speed: 14, course: 270, isStationary: false
        )
        let match = try XCTUnwrap(index.match(oppositeFix, leg: 0, previous: nil, elapsed: 1, profile: NavigationProfile(mode: .driving)))
        XCTAssertFalse(match.reliable, "Opposite 180-degree travel must not be marked reliable")
        XCTAssertEqual(match.headingDelta ?? 0, 180, accuracy: 5)

        // Driving EAST (90 deg) on the same segment -> reliable!
        let forwardFix = FilteredNavigationFix(
            raw: NavigationFix(point: mid, time: now, accuracy: 6, speed: 14, speedAccuracy: 1, course: 90, courseAccuracy: 5, compass: nil, simulated: false),
            point: mid, speed: 14, course: 90, isStationary: false
        )
        let forwardMatch = try XCTUnwrap(index.match(forwardFix, leg: 0, previous: nil, elapsed: 1, profile: NavigationProfile(mode: .driving)))
        XCTAssertTrue(forwardMatch.reliable)
        XCTAssertGreaterThan(forwardMatch.confidence, 0.8)
    }

    func testStationaryHeadingDoesNotSpinRandomly() {
        var heading = NavigationHeading()
        let profile = NavigationProfile(mode: .driving)
        let pt = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let now = Date()

        let moving = FilteredNavigationFix(
            raw: NavigationFix(point: pt, time: now, accuracy: 5, speed: 12, speedAccuracy: 1, course: 85, courseAccuracy: 5, compass: 85, simulated: false),
            point: pt, speed: 12, course: 85, isStationary: false
        )
        let initial = heading.resolve(moving, matchedBearing: 85, profile: profile)
        XCTAssertEqual(initial, 85, accuracy: 1)

        // Now stopped at traffic light with noisy compass 240 deg -> heading must remain locked at ~85 deg
        let stopped = FilteredNavigationFix(
            raw: NavigationFix(point: pt, time: now.addingTimeInterval(2), accuracy: 8, speed: 0, speedAccuracy: 1, course: nil, courseAccuracy: nil, compass: 240, simulated: false),
            point: pt, speed: 0, course: nil, isStationary: true
        )
        let locked = heading.resolve(stopped, matchedBearing: 85, profile: profile)
        XCTAssertEqual(locked, 85, accuracy: 2)
    }

    func testOffRouteStateMachineIgnoresSingleSpikeAndDetectsSustainedDeviation() throws {
        let route = makeStraightEastRoute()
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        var detector = DeviationDetector()
        let profile = NavigationProfile(mode: .driving)
        let base = Date()

        // Single GPS spike 90m north of route must NOT trigger offRoute
        let onPt = try XCTUnwrap(index.position(at: 300))
        let offPt = NavigationMath.offset(onPt, bearingDegrees: 0, meters: 90)
        let spike = FilteredNavigationFix(
            raw: NavigationFix(point: offPt, time: base, accuracy: 10, speed: 12, speedAccuracy: 1, course: 0, courseAccuracy: 5, compass: nil, simulated: false),
            point: offPt, speed: 12, course: 0, isStationary: false
        )
        let m0 = index.match(spike, leg: 0, previous: nil, elapsed: 1, profile: profile)
        XCTAssertNil(detector.update(spike, match: m0, profile: profile))
        XCTAssertEqual(detector.state, .likelyOffRoute)

        // Next 3 fixes moving further away -> confirmed offRoute
        var confirmed: NavigationDeviation?
        for i in 1...3 {
            let p = NavigationMath.offset(onPt, bearingDegrees: 0, meters: 90 + Double(i) * 25)
            let t = base.addingTimeInterval(Double(i) * 2.0)
            let f = FilteredNavigationFix(
                raw: NavigationFix(point: p, time: t, accuracy: 8, speed: 12, speedAccuracy: 1, course: 0, courseAccuracy: 5, compass: nil, simulated: false),
                point: p, speed: 12, course: 0, isStationary: false
            )
            let m = index.match(f, leg: 0, previous: nil, elapsed: 2, profile: profile)
            if let d = detector.update(f, match: m, profile: profile) { confirmed = d }
        }
        XCTAssertEqual(confirmed, .offRoute)
        XCTAssertEqual(detector.state, .confirmedOffRoute)

        // Return back onto the route -> returnedToRoute
        let back = FilteredNavigationFix(
            raw: NavigationFix(point: onPt, time: base.addingTimeInterval(10), accuracy: 6, speed: 10, speedAccuracy: 1, course: 90, courseAccuracy: 5, compass: nil, simulated: false),
            point: onPt, speed: 10, course: 90, isStationary: false
        )
        let mBack = index.match(back, leg: 0, previous: nil, elapsed: 2, profile: profile)
        XCTAssertNil(detector.update(back, match: mBack, profile: profile))
        XCTAssertEqual(detector.state, .returnedToRoute)
    }

    func testFourStageAdaptiveCuePolicyForHighwayAndWalking() {
        let routeID = UUID()
        let step = RouteManeuver(
            instruction: "Turn right onto D1", notice: nil, distance: 400, geometry: [],
            source: .valhalla, structuredKind: .right, roadName: "D1"
        )
        let maneuver = NavigationManeuver(
            routeID: routeID, legIndex: 0, stepIndex: 1, step: step,
            location: GeoPoint(latitude: 49.59, longitude: 17.25)!, offset: 1_500,
            kind: .right, confidence: .confirmed
        )
        let waypoint = RouteWaypoint.coordinate(GeoPoint(latitude: 49.60, longitude: 17.26)!)

        func progress(dist: Double) -> NavigationProgress {
            NavigationProgress(
                legIndex: 0, offset: 1_500 - dist, previousDistance: 1_500 - dist,
                remainingDistance: dist + 500, remainingTime: 120, waypointTime: 120,
                eta: Date().addingTimeInterval(120), current: maneuver, following: nil,
                maneuverDistance: dist, waypoint: waypoint, remainingStops: 0, reliable: true
            )
        }

        // Highway driving (30 m/s = 108 km/h): should fire far (~1000m), preparatory (~400m), and immediate (~100m)
        var policy = NavigationCuePolicy()
        let far = policy.cue(route: routeID, progress: progress(dist: 950), speed: 30, walking: false, mode: .full, routeMode: .driving)
        XCTAssertNotNil(far, "Highway driving must emit a far warning around 950m")
        // Duplicate at 900m must NOT repeat
        XCTAssertNil(policy.cue(route: routeID, progress: progress(dist: 900), speed: 30, walking: false, mode: .full, routeMode: .driving))
        let prep = policy.cue(route: routeID, progress: progress(dist: 400), speed: 30, walking: false, mode: .full, routeMode: .driving)
        XCTAssertNotNil(prep)
        let immediate = policy.cue(route: routeID, progress: progress(dist: 100), speed: 30, walking: false, mode: .full, routeMode: .driving)
        XCTAssertNotNil(immediate)
        // Duplicate at 80m must NOT repeat
        XCTAssertNil(policy.cue(route: routeID, progress: progress(dist: 80), speed: 30, walking: false, mode: .full, routeMode: .driving))

        // Walking (1.3 m/s): 950m must NOT fire
        var walkPolicy = NavigationCuePolicy()
        XCTAssertNil(walkPolicy.cue(route: routeID, progress: progress(dist: 950), speed: 1.3, walking: true, mode: .full, routeMode: .walking))
        XCTAssertNotNil(walkPolicy.cue(route: routeID, progress: progress(dist: 50), speed: 1.3, walking: true, mode: .full, routeMode: .walking))
    }

    func testTransitNavigationTrackerEstimatesUndergroundSubwayProgress() {
        let now = Date()
        let stopA = TransitStop(id: "A", name: "Muzeum", point: GeoPoint(latitude: 50.079, longitude: 14.430)!, scheduledArrival: nil, arrival: nil, scheduledDeparture: now, departure: now, platform: "1")
        let stopB = TransitStop(id: "B", name: "Můstek", point: GeoPoint(latitude: 50.083, longitude: 14.423)!, scheduledArrival: now.addingTimeInterval(120), arrival: now.addingTimeInterval(120), scheduledDeparture: now.addingTimeInterval(130), departure: now.addingTimeInterval(130), platform: nil)
        let stopC = TransitStop(id: "C", name: "Staroměstská", point: GeoPoint(latitude: 50.088, longitude: 14.417)!, scheduledArrival: now.addingTimeInterval(260), arrival: now.addingTimeInterval(260), scheduledDeparture: nil, departure: nil, platform: nil)

        let metroLeg = TransitLegDetails(
            kind: .subway, lineName: "Metro A", shortName: "A", headsign: "Nemocnice Motol",
            agencyName: "PID", colorHex: "00A562", textColorHex: "FFFFFF",
            boardingStop: stopA, alightStop: stopC, intermediateStops: [stopB],
            scheduledStart: now, start: now, scheduledEnd: now.addingTimeInterval(260), end: now.addingTimeInterval(260),
            distance: 1_400, duration: 260, isRealTime: true, geometry: [stopA.point, stopB.point, stopC.point]
        )

        var tracker = TransitNavigationTracker(legs: [metroLeg])
        let snap1 = tracker.evaluate(at: now.addingTimeInterval(60), location: nil, accuracy: nil)
        XCTAssertEqual(snap1?.remainingStops, 2)
        XCTAssertEqual(snap1?.isEstimatedPosition, true)
        XCTAssertEqual(snap1?.nextStopName, "Můstek")

        let snap2 = tracker.evaluate(at: now.addingTimeInterval(150), location: nil, accuracy: nil)
        XCTAssertEqual(snap2?.remainingStops, 1)
        XCTAssertEqual(snap2?.nextStopName, "Staroměstská")
    }

    func testTransitTrackerKeepsMissedBoardingLegWhenLiveGPSIsAtBoardingStop() {
        let now = Date()
        let boarding = TransitStop(id: "A", name: "Boarding", point: GeoPoint(latitude: 50.079, longitude: 14.430)!,
                                   scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(-600),
                                   departure: now.addingTimeInterval(-600), platform: "1")
        let alight = TransitStop(id: "B", name: "Alight", point: GeoPoint(latitude: 50.083, longitude: 14.423)!,
                                 scheduledArrival: now.addingTimeInterval(-300), arrival: now.addingTimeInterval(-300),
                                 scheduledDeparture: nil, departure: nil, platform: nil)
        let nextBoarding = TransitStop(id: "C", name: "Next boarding", point: GeoPoint(latitude: 50.088, longitude: 14.417)!,
                                       scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(300),
                                       departure: now.addingTimeInterval(300), platform: "2")
        let nextAlight = TransitStop(id: "D", name: "Next alight", point: GeoPoint(latitude: 50.090, longitude: 14.410)!,
                                     scheduledArrival: now.addingTimeInterval(900), arrival: now.addingTimeInterval(900),
                                     scheduledDeparture: nil, departure: nil, platform: nil)
        let first = transitLeg(kind: .bus, start: now.addingTimeInterval(-600), end: now.addingTimeInterval(-300),
                               boarding: boarding, alight: alight)
        let second = transitLeg(kind: .bus, start: now.addingTimeInterval(300), end: now.addingTimeInterval(900),
                                boarding: nextBoarding, alight: nextAlight)
        var tracker = TransitNavigationTracker(legs: [first, second])

        let snapshot = tracker.evaluate(at: now, location: boarding.point, accuracy: 5)

        XCTAssertEqual(snapshot?.activeLegIndex, 0)
        XCTAssertEqual(snapshot?.missedConnection, true)
        XCTAssertEqual(snapshot?.isEstimatedPosition, false)
        XCTAssertFalse(snapshot?.statusSummary.isEmpty ?? true)
    }

    func testTransitTrackerWithoutGPSUsesEstimatedScheduleProgression() {
        let now = Date()
        let boarding = TransitStop(id: "A", name: "Boarding", point: GeoPoint(latitude: 50.079, longitude: 14.430)!,
                                   scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(-600),
                                   departure: now.addingTimeInterval(-600), platform: "1")
        let alight = TransitStop(id: "B", name: "Alight", point: GeoPoint(latitude: 50.083, longitude: 14.423)!,
                                 scheduledArrival: now.addingTimeInterval(-300), arrival: now.addingTimeInterval(-300),
                                 scheduledDeparture: nil, departure: nil, platform: nil)
        let nextBoarding = TransitStop(id: "C", name: "Next boarding", point: GeoPoint(latitude: 50.088, longitude: 14.417)!,
                                       scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(300),
                                       departure: now.addingTimeInterval(300), platform: "2")
        let nextAlight = TransitStop(id: "D", name: "Next alight", point: GeoPoint(latitude: 50.090, longitude: 14.410)!,
                                     scheduledArrival: now.addingTimeInterval(900), arrival: now.addingTimeInterval(900),
                                     scheduledDeparture: nil, departure: nil, platform: nil)
        let first = transitLeg(kind: .bus, start: now.addingTimeInterval(-600), end: now.addingTimeInterval(-300),
                               boarding: boarding, alight: alight)
        let second = transitLeg(kind: .bus, start: now.addingTimeInterval(300), end: now.addingTimeInterval(900),
                                boarding: nextBoarding, alight: nextAlight)
        var tracker = TransitNavigationTracker(legs: [first, second])

        let snapshot = tracker.evaluate(at: now, location: nil, accuracy: nil)

        XCTAssertEqual(snapshot?.activeLegIndex, 1)
        XCTAssertEqual(snapshot?.isEstimatedPosition, true)
        XCTAssertEqual(snapshot?.missedConnection, false)
    }

    func testTransitTrackerFreshTickAtBoardingSurvivesScheduledEnd() {
        let now = Date()
        let boarding = TransitStop(id: "A", name: "Boarding", point: GeoPoint(latitude: 50.079, longitude: 14.430)!,
                                   scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(-600),
                                   departure: now.addingTimeInterval(-600), platform: "1")
        let alight = TransitStop(id: "B", name: "Alight", point: GeoPoint(latitude: 50.083, longitude: 14.423)!,
                                 scheduledArrival: now.addingTimeInterval(-300), arrival: now.addingTimeInterval(-300),
                                 scheduledDeparture: nil, departure: nil, platform: nil)
        let nextBoarding = TransitStop(id: "C", name: "Next boarding", point: GeoPoint(latitude: 50.088, longitude: 14.417)!,
                                       scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(300),
                                       departure: now.addingTimeInterval(300), platform: "2")
        let nextAlight = TransitStop(id: "D", name: "Next alight", point: GeoPoint(latitude: 50.090, longitude: 14.410)!,
                                     scheduledArrival: now.addingTimeInterval(900), arrival: now.addingTimeInterval(900),
                                     scheduledDeparture: nil, departure: nil, platform: nil)
        let first = transitLeg(kind: .bus, start: now.addingTimeInterval(-600), end: now.addingTimeInterval(-300),
                               boarding: boarding, alight: alight)
        let second = transitLeg(kind: .bus, start: now.addingTimeInterval(300), end: now.addingTimeInterval(900),
                                boarding: nextBoarding, alight: nextAlight)
        var tracker = TransitNavigationTracker(legs: [first, second])

        let firstTick = tracker.evaluate(at: now, location: boarding.point, accuracy: 5, fixAge: 0)
        XCTAssertEqual(firstTick?.activeLegIndex, 0)

        // No new fix, but the last one is still fresh: the scheduled end must not advance the leg.
        let freshTick = tracker.evaluate(at: now.addingTimeInterval(10), location: boarding.point,
                                         accuracy: 5, fixAge: 10)
        XCTAssertEqual(freshTick?.activeLegIndex, 0)
        XCTAssertEqual(freshTick?.isEstimatedPosition, false)
        XCTAssertEqual(freshTick?.missedConnection, true)

        // Once freshness expires, clock progression may show an estimate, never a confirmed boarding.
        let staleTick = tracker.evaluate(at: now.addingTimeInterval(30), location: boarding.point,
                                        accuracy: 5, fixAge: 30)
        XCTAssertEqual(staleTick?.activeLegIndex, 1)
        XCTAssertEqual(staleTick?.isEstimatedPosition, true)
        XCTAssertEqual(staleTick?.missedConnection, false)
    }

    func testTransitTrackerSharedBoardingStopDoesNotAdvanceByGPS() {
        let now = Date()
        let shared = TransitStop(id: "A", name: "Shared", point: GeoPoint(latitude: 50.079, longitude: 14.430)!,
                                 scheduledArrival: nil, arrival: nil, scheduledDeparture: now.addingTimeInterval(-60),
                                 departure: now.addingTimeInterval(-60), platform: "1")
        let alight = TransitStop(id: "B", name: "Alight", point: GeoPoint(latitude: 50.083, longitude: 14.423)!,
                                 scheduledArrival: now.addingTimeInterval(240), arrival: now.addingTimeInterval(240),
                                 scheduledDeparture: nil, departure: nil, platform: nil)
        let nextAlight = TransitStop(id: "C", name: "Next alight", point: GeoPoint(latitude: 50.090, longitude: 14.410)!,
                                     scheduledArrival: now.addingTimeInterval(600), arrival: now.addingTimeInterval(600),
                                     scheduledDeparture: nil, departure: nil, platform: nil)
        let first = transitLeg(kind: .bus, start: now.addingTimeInterval(-120), end: now.addingTimeInterval(240),
                               boarding: shared, alight: alight)
        let second = transitLeg(kind: .bus, start: now.addingTimeInterval(-30), end: now.addingTimeInterval(600),
                                boarding: shared, alight: nextAlight)
        var tracker = TransitNavigationTracker(legs: [first, second])

        let snapshot = tracker.evaluate(at: now, location: shared.point, accuracy: 5, fixAge: 0)

        XCTAssertEqual(snapshot?.activeLegIndex, 0)
        XCTAssertEqual(snapshot?.missedConnection, true)
    }

    private func transitLeg(kind: TransitVehicleKind, start: Date, end: Date,
                            boarding: TransitStop, alight: TransitStop) -> TransitLegDetails {
        TransitLegDetails(
            kind: kind, lineName: "Line", shortName: "L", headsign: nil,
            agencyName: "Test", colorHex: nil, textColorHex: nil,
            boardingStop: boarding, alightStop: alight, intermediateStops: [],
            scheduledStart: start, start: start, scheduledEnd: end, end: end,
            distance: 1_000, duration: end.timeIntervalSince(start), isRealTime: false,
            geometry: [boarding.point, alight.point]
        )
    }
}
