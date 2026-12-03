import Contacts
import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V633MapRenderingAndMarkersTests: XCTestCase {
    private let olomoucRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
        span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.08)
    )

    private func makePlace(name: String, lat: Double, lon: Double, category: PlaceCategory? = .supermarkets) -> PlaceResult {
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
        let item = MKMapItem(placemark: placemark)
        item.name = name
        if let mk = category?.mapKitCategories.first { item.pointOfInterestCategory = mk }
        return PlaceResult(item: item, point: GeoPoint(latitude: lat, longitude: lon)!, customCategory: category)
    }

    func testViewportAwareSelectionRevealsLoadedResultsAfterManualPan() {
        let olomoucPlace = makePlace(name: "Lidl Olomouc", lat: 49.5938, lon: 17.2509)
        let praguePlace = makePlace(name: "Lidl Praha", lat: 50.0755, lon: 14.4378)

        let inOlomouc = SearchMapMarkerLayout.selectVisible(
            results: [olomoucPlace, praguePlace],
            selectedID: nil,
            region: olomoucRegion,
            viewportSize: CGSize(width: 390, height: 844)
        )
        XCTAssertEqual(inOlomouc.map(\.title), ["Lidl Olomouc"])

        let pragueRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 50.0755, longitude: 14.4378),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.10)
        )
        let inPrague = SearchMapMarkerLayout.selectVisible(
            results: [olomoucPlace, praguePlace],
            selectedID: nil,
            region: pragueRegion,
            viewportSize: CGSize(width: 390, height: 844)
        )
        XCTAssertEqual(inPrague.map(\.title), ["Lidl Praha"])
    }

    func testCollisionAwareLabelPlacementPrioritizesSelectedAndPreventsOverlap() {
        let selectedID = UUID()
        let overlappingID = UUID()
        let spacedID = UUID()

        let candidates = [
            SearchMapMarkerLayout.LabelCandidate(id: overlappingID, screenPoint: CGPoint(x: 195, y: 300), priority: 0, isSelected: false),
            SearchMapMarkerLayout.LabelCandidate(id: selectedID, screenPoint: CGPoint(x: 200, y: 302), priority: 5, isSelected: true),
            SearchMapMarkerLayout.LabelCandidate(id: spacedID, screenPoint: CGPoint(x: 200, y: 420), priority: 1, isSelected: false)
        ]

        let visible = SearchMapMarkerLayout.assignVisibleLabels(
            candidates: candidates,
            viewportSize: CGSize(width: 390, height: 844)
        )
        XCTAssertTrue(visible.contains(selectedID), "Selected pin must always show its title")
        XCTAssertFalse(visible.contains(overlappingID), "Overlapping lower-priority pin must yield to selected pin")
        XCTAssertTrue(visible.contains(spacedID), "Well-spaced relevant pin must show its title")
    }

    func testSelectedPinNeverClustersAndUsesCrimsonTintAndHighestPriority() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        map.setRegion(olomoucRegion, animated: false)
        let markers = SearchMapMarkers()
        let p1 = makePlace(name: "Lidl", lat: 49.5938, lon: 17.2509, category: .supermarkets)
        let p2 = makePlace(name: "Albert", lat: 49.5945, lon: 17.2520, category: .supermarkets)

        markers.update(on: map, results: [p1, p2], selected: p1.id)
        let ann1 = SearchResultAnnotation(place: p1)
        let ann2 = SearchResultAnnotation(place: p2)

        let selectedView = markers.view(for: ann1, on: map)
        XCTAssertNil(selectedView.clusteringIdentifier)
        XCTAssertEqual(selectedView.displayPriority, .required)
        XCTAssertEqual(selectedView.zPriority, .max)
        XCTAssertEqual(selectedView.titleVisibility, .visible)
        XCTAssertEqual(selectedView.markerTintColor, SearchMapMarkers.selectedPinTint)

        let normalView = markers.view(for: ann2, on: map)
        XCTAssertEqual(normalView.clusteringIdentifier, "nova-search")
        XCTAssertEqual(normalView.markerTintColor, PlaceCategory.supermarkets.markerTint)
    }

    func testClusterTapZoomsSeparableMembersAndShowsListForSameBuilding() {
        // Separable cluster (~600 m apart) at city zoom -> smooth zoom in, NEVER zoom out
        let separated = [
            GeoPoint(latitude: 49.5900, longitude: 17.2480)!,
            GeoPoint(latitude: 49.5955, longitude: 17.2530)!
        ]
        let actionZoom = SearchMapMarkerLayout.clusterTapAction(memberPoints: separated, currentRegion: olomoucRegion)
        if case let .zoom(target) = actionZoom {
            XCTAssertLessThan(target.span.latitudeDelta, olomoucRegion.span.latitudeDelta)
        } else {
            XCTFail("Expected .zoom for separable cluster")
        }

        // Same-building businesses (~8 m apart) -> compact list
        let sameBuilding = [
            GeoPoint(latitude: 49.59380, longitude: 17.25090)!,
            GeoPoint(latitude: 49.59385, longitude: 17.25095)!
        ]
        let actionList = SearchMapMarkerLayout.clusterTapAction(memberPoints: sameBuilding, currentRegion: olomoucRegion)
        XCTAssertEqual(actionList, .showList)
    }

    func testDiffBasedMarkerUpdatesPreserveUnchangedAnnotationsWithoutFlicker() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        map.setRegion(olomoucRegion, animated: false)
        let markers = SearchMapMarkers()
        let p1 = makePlace(name: "Café A", lat: 49.5938, lon: 17.2509, category: .cafes)
        let p2 = makePlace(name: "Café B", lat: 49.5960, lon: 17.2540, category: .cafes)

        markers.update(on: map, results: [p1, p2], selected: nil)
        let firstAnnotations = Set(map.annotations.compactMap { ($0 as? SearchResultAnnotation).map(ObjectIdentifier.init) })
        XCTAssertEqual(firstAnnotations.count, 2)

        // Repeat identical batch -> exact same annotation object instances must remain (no remove/re-add flicker)
        markers.update(on: map, results: [p1, p2], selected: nil)
        let secondAnnotations = Set(map.annotations.compactMap { ($0 as? SearchResultAnnotation).map(ObjectIdentifier.init) })
        XCTAssertEqual(firstAnnotations, secondAnnotations)
    }
}
