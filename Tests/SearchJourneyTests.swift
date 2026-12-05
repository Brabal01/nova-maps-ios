import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class SearchJourneyTests: XCTestCase {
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

        let second = makePlace("Kavárna", latitude: 49.5940, longitude: 17.2510)
        engine.installResolvedBatch([one, second], queryText: "kavarna", region: region)
        guard case let .results(manyResultsPlaces) = engine.state else {
            return XCTFail("Multiple results must finish in the results state")
        }
        XCTAssertEqual(Set(manyResultsPlaces.map(\.id)).count, 2)
        XCTAssertEqual(engine.places.count, 2)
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
