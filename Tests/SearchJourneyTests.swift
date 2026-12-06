import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class SearchJourneyTests: XCTestCase {
    func testLocalMatchesIgnoreDiacriticsAndKeepHouseNumbersDistinct() {
        let query = LocalSearchQuery("sant olom 42")
        XCTAssertTrue(query.matches("Galerie Šantovka", "Polská 42, Olomouc"))
        XCTAssertFalse(query.matches("Galerie Šantovka", "Polská 12, Olomouc"))
        XCTAssertTrue(LocalSearchQuery("東京").matches("東京駅"))
        XCTAssertFalse(LocalSearchQuery(" ").matches("Galerie Šantovka"))
    }

    func testZeroOneAndManyResultsKeepBatchAndReturnContext() throws {
        let engine = SearchEngine(provider: ApplePlaceSearchProvider())
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )

        engine.installResolvedBatch([], queryText: "nothing", region: region)
        if case .empty = engine.state {
            // expected
        } else {
            XCTFail("Zero results must finish in the empty state")
        }
        XCTAssertNotNil(engine.batch)

        let one = makePlace("Kavárna", latitude: 49.5938, longitude: 17.2509)
        engine.installResolvedBatch([one], queryText: "kavarna", region: region)
        guard case let .results(oneResultPlaces) = engine.state else {
            return XCTFail("One result must finish in the results state")
        }
        XCTAssertEqual(oneResultPlaces.map(\.id), [one.id])
        let waypoint = RouteWaypoint(place: one)
        XCTAssertEqual(waypoint.point, one.point)

        var presentation = ExplorerPresentation()
        presentation.beginSearch()
        presentation.submitSearch()
        let batchID = engine.batch?.id
        XCTAssertTrue(presentation.showsSearchMarkers)
        presentation.selectPlace()
        XCTAssertEqual(presentation.context, .place)
        presentation.closePlace()
        XCTAssertEqual(presentation.context, .search)
        XCTAssertEqual(presentation.height, .middle)
        XCTAssertEqual(engine.batch?.id, batchID)
        XCTAssertEqual(engine.places.map(\.id), [one.id])

        let second = makePlace("Bistro", latitude: 49.5940, longitude: 17.2510)
        engine.installResolvedBatch([one, second], queryText: "kavarna", region: region)
        guard case let .results(manyResultsPlaces) = engine.state else {
            return XCTFail("Multiple results must finish in the results state")
        }
        XCTAssertEqual(Set(manyResultsPlaces.map(\.id)).count, 2)
        XCTAssertEqual(engine.places.count, 2)
    }

    func testThrottledAndOfflineFailuresPreserveUserQueryAndClassifyReason() async {
        final class FailingProvider: PlaceSearchProvider {
            var errorToThrow: Error = RoutingIssue.throttled
            func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                         onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {}
            func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
                throw errorToThrow
            }
            func cancelSuggestions() {}
            func cancelSearch() {}
        }

        let provider = FailingProvider()
        let engine = SearchEngine(provider: provider)
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )

        engine.query = "Kavárna Olomouc"
        engine.run(.text("Kavárna Olomouc"), region: region, bypassCache: true)
        try? await Task.sleep(for: .milliseconds(60))
        if case .failed = engine.state {
            XCTAssertEqual(engine.failureReason, .throttled)
            XCTAssertEqual(engine.query, "Kavárna Olomouc")
            XCTAssertEqual(engine.diagnostics.requestState, "throttled")
        } else {
            XCTFail("Expected failed state on HTTP 429 throttled response")
        }

        provider.errorToThrow = RoutingIssue.offline
        engine.run(.text("Kavárna Olomouc"), region: region, bypassCache: true)
        try? await Task.sleep(for: .milliseconds(60))
        if case .failed = engine.state {
            XCTAssertEqual(engine.failureReason, .offline)
            XCTAssertEqual(engine.query, "Kavárna Olomouc")
            XCTAssertEqual(engine.diagnostics.requestState, "offline")
        } else {
            XCTFail("Expected failed state on offline response")
        }
    }

    private func makePlace(_ name: String, latitude: Double, longitude: Double) -> PlaceResult {
        let item = MKMapItem(placemark: MKPlacemark(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        ))
        item.name = name
        return PlaceResult(
            item: item,
            point: GeoPoint(latitude: latitude, longitude: longitude)!,
            provider: .appleMaps
        )
    }
}
