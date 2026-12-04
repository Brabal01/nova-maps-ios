import XCTest
@testable import NovaMaps

@MainActor
final class V68InsertionPlannerTests: XCTestCase {
    func testTapBeforeFirstRemainingStopInsertsAtFront() throws {
        let fixture = try makeFixture()
        let tap = point(49.5905)
        XCTAssertEqual(NavigationInsertionPlanner.bestIndex(for: tap,
                                                             remaining: fixture.remaining,
                                                             geometry: fixture.geometry), 0)
    }

    func testTapBetweenStopsInsertsBeforeTheNextOne() throws {
        let fixture = try makeFixture()
        let tap = point(49.5915)
        XCTAssertEqual(NavigationInsertionPlanner.bestIndex(for: tap,
                                                             remaining: fixture.remaining,
                                                             geometry: fixture.geometry), 1)
    }

    func testTapBeyondDestinationInsertsBeforeDestination() throws {
        let fixture = try makeFixture()
        let tap = point(49.594)
        XCTAssertEqual(NavigationInsertionPlanner.bestIndex(for: tap,
                                                             remaining: fixture.remaining,
                                                             geometry: fixture.geometry), 2)
    }

    func testSingleRemainingTargetKeepsDestinationLast() throws {
        let fixture = try makeFixture()
        let destination = try XCTUnwrap(fixture.remaining.last)
        XCTAssertEqual(NavigationInsertionPlanner.bestIndex(for: point(49.594),
                                                             remaining: [destination],
                                                             geometry: fixture.geometry), 0)
    }

    private func makeFixture() throws -> (geometry: RouteGeometryIndex, remaining: [RouteWaypoint]) {
        let points = [point(49.5900), point(49.5910), point(49.5920), point(49.5930)]
        let option = LegOption(name: "", distance: 450, duration: 90, geometry: points,
                               steps: [], notices: [], tolls: .unavailable, highways: .unavailable)
        let leg = RouteLeg(index: 0, option: option, departure: .now, arrival: .now)
        let geometry = try XCTUnwrap(RouteGeometryIndex(RouteAlternative(legs: [leg])))
        let remaining = points.dropFirst().enumerated().map { index, point in
            RouteWaypoint.coordinate(point, title: "P\(index + 1)")
        }
        return (geometry, remaining)
    }

    private func point(_ latitude: Double) -> GeoPoint {
        GeoPoint(latitude: latitude, longitude: 17.25)!
    }
}
