import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class V63PedestrianMapMatchingTests: XCTestCase {
    private func makeStraightNorthWalkRoute(lengthMeters: Double = 320) -> (RouteAlternative, RouteGeometryIndex, [RouteWaypoint]) {
        let start = GeoPoint(latitude: 49.5900, longitude: 17.2500)!
        let mid = NavigationMath.offset(start, bearingDegrees: 0, meters: lengthMeters * 0.5)
        let end = NavigationMath.offset(start, bearingDegrees: 0, meters: lengthMeters)
        let s1 = RouteManeuver(instruction: "Walk north", notice: nil, distance: lengthMeters * 0.5, geometry: [start, mid], source: .fixture)
        let s2 = RouteManeuver(instruction: "Continue north", notice: nil, distance: lengthMeters * 0.5, geometry: [mid, end], source: .fixture)
        let now = Date(timeIntervalSince1970: 0)
        let leg = RouteLeg(
            index: 0,
            option: LegOption(name: "Walk", distance: lengthMeters, duration: lengthMeters / 1.3,
                              geometry: [start, mid, end], steps: [s1, s2],
                              notices: [], tolls: .unavailable, highways: .unavailable),
            departure: now,
            arrival: now
        )
        let route = RouteAlternative(legs: [leg])
        let index = RouteGeometryIndex(route)!
        return (route, index, [.coordinate(end, title: "Target")])
    }

    private func runFixes(
        mode: RouteMode = .walking,
        index: RouteGeometryIndex,
        targets: [RouteWaypoint],
        fixes: [NavigationFix]
    ) -> [NavigationUpdate] {
        var tracker = NavigationTracker(mode: mode, index: index, targets: targets, simulated: false)
        var updates: [NavigationUpdate] = []
        for fix in fixes {
            if let update = tracker.receive(fix, now: fix.time) {
                updates.append(update)
            }
        }
        return updates
    }

    private func walkTrack(
        start: GeoPoint,
        lateralEastMeters: Double,
        bearing: Double = 0,
        steps: Int = 12,
        stepMeters: Double = 3.0,
        dt: TimeInterval = 2.0,
        accuracy: Double = 8.0,
        compass: Double? = nil,
        speed: Double = 1.4
    ) -> [NavigationFix] {
        let t0 = Date()
        let base = lateralEastMeters >= 0
            ? NavigationMath.offset(start, bearingDegrees: 90, meters: lateralEastMeters)
            : NavigationMath.offset(start, bearingDegrees: 270, meters: abs(lateralEastMeters))
        return (0..<steps).map { idx in
            let pt = NavigationMath.offset(base, bearingDegrees: bearing, meters: Double(idx) * stepMeters)
            return NavigationFix(
                point: pt,
                time: t0.addingTimeInterval(Double(idx) * dt),
                accuracy: accuracy,
                speed: speed,
                speedAccuracy: 0.4,
                course: bearing,
                courseAccuracy: 12,
                compass: compass,
                simulated: false
            )
        }
    }

    // Scenarios 1, 2, 3, 4, 5: On route, 5m beside, 10m sidewalk, opposite side of wide avenue (16m), parallel unmapped footpath (18m)
    func testPedestrianLateralCorridorScenarios1Through5MaintainProgressWithoutFalseOffRoute() {
        let (_, index, targets) = makeStraightNorthWalkRoute()
        let start = index.segments[0].a

        for lateral in [0.0, 5.0, 10.0, 16.0, 18.0] {
            let fixes = walkTrack(start: start, lateralEastMeters: lateral, steps: 14, stepMeters: 3.0)
            let updates = runFixes(index: index, targets: targets, fixes: fixes)
            XCTAssertFalse(updates.isEmpty, "Lateral \(lateral)m should produce updates")
            XCTAssertTrue(updates.allSatisfy { $0.deviation == nil }, "Lateral \(lateral)m must not trigger off-route")
            XCTAssertGreaterThan(updates.last?.progress?.offset ?? 0, 25, "Progress must advance along route at lateral \(lateral)m")
            if lateral >= 10.0 {
                // True pedestrian position is preserved on the sidewalk (not snapped onto road centerline)
                let presentedDist = updates.last!.position.distance(to: updates.last!.filtered)
                XCTAssertLessThan(presentedDist, 0.5, "Walking marker should reflect true filtered sidewalk position")
            }
        }
    }

    // Scenarios 6 & 7: Crossing to opposite side of street & detouring around obstacle and returning
    func testPedestrianCrossingStreetAndObstacleDetourScenarios6And7() {
        let (_, index, targets) = makeStraightNorthWalkRoute()
        let start = index.segments[0].a
        let t0 = Date()
        let offsets: [Double] = [6, 6, 3, 0, -4, -9, -11, -11, -11, -11, -6, 0, 6, 6]
        let fixes = offsets.enumerated().map { idx, lat in
            let forward = NavigationMath.offset(start, bearingDegrees: 0, meters: Double(idx) * 3.0)
            let pt = lat >= 0
                ? NavigationMath.offset(forward, bearingDegrees: 90, meters: lat)
                : NavigationMath.offset(forward, bearingDegrees: 270, meters: abs(lat))
            return NavigationFix(point: pt, time: t0.addingTimeInterval(Double(idx) * 2.0),
                                 accuracy: 9, speed: 1.3, speedAccuracy: 0.4,
                                 course: 0, courseAccuracy: 15, compass: nil, simulated: false)
        }
        let updates = runFixes(index: index, targets: targets, fixes: fixes)
        XCTAssertTrue(updates.allSatisfy { $0.deviation == nil }, "Crossing street / obstacle detour must not cause false rerouting")
        XCTAssertGreaterThan(updates.last?.progress?.offset ?? 0, 30)
    }

    // Scenarios 8 & 17: Stopping & rotating phone, and walking forward while holding phone facing backwards
    func testPhoneRotationStationaryAndBackwardsHoldScenarios8And17NeverTriggerOffRoute() {
        let (_, index, targets) = makeStraightNorthWalkRoute()
        let start = index.segments[0].a

        // Scenario 8: Stationary while rotating phone 360°
        let t0 = Date()
        let stationaryFixes = stride(from: 0.0, through: 300.0, by: 60.0).enumerated().map { idx, heading in
            NavigationFix(point: NavigationMath.offset(start, bearingDegrees: 90, meters: 8),
                          time: t0.addingTimeInterval(Double(idx) * 2.0),
                          accuracy: 8, speed: 0.0, speedAccuracy: 0.3,
                          course: nil, courseAccuracy: nil, compass: heading, simulated: false)
        }
        let stationaryUpdates = runFixes(index: index, targets: targets, fixes: stationaryFixes)
        XCTAssertTrue(stationaryUpdates.allSatisfy { $0.deviation == nil })

        // Scenario 17: Walking NORTH (0°) while phone compass points SOUTH (180°)
        let backwardsHoldFixes = walkTrack(start: start, lateralEastMeters: 8, bearing: 0,
                                           steps: 14, stepMeters: 3.0, compass: 180)
        let walkUpdates = runFixes(index: index, targets: targets, fixes: backwardsHoldFixes)
        XCTAssertTrue(walkUpdates.allSatisfy { $0.deviation == nil },
                      "Holding phone facing backwards while walking forward must never trigger opposite-direction reroute")
    }

    // Scenarios 9 & 13: Moderately inaccurate GPS (24m) must NOT report gpsUnavailable; genuine GPS timeout MUST
    func testGPSValiditySeparationScenarios9And13() {
        let (route, _, targets) = makeStraightNorthWalkRoute()
        let start = route.legs[0].option.geometry[0]
        let session = NavigationSession()
        let navRoute = NavigationRoute(alternative: route, waypoints: [.coordinate(start)] + targets,
                                       mode: .walking, preferences: RoutePreferences(),
                                       calculatedAt: Date(), schedule: RouteSchedule())
        session.beginSimulation(navRoute)
        let t0 = Date()

        // Scenario 9: Walking with moderately noisy GPS (24m accuracy) -> stays navigating (NOT gpsUnavailable!)
        for idx in 0..<6 {
            let pt = NavigationMath.offset(start, bearingDegrees: 0, meters: Double(idx) * 3.0)
            let fix = NavigationFix(point: pt, time: t0.addingTimeInterval(Double(idx) * 2.0),
                                    accuracy: 24, speed: 1.3, speedAccuracy: 0.5,
                                    course: 0, courseAccuracy: 20, compass: nil, simulated: true)
            session.receive(fix, now: fix.time)
        }
        XCTAssertNotEqual(session.state, .gpsUnavailable, "Moderately inaccurate GPS (24m) must not report GPS lost")

        // Scenario 13: Genuine GPS silence beyond staleAfter -> accurately enters gpsUnavailable
        session.tick(now: t0.addingTimeInterval(60))
        XCTAssertEqual(session.state, .gpsUnavailable, "Genuine GPS timeout must report gpsUnavailable")
    }

    // Scenarios 10, 11, 12, 14: Genuine wrong turn, opposite direction, missed maneuver, incompatible parallel street
    func testGenuineOffRouteScenarios10_11_12_14StillTriggerFastReroute() {
        let (_, index, targets) = makeStraightNorthWalkRoute()
        let start = index.segments[0].a

        // Scenario 10 & 12: Turn east (90°) onto wrong street and walk away
        let wrongTurn = walkTrack(start: start, lateralEastMeters: 12, bearing: 90, steps: 14, stepMeters: 4.5, dt: 1.5, accuracy: 6, speed: 1.5)
        let wrongTurnUpdates = runFixes(index: index, targets: targets, fixes: wrongTurn)
        XCTAssertTrue(wrongTurnUpdates.contains { $0.deviation == .offRoute }, "Genuine wrong turn must trigger fast off-route")

        // Scenario 11: Walk steadily south (180° opposite direction) starting from offset 120m
        let midStart = NavigationMath.offset(start, bearingDegrees: 0, meters: 140)
        let reverseFixes = walkTrack(start: midStart, lateralEastMeters: 2, bearing: 180, steps: 14, stepMeters: 3.5, dt: 1.5, accuracy: 6, speed: 1.5)
        let reverseUpdates = runFixes(index: index, targets: targets, fixes: reverseFixes)
        XCTAssertTrue(reverseUpdates.contains { $0.deviation == .oppositeDirection }, "Walking opposite direction must trigger reroute")

        // Scenario 14: Moving on incompatible parallel road 48m away
        let parallelFar = walkTrack(start: start, lateralEastMeters: 48, bearing: 0, steps: 10, stepMeters: 3.5, dt: 1.5, accuracy: 6, speed: 1.5)
        let farUpdates = runFixes(index: index, targets: targets, fixes: parallelFar)
        XCTAssertTrue(farUpdates.contains { $0.deviation == .offRoute }, "Incompatible parallel road 48m away must trigger reroute")
    }

    // Scenarios 15 & 16: Brief bridge/underpass dropout recovery & arrival along parallel sidewalk
    func testUnderpassRecoveryAndParallelSidewalkArrivalScenarios15And16() {
        let (_, index, targets) = makeStraightNorthWalkRoute(lengthMeters: 120)
        let start = index.segments[0].a
        let t0 = Date()

        // Walk along 10m parallel sidewalk with a 6s underpass gap, then arrive near destination
        var fixes: [NavigationFix] = []
        let positions: [(meters: Double, time: TimeInterval)] = [
            (0, 0), (6, 4), (12, 8),
            // 6-second underpass gap
            (30, 14), (45, 22), (65, 32), (85, 42), (105, 52), (116, 58), (118, 60), (119, 62)
        ]
        for (meters, t) in positions {
            let forward = NavigationMath.offset(start, bearingDegrees: 0, meters: meters)
            let sidewalk = NavigationMath.offset(forward, bearingDegrees: 90, meters: 9)
            fixes.append(NavigationFix(point: sidewalk, time: t0.addingTimeInterval(t),
                                       accuracy: 7, speed: 1.3, speedAccuracy: 0.4,
                                       course: 0, courseAccuracy: 12, compass: nil, simulated: false))
        }
        let updates = runFixes(index: index, targets: targets, fixes: fixes)
        XCTAssertTrue(updates.allSatisfy { $0.deviation == nil })
        XCTAssertTrue(updates.contains { $0.arrival == .destination }, "Arriving along a parallel sidewalk must confirm arrival")
    }

    // Non-regression: Driving mode thresholds remain strict
    func testDrivingModeAccuracyUnaffectedByPedestrianCorridor() {
        let driving = NavigationProfile(mode: .driving)
        XCTAssertEqual(driving.maxAccuracy, 45)
        XCTAssertEqual(driving.eventAccuracy, 26)
        XCTAssertEqual(driving.baseCorridor, 24)
    }
}
