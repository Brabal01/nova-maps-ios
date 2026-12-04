import XCTest
@testable import NovaMaps

final class V65NavigationAccuracyTests: XCTestCase {
    func testGPSQualitySeparatesAccuracyFromRouteMatching() {
        let profile = NavigationProfile(mode: .driving)
        XCTAssertEqual(NavigationGPSQuality.evaluate(accuracy: 5, fixAge: 0, approximate: false,
                                                     estimated: false, profile: profile), .reliable)
        XCTAssertEqual(NavigationGPSQuality.evaluate(accuracy: 34, fixAge: 0, approximate: false,
                                                     estimated: false, profile: profile), .reducedAccuracy)
        XCTAssertEqual(NavigationGPSQuality.evaluate(accuracy: 5, fixAge: 2, approximate: true,
                                                     estimated: false, profile: profile), .approximate)
        XCTAssertEqual(NavigationGPSQuality.evaluate(accuracy: 5, fixAge: 2, approximate: false,
                                                     estimated: true, profile: profile), .estimated)
        XCTAssertEqual(NavigationGPSQuality.evaluate(accuracy: 5, fixAge: 20, approximate: false,
                                                     estimated: false, profile: profile), .stale)
        XCTAssertEqual(NavigationGPSQuality.evaluate(accuracy: -1, fixAge: 0, approximate: false,
                                                     estimated: false, profile: profile), .unavailable)
    }

    func testImplausibleForwardJumpCannotAdvanceProgress() throws {
        let index = try XCTUnwrap(RouteGeometryIndex(straightRoute(length: 2_000)))
        let profile = NavigationProfile(mode: .driving)
        let epoch = Date(timeIntervalSince1970: 20_000)
        let firstFix = navigationFix(point(0, 0), time: epoch, speed: 30)
        let first = try XCTUnwrap(index.match(filtered(firstFix, course: 90), leg: 0, previous: nil,
                                               elapsed: 0, profile: profile))
        XCTAssertTrue(first.reliable)
        XCTAssertTrue(first.plausibleTravel)

        let jumpFix = navigationFix(point(1_000, 0), time: epoch.addingTimeInterval(1), speed: 30)
        let jump = try XCTUnwrap(index.match(filtered(jumpFix, course: 90), leg: 0, previous: first,
                                             elapsed: 1, profile: profile))
        XCTAssertFalse(jump.plausibleTravel)
        XCTAssertFalse(jump.reliable)
        XCTAssertLessThanOrEqual(jump.confidence, 0.25)

        let legitimateFix = navigationFix(point(25, 0), time: epoch.addingTimeInterval(1), speed: 30)
        let legitimate = try XCTUnwrap(index.match(filtered(legitimateFix, course: 90), leg: 0, previous: first,
                                                   elapsed: 1, profile: profile))
        XCTAssertTrue(legitimate.plausibleTravel)
        XCTAssertTrue(legitimate.reliable)
    }

    func testHighSpeedDeviationConfirmsAfterThreeSamples() throws {
        let epoch = Date(timeIntervalSince1970: 22_000)
        let profile = NavigationProfile(mode: .driving)
        var detector = DeviationDetector()
        let step = RouteManeuver(instruction: "Turn right", notice: nil, distance: 50,
                                 geometry: [point(0, 0), point(50, 0)], source: .appleDirections)
        let selected = route([point(0, 0), point(50, 0)], [step])
        let index = try XCTUnwrap(RouteGeometryIndex(selected))
        let maneuver = try XCTUnwrap(index.legs.first?.maneuvers.first)
        var result: NavigationDeviation?
        for (index, distance) in [50.0, 52.0, 54.0].enumerated() {
            let time = epoch.addingTimeInterval(Double(index) * 1.5)
            let fix = FilteredNavigationFix(
                raw: navigationFix(point(100, distance), time: time, speed: 30),
                point: point(100, distance), speed: 30, course: 90, isStationary: false
            )
            let match = NavigationMatch(
                point: point(100, 0), offset: 100, distance: distance, bearing: 90,
                segment: 0, reliable: true, confidence: 0.9, headingDelta: 90,
                isContested: false
            )
            result = detector.update(fix, match: match, profile: profile,
                                     upcoming: maneuver, upcomingDistance: 0)
        }
        XCTAssertEqual(result, .offRoute)
        XCTAssertEqual(detector.state, .confirmedOffRoute)
        XCTAssertTrue(["fastDivergence", "missedTurn", "lateralOffRoute"].contains(detector.lastRerouteReason ?? ""))
    }

    func testArrivalAcceptsBoundedVenueRadiusOnlyWhenStopped() throws {
        let route = straightRoute(length: 100)
        let index = try XCTUnwrap(RouteGeometryIndex(route))
        let destination = point(100, 40)
        var tracker = NavigationTracker(mode: .driving, index: index,
                                        targets: [.coordinate(destination)])
        let epoch = Date(timeIntervalSince1970: 23_000)
        let first = tracker.receive(navigationFix(point(99, 0), time: epoch, speed: 0.4), now: epoch)
        XCTAssertNil(first?.arrival)
        let secondTime = epoch.addingTimeInterval(2)
        let second = tracker.receive(navigationFix(point(100, 0), time: secondTime, speed: 0.4),
                                     now: secondTime)
        XCTAssertEqual(second?.arrival, .destination)
    }

    func testHeadingWraparoundKeepsTheShortArc() throws {
        let epoch = Date(timeIntervalSince1970: 23_500)
        let profile = NavigationProfile(mode: .driving)
        var heading = NavigationHeading()
        let northWest = FilteredNavigationFix(
            raw: navigationFix(point(0, 0), time: epoch, speed: 10),
            point: point(0, 0), speed: 10, course: 359, isStationary: false
        )
        XCTAssertEqual(heading.resolve(northWest, matchedBearing: nil, profile: profile), 359, accuracy: 0.5)
        let northEast = FilteredNavigationFix(
            raw: navigationFix(point(0, 0), time: epoch.addingTimeInterval(1), speed: 10),
            point: point(0, 0), speed: 10, course: 1, isStationary: false
        )
        let resolved = heading.resolve(northEast, matchedBearing: nil, profile: profile)
        XCTAssertLessThan(abs(NavigationMath.delta(0, resolved)), 5)
        XCTAssertEqual(NavigationMath.delta(359, 1), 2, accuracy: 0.001)
    }

    func testDeadReckoningIsDisplayOnlyAndBounded() throws {
        var filter = NavigationLocationFilter()
        let epoch = Date(timeIntervalSince1970: 24_000)
        let accepted = try XCTUnwrap(filter.accept(navigationFix(point(0, 0), time: epoch, speed: 10),
                                                   now: epoch, profile: NavigationProfile(mode: .driving),
                                                   simulation: false))
        XCTAssertFalse(accepted.isStationary)
        let estimate = try XCTUnwrap(filter.estimatedPosition(at: epoch.addingTimeInterval(3),
                                                              profile: NavigationProfile(mode: .driving)))
        XCTAssertEqual(estimate.distance(to: point(0, 0)), 30, accuracy: 3)
        XCTAssertNil(filter.estimatedPosition(at: epoch.addingTimeInterval(6),
                                              profile: NavigationProfile(mode: .driving)))
    }

    private func straightRoute(length: Double) -> RouteAlternative {
        let option = LegOption(name: "", distance: length, duration: length / 10,
                               geometry: [point(0, 0), point(length, 0)], steps: [],
                               notices: [], tolls: .unavailable, highways: .unavailable)
        return RouteAlternative(legs: [.init(index: 0, option: option, departure: .now, arrival: .now)])
    }

    private func route(_ points: [GeoPoint], _ steps: [RouteManeuver]) -> RouteAlternative {
        let option = LegOption(name: "", distance: 300, duration: 80, geometry: points, steps: steps,
                               notices: [], tolls: .unavailable, highways: .unavailable)
        return RouteAlternative(legs: [.init(index: 0, option: option, departure: .now, arrival: .now)])
    }

    private func navigationFix(_ point: GeoPoint, time: Date, speed: Double) -> NavigationFix {
        NavigationFix(point: point, time: time, accuracy: 5, speed: speed, speedAccuracy: 1,
                      course: 90, courseAccuracy: 5, compass: nil, simulated: false)
    }

    private func filtered(_ fix: NavigationFix, course: Double) -> FilteredNavigationFix {
        FilteredNavigationFix(raw: fix, point: fix.point, speed: fix.speed, course: course,
                              isStationary: false)
    }

    private func point(_ x: Double, _ y: Double) -> GeoPoint {
        GeoPoint(latitude: y / 111_195, longitude: x / 111_195)!
    }
}
