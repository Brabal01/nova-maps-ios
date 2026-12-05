import MapKit
import XCTest
@testable import NovaMaps

final class ExplorerPresentationTests: XCTestCase {
    func testResultDetailKeepsSearchAndReturnsToResults() {
        var presentation = ExplorerPresentation()
        XCTAssertEqual(presentation.height, .compact)
        presentation.beginSearch()
        XCTAssertEqual(presentation.height, .expanded)
        XCTAssertTrue(presentation.showsSearchMarkers)
        presentation.selectPlace()
        XCTAssertEqual(presentation.context, .place)
        XCTAssertEqual(presentation.height, .middle)
        XCTAssertTrue(presentation.showsSearchMarkers)

        presentation.closePlace()
        XCTAssertEqual(presentation.context, .search)
        XCTAssertEqual(presentation.height, .expanded)
        presentation.cancelSearch()
        XCTAssertFalse(presentation.showsSearchMarkers)
        XCTAssertEqual(presentation.height, .compact)
    }

    func testMeasurementSuppressesResultsAndDoesNotReplaceItsContextOnMapTap() {
        var presentation = ExplorerPresentation()
        presentation.beginSearch()
        presentation.selectPlace()
        presentation.startMeasurement()
        presentation.selectPlace()
        XCTAssertEqual(presentation.context, .measurement)
        XCTAssertFalse(presentation.showsSearchMarkers)
        presentation.endMeasurement(keepPlace: true)
        XCTAssertEqual(presentation.context, .place)
        XCTAssertEqual(presentation.placeReturn, .search)

        presentation.sheet = .settings
        presentation.sheet = .layers
        XCTAssertEqual(presentation.sheet, .layers)
        XCTAssertEqual(presentation.context, .place)
    }

    @MainActor
    func testSheetCoordinatorOwnsOneModalDestinationAndDismissal() {
        let coordinator = SheetCoordinator()
        XCTAssertFalse(coordinator.isPresented)
        coordinator.present(.settings)
        XCTAssertEqual(coordinator.destination, .settings)
        coordinator.present(.savedPlaces)
        XCTAssertEqual(coordinator.destination, .savedPlaces)
        coordinator.dismiss()
        XCTAssertNil(coordinator.destination)
        XCTAssertFalse(coordinator.isPresented)

        let staleGeneration = coordinator.generation
        coordinator.dismiss()
        XCTAssertFalse(coordinator.presentIfCurrent(.sheet(.settings), generation: staleGeneration))
        XCTAssertNil(coordinator.modal)
        XCTAssertFalse(coordinator.isPresented)

        coordinator.present(.savedPlaces)
        let currentGeneration = coordinator.generation
        XCTAssertTrue(coordinator.presentIfCurrent(.sheet(.settings), generation: currentGeneration))
        XCTAssertEqual(coordinator.destination, .settings)
    }

    @MainActor
    func testResultMarkersStayStableAndLeaveWithSearchContext() throws {
        let map = MKMapView()
        let markers = SearchMapMarkers()
        let point = try XCTUnwrap(GeoPoint(latitude: 49.59, longitude: 17.25))
        let first = place("A", at: point)
        let duplicate = place("A", at: point)
        let second = place("B", at: point)
        let results = PlaceResult.unique([first, duplicate, second])
        XCTAssertEqual(results.map(\.id), [first.id, second.id])

        markers.update(on: map, results: results, selected: nil)
        let originals = map.annotations.compactMap { $0 as? SearchResultAnnotation }
        XCTAssertEqual(originals.count, 2)
        markers.update(on: map, results: results, selected: nil)
        let repeated = map.annotations.compactMap { $0 as? SearchResultAnnotation }
        XCTAssertEqual(Set(originals.map(ObjectIdentifier.init)), Set(repeated.map(ObjectIdentifier.init)))

        markers.update(on: map, results: results, selected: first.id)
        let selected = try XCTUnwrap(map.annotations.compactMap { $0 as? SearchResultAnnotation }
            .first { $0.place.id == first.id })
        let view = markers.view(for: selected, on: map)
        XCTAssertNil(view.clusteringIdentifier)
        XCTAssertTrue(view.accessibilityTraits.contains(.selected))

        markers.update(on: map, results: [], selected: nil)
        XCTAssertTrue(map.annotations.isEmpty)
    }

    private func place(_ name: String, at point: GeoPoint) -> PlaceResult {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate))
        item.name = name
        return PlaceResult(item: item, point: point)
    }
}
