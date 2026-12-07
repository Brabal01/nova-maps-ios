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
        XCTAssertFalse(coordinator.presentIfCurrent(.settings, generation: staleGeneration))
        XCTAssertNil(coordinator.destination)
        XCTAssertFalse(coordinator.isPresented)

        coordinator.present(.savedPlaces)
        let currentGeneration = coordinator.generation
        XCTAssertTrue(coordinator.presentIfCurrent(.settings, generation: currentGeneration))
        XCTAssertEqual(coordinator.destination, .settings)

        coordinator.present(.recovery)
        XCTAssertEqual(coordinator.modal, .recovery)
        XCTAssertNil(coordinator.destination)
        XCTAssertTrue(coordinator.isPresented)
        coordinator.dismiss()
        XCTAssertNil(coordinator.modal)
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

    func testPanelHeightEditingUsesKeyboardReducedViewportWithoutOverflow() {
        // iPhone 14 keyboard-reduced GeometryReader height (~461 pt)
        let editingExpanded = PanelHeight.expanded.contentHeight(in: 461, editing: true)
        XCTAssertGreaterThanOrEqual(editingExpanded, 300)
        XCTAssertLessThanOrEqual(editingExpanded, 461 - 120)

        // Compact landscape keyboard height (~180 pt)
        let landscapeEditing = PanelHeight.expanded.contentHeight(in: 180, editing: true)
        XCTAssertGreaterThanOrEqual(landscapeEditing, 88)
        XCTAssertLessThan(landscapeEditing, 180)

        // Non-editing compact collapses to 0, results compact stays 58
        XCTAssertEqual(PanelHeight.compact.contentHeight(in: 760, editing: false, results: false), 0)
        XCTAssertEqual(PanelHeight.compact.contentHeight(in: 760, editing: false, results: true), 58)
        XCTAssertEqual(PanelHeight.expanded.contentHeight(in: 0, editing: true), 0)
    }

    func testContinuousPanelStopsAtReleaseHeightForBothBottomAndTopAnchors() {
        let heights: [CGFloat] = [120, 280, 520]
        // Bottom-anchored drag: 5 distinct non-preset release heights
        for delta in [-40.0, -95.0, -175.0, -240.0, -310.0] {
            let result = PanelDrag.release(from: 120, translation: delta, heights: heights, inverted: false)
            let settled = PanelDrag.settledHeight(heights: heights, selection: result.preset, position: result.position)
            XCTAssertEqual(settled, 120 - delta, accuracy: 1.0)
        }
        // Top-anchored drag (Light Search Ref 10): dragging down increases height and holds exact release height
        for delta in [35.0, 110.0, 190.0, 275.0, 340.0] {
            let result = PanelDrag.release(from: 120, translation: delta, heights: heights, inverted: true)
            let settled = PanelDrag.settledHeight(heights: heights, selection: result.preset, position: result.position)
            XCTAssertEqual(settled, 120 + delta, accuracy: 1.0)
        }
        // Home / RoutePreview / PlaceDetail proportions on iPhone 14 usable viewport (760 pt)
        // The collapsed Home position is a low position: the drag handle plus one short
        // contextual row. The fuller Home layout stays in the middle position.
        let homeCompact = PanelHeight.compact.contentHeight(in: 760, editing: false, home: true)
        XCTAssertEqual(homeCompact, PanelHeight.compactHomeContentHeight, accuracy: 0.01)
        XCTAssertLessThanOrEqual(homeCompact + 28, 84, "The collapsed Home panel must stay compact")
        let homeMiddle = PanelHeight.middle.contentHeight(in: 760, editing: false, home: true)
        XCTAssertGreaterThanOrEqual(homeMiddle, 280)
        let routeMid = PanelHeight.middle.contentHeight(in: 760, editing: false, routePreview: true)
        XCTAssertGreaterThanOrEqual(routeMid, 270)
        XCTAssertLessThanOrEqual(routeMid, 355)
    }

    private func place(_ name: String, at point: GeoPoint) -> PlaceResult {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate))
        item.name = name
        return PlaceResult(item: item, point: point)
    }
}
