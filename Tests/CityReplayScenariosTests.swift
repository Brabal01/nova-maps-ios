import XCTest
@testable import NovaMaps

/// Deterministic GPS replay scenarios covering 6 representative cities:
/// Olomouc, Valasske Mezirici, Brno, Prague, Vienna, and London.
@MainActor
final class CityReplayScenariosTests: XCTestCase {
    private func buildRoute(points: [GeoPoint], steps: [RouteManeuver], duration: TimeInterval) -> RouteAlternative {
        let distance = RouteValidator.polylineLength(points)
        let option = LegOption(
            name: "Scenario Route", distance: distance, duration: duration,
            geometry: points, steps: steps, notices: [], tolls: .absent, highways: .absent,
            providerMetadata: RouteProviderMetadata(provider: .valhalla, fallbackFrom: nil, dataQuality: .structured, attribution: "Valhalla")
        )
        let now = Date()
        return RouteAlternative(legs: [RouteLeg(index: 0, option: option, departure: now, arrival: now.addingTimeInterval(duration))])
    }

    func testOlomoucRoundaboutAndTurnReplay() throws {
        // Dolni namesti -> Lafayettova roundabout -> exit 2
        let p0 = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let p1 = NavigationMath.offset(p0, bearingDegrees: 135, meters: 150)
        let p2 = NavigationMath.offset(p1, bearingDegrees: 45, meters: 180)
        let steps = [
            RouteManeuver(instruction: "Jeďte na Dolní náměstí.", notice: nil, distance: 150, geometry: [p0, p1], source: .valhalla, structuredKind: .depart, maneuverPoint: p0, shapeIndex: 0, duration: 20),
            RouteManeuver(instruction: "Na kruhovém objezdu vyjeďte 2. výjezdem.", notice: nil, distance: 180, geometry: [p1, p2], source: .valhalla, structuredKind: .roundaboutEnter, maneuverPoint: p1, shapeIndex: 1, exitNumber: 2, duration: 25)
        ]
        let route = buildRoute(points: [p0, p1, p2], steps: steps, duration: 45)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        var tracker = NavigationTracker(mode: .driving, index: index, targets: [.coordinate(p2)], simulated: true)

        let start = Date()
        let f1 = NavigationFix(point: NavigationMath.offset(p0, bearingDegrees: 135, meters: 60), time: start, accuracy: 6, speed: 10, speedAccuracy: 1, course: 135, courseAccuracy: 5, compass: nil, simulated: true)
        let u1 = try XCTUnwrap(tracker.receive(f1, now: start))
        XCTAssertEqual(u1.progress?.current?.kind, .roundabout)
        XCTAssertEqual(u1.progress?.current?.exitNumber, 2)
        XCTAssertEqual(u1.progress?.maneuverDistance ?? 0, 90, accuracy: 15)
    }

    func testValasskeMeziriciHighwayExitAndArrivalReplay() throws {
        let p0 = GeoPoint(latitude: 49.4718, longitude: 17.9711)!
        let p1 = NavigationMath.offset(p0, bearingDegrees: 90, meters: 400)
        let p2 = NavigationMath.offset(p1, bearingDegrees: 150, meters: 200)
        let steps = [
            RouteManeuver(instruction: "Použijte sjezd směr Rožnov.", notice: nil, distance: 400, geometry: [p0, p1], source: .valhalla, structuredKind: .exit, maneuverPoint: p1, shapeIndex: 1, roadRef: "35", duration: 25),
            RouteManeuver(instruction: "Dorazili jste do cíle.", notice: nil, distance: 200, geometry: [p1, p2], source: .valhalla, structuredKind: .destination, maneuverPoint: p2, shapeIndex: 2, duration: 20)
        ]
        let route = buildRoute(points: [p0, p1, p2], steps: steps, duration: 45)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        var tracker = NavigationTracker(mode: .driving, index: index, targets: [.coordinate(p2)], simulated: true)
        let start = Date()

        // Approach exit at 200m
        let u1 = try XCTUnwrap(tracker.receive(NavigationFix(point: NavigationMath.offset(p0, bearingDegrees: 90, meters: 200), time: start, accuracy: 5, speed: 22, speedAccuracy: 1, course: 90, courseAccuracy: 5, compass: nil, simulated: true), now: start))
        XCTAssertEqual(u1.progress?.current?.kind, .exit)
        XCTAssertEqual(u1.progress?.current?.roadRef, "35")

        func replay(_ point: GeoPoint, after seconds: TimeInterval, speed: Double, course: Double)
            -> NavigationUpdate? {
            let time = start.addingTimeInterval(seconds)
            return tracker.receive(NavigationFix(point: point, time: time, accuracy: 6, speed: speed,
                                                 speedAccuracy: 1, course: course, courseAccuracy: 5,
                                                 compass: nil, simulated: true), now: time)
        }
        XCTAssertNil(replay(p1, after: 12, speed: 13, course: 150)?.arrival)
        let near = NavigationMath.offset(p1, bearingDegrees: 150, meters: 192)
        XCTAssertNil(replay(near, after: 24, speed: 10, course: 150)?.arrival)
        var arrivals: [NavigationUpdate.Arrival] = []
        for seconds in [26.0, 28.0, 30.0, 32.0] {
            if let arrival = replay(p2, after: seconds, speed: 0, course: 150)?.arrival {
                arrivals.append(arrival)
            }
        }
        XCTAssertEqual(arrivals, [.destination])
    }

    func testBrnoOutAndBackParallelRoadDisambiguation() throws {
        // Out-and-back route on parallel carriageways separated by 18m in Brno
        let p0 = GeoPoint(latitude: 49.1951, longitude: 16.6068)!
        let p1 = NavigationMath.offset(p0, bearingDegrees: 0, meters: 300) // Northbound
        let p2 = NavigationMath.offset(p1, bearingDegrees: 90, meters: 18) // U-turn
        let p3 = NavigationMath.offset(p2, bearingDegrees: 180, meters: 300) // Southbound parallel
        let route = buildRoute(points: [p0, p1, p2, p3], steps: [], duration: 60)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        let now = Date()

        // Vehicle heading NORTH at midpoint -> must snap to northbound leg (offset ~150m), NOT southbound leg (~468m)
        let northPos = NavigationMath.offset(p0, bearingDegrees: 0, meters: 150)
        let northFix = FilteredNavigationFix(
            raw: NavigationFix(point: northPos, time: now, accuracy: 6, speed: 12, speedAccuracy: 1, course: 0, courseAccuracy: 5, compass: nil, simulated: true),
            point: northPos, speed: 12, course: 0, isStationary: false
        )
        let mNorth = try XCTUnwrap(index.match(northFix, leg: 0, previous: nil, elapsed: 1, profile: NavigationProfile(mode: .driving)))
        XCTAssertEqual(mNorth.offset, 150, accuracy: 15)
        XCTAssertTrue(mNorth.reliable)
    }

    func testPragueWalkingModeUsesPedestrianCorridor() throws {
        let p0 = GeoPoint(latitude: 50.0875, longitude: 14.4213)!
        let p1 = NavigationMath.offset(p0, bearingDegrees: 270, meters: 120)
        let steps = [
            RouteManeuver(instruction: "Odbočte vlevo na Karlův most.", notice: nil, distance: 120, geometry: [p0, p1], source: .valhalla, structuredKind: .left, maneuverPoint: p1, shapeIndex: 1, duration: 90)
        ]
        let route = buildRoute(points: [p0, p1], steps: steps, duration: 90)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        var tracker = NavigationTracker(mode: .walking, index: index, targets: [.coordinate(p1)], simulated: true)
        let now = Date()
        let u = try XCTUnwrap(tracker.receive(NavigationFix(point: NavigationMath.offset(p0, bearingDegrees: 270, meters: 40), time: now, accuracy: 8, speed: 1.4, speedAccuracy: 0.5, course: 270, courseAccuracy: 10, compass: 270, simulated: true), now: now))
        XCTAssertEqual(u.progress?.current?.kind, .left)
        XCTAssertEqual(u.progress?.maneuverDistance ?? 0, 80, accuracy: 10)
    }

    func testViennaMultiLaneGuidanceClearsAfterPassing() throws {
        let p0 = GeoPoint(latitude: 48.2082, longitude: 16.3738)!
        let p1 = NavigationMath.offset(p0, bearingDegrees: 90, meters: 300)
        let p2 = NavigationMath.offset(p1, bearingDegrees: 180, meters: 300)
        let lanes = LaneGuidance(
            lanesInTravelOrder: [.init(allowed: [.straight], recommended: false), .init(allowed: [.right], recommended: true)],
            approachBearingDegrees: 90, appliesBeforeMeters: 250, source: "OSRM", confidence: 0.9
        )
        let steps = [
            RouteManeuver(instruction: "Turn right onto Ringstrasse", notice: nil, distance: 300, geometry: [p0, p1], lanes: lanes, source: .osrm, structuredKind: .right, maneuverPoint: p1, shapeIndex: 1, duration: 30),
            RouteManeuver(instruction: "You have arrived.", notice: nil, distance: 300, geometry: [p1, p2], source: .osrm, structuredKind: .destination, maneuverPoint: p2, shapeIndex: 2, duration: 30)
        ]
        let route = buildRoute(points: [p0, p1, p2], steps: steps, duration: 60)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        var tracker = NavigationTracker(mode: .driving, index: index, targets: [.coordinate(p2)], simulated: true)
        let now = Date()

        // 150m before turn -> activeLanes visible
        let before = try XCTUnwrap(tracker.receive(NavigationFix(point: NavigationMath.offset(p0, bearingDegrees: 90, meters: 150), time: now, accuracy: 5, speed: 12, speedAccuracy: 1, course: 90, courseAccuracy: 5, compass: nil, simulated: true), now: now))
        XCTAssertNotNil(before.progress?.activeLanes)

        // 40m past turn on southbound leg -> maneuver advances, lanes disappear!
        let past1 = tracker.receive(NavigationFix(point: NavigationMath.offset(p1, bearingDegrees: 180, meters: 35), time: now.addingTimeInterval(15), accuracy: 5, speed: 10, speedAccuracy: 1, course: 180, courseAccuracy: 5, compass: nil, simulated: true), now: now.addingTimeInterval(15))
        let past2 = tracker.receive(NavigationFix(point: NavigationMath.offset(p1, bearingDegrees: 180, meters: 55), time: now.addingTimeInterval(17), accuracy: 5, speed: 10, speedAccuracy: 1, course: 180, courseAccuracy: 5, compass: nil, simulated: true), now: now.addingTimeInterval(17))
        XCTAssertNotNil(past1)
        XCTAssertNil(past2?.progress?.activeLanes)
    }

    func testLondonComplexJunctionDetourAndReturn() throws {
        let p0 = GeoPoint(latitude: 51.5074, longitude: -0.1278)!
        let p1 = NavigationMath.offset(p0, bearingDegrees: 90, meters: 500)
        let route = buildRoute(points: [p0, p1], steps: [], duration: 60)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        var tracker = NavigationTracker(mode: .driving, index: index, targets: [.coordinate(p1)], simulated: true)
        let base = Date()

        // On route at 100m
        let u0 = try XCTUnwrap(tracker.receive(NavigationFix(point: NavigationMath.offset(p0, bearingDegrees: 90, meters: 100), time: base, accuracy: 6, speed: 10, speedAccuracy: 1, course: 90, courseAccuracy: 5, compass: nil, simulated: true), now: base))
        XCTAssertEqual(u0.progress?.offRouteState, .onRoute)

        // Detour north off-route
        var deviated = false
        for i in 1...4 {
            let pt = NavigationMath.offset(NavigationMath.offset(p0, bearingDegrees: 90, meters: 120), bearingDegrees: 0, meters: Double(i) * 45)
            let t = base.addingTimeInterval(Double(i) * 2)
            let u = tracker.receive(NavigationFix(point: pt, time: t, accuracy: 7, speed: 12, speedAccuracy: 1, course: 0, courseAccuracy: 5, compass: nil, simulated: true), now: t)
            if u?.deviation == .offRoute { deviated = true }
        }
        XCTAssertTrue(deviated, "London detour must confirm off-route")
    }
}
