import Contacts
import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

/// V6.4 Checkpoint 2 — camera authority, rendered-viewport cap, and the Šantovka/Olomouc
/// relevance regression. Assertions target the final viewport and the resulting decision, never
/// only the intermediate `maximumSpanMeters` value.
@MainActor
final class V64CameraAndSearchRecoveryTests: XCTestCase {
    private let olomoucCenter = CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509)
    private let countryWideRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
        span: MKCoordinateSpan(latitudeDelta: 12.0, longitudeDelta: 16.0)
    )
    private let cityRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
        span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.09)
    )

    private func makePlace(name: String, lat: Double, lon: Double, city: String? = nil,
                           category: PlaceCategory? = nil) -> PlaceResult {
        let address = CNMutablePostalAddress()
        if let city { address.city = city }
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                                    postalAddress: address)
        let item = MKMapItem(placemark: placemark)
        item.name = name
        if let mk = category?.mapKitCategories.first { item.pointOfInterestCategory = mk }
        return PlaceResult(item: item, point: GeoPoint(latitude: lat, longitude: lon)!,
                           customSubtitle: city, customCategory: category)
    }

    // MARK: - Šantovka / Olomouc

    func testSantryovkaLocallyMatchedNameOverridesAmbiguityAtCountryZoom() {
        let results = [
            makePlace(name: "Galerie Šantovka", lat: 49.5871, lon: 17.2577, city: "Olomouc"),
            makePlace(name: "Šantovka", lat: 49.2270, lon: 16.5980, city: "Brno")
        ]
        let parsed = SearchIntentParser.parseText("Šantovka")
        XCTAssertEqual(parsed.intent, .specificPlace)

        let partition = SearchSpatialAnalyzer.partition(
            results: results, parsed: parsed, viewport: countryWideRegion, userLocation: nil
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: countryWideRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )

        // "Galerie Šantovka" contains the query token, so the match is strong: the planner must
        // auto-select it (open the detail and focus), which prefix-only matching refused to do.
        XCTAssertEqual(decision.strategy, .focusPoint)
        XCTAssertEqual(decision.reason, "specificPlaceFocus")
        XCTAssertEqual(decision.maximumSpanMeters, 1_200)
        XCTAssertTrue(decision.autoSelectSingleResult)
        XCTAssertEqual(decision.targetPoints.first?.latitude ?? 0, 49.5871, accuracy: 0.0001)
    }

    func testSantryovkaWithoutDiacriticsResolvesIdentically() {
        let results = [
            makePlace(name: "Galerie Šantovka", lat: 49.5871, lon: 17.2577, city: "Olomouc"),
            makePlace(name: "Šantovka", lat: 49.2270, lon: 16.5980, city: "Brno")
        ]
        let parsed = SearchIntentParser.parseText("Santovka")
        let partition = SearchSpatialAnalyzer.partition(
            results: results, parsed: parsed, viewport: countryWideRegion, userLocation: nil
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: countryWideRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .focusPoint)
        XCTAssertEqual(decision.reason, "specificPlaceFocus")
    }

    func testLocalChainFromCountryZoomStillFitsTheLocalBranches() {
        let results = [
            makePlace(name: "Lidl", lat: 49.5890, lon: 17.2460, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.6050, lon: 17.2740, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl", lat: 50.0755, lon: 14.4378, city: "Prague", category: .supermarkets)
        ]
        let parsed = SearchIntentParser.parseText("Lidl")
        XCTAssertEqual(parsed.intent, .localChain)

        let partition = SearchSpatialAnalyzer.partition(
            results: results, parsed: parsed, viewport: countryWideRegion, userLocation: nil
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: countryWideRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )

        XCTAssertEqual(decision.strategy, .fitLocalCluster)
        XCTAssertEqual(decision.maximumSpanMeters, SearchSpatialAnalyzer.defaultLocalRadiusMeters)
        // The Prague branch must not drag the camera out of Olomouc.
        XCTAssertTrue(decision.targetPoints.allSatisfy { $0.latitude > 49.5 })
    }

    func testExplicitDistantPlaceStillFliesToTheDestination() {
        let results = [makePlace(name: "Eiffel Tower", lat: 48.8584, lon: 2.2945, city: "Paris")]
        let parsed = SearchIntentParser.parseText("Eiffel Tower")
        let partition = SearchSpatialAnalyzer.partition(
            results: results, parsed: parsed, viewport: olomoucRegion(), userLocation: nil
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: olomoucRegion(),
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .focusPoint)
        XCTAssertEqual(decision.targetPoints.first?.latitude ?? 0, 48.8584, accuracy: 0.002)
    }

    func testManualPanDuringLoadStillWins() {
        let results = [makePlace(name: "Galerie Šantovka", lat: 49.5871, lon: 17.2577, city: "Olomouc")]
        let parsed = SearchIntentParser.parseText("Šantovka")
        let partition = SearchSpatialAnalyzer.partition(
            results: results, parsed: parsed, viewport: countryWideRegion, userLocation: nil
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: countryWideRegion,
            movedWhileSearching: true, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .keepCurrent)
        XCTAssertEqual(decision.reason, "manualPanDuringLoad")
    }

    private func olomoucRegion() -> MKCoordinateRegion { cityRegion }

    // MARK: - Rendered viewport, not the intermediate cap

    func testEdgePaddingInflationAccountsForTheResultsPanel() {
        let padding = MapGeometrySafety.safeEdgePadding(
            top: 84, left: 24, bottom: 310, right: 70, bounds: CGSize(width: 393, height: 852)
        )
        let inflation = SearchCameraController.edgePaddingInflation(
            bounds: CGSize(width: 393, height: 852), padding: padding
        )
        // 852 / (852 - 84 - 310) = 1.86
        XCTAssertEqual(inflation, 1.86, accuracy: 0.02)
        XCTAssertGreaterThan(inflation, 1.5)
    }

    func testAppliedCameraKeepsRenderedSpanInsideTheCap() throws {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        map.layoutMargins = UIEdgeInsets(top: 54, left: 0, bottom: 320, right: 0)
        map.layoutIfNeeded()

        let origin = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let nearby = [
            GeoPoint(latitude: 49.5890, longitude: 17.2460)!,
            GeoPoint(latitude: 49.6050, longitude: 17.2740)!,
            GeoPoint(latitude: 49.5970, longitude: 17.2600)!
        ]
        let decision = SearchCameraDecision(
            strategy: .fitLocalCluster,
            reason: "testRenderedSpan",
            targetPoints: nearby,
            minimumSpanMeters: 900,
            maximumSpanMeters: 22_000
        )
        map.setRegion(MKCoordinateRegion(center: origin.coordinate,
                                         span: MKCoordinateSpan(latitudeDelta: 12, longitudeDelta: 16)),
                      animated: false)
        SearchCameraController.apply(decision, to: map, animated: false)

        let rendered = MapCameraCoordinator.visibleSpanMeters(of: map.region)
        guard rendered.isFinite, rendered > 0, rendered < 5_000_000 else {
            throw XCTSkip("MKMapView did not apply the visible rect in this environment")
        }
        XCTAssertLessThanOrEqual(rendered, 22_000 * 1.15)
        XCTAssertGreaterThanOrEqual(rendered, 900 * 0.5)
    }

    // MARK: - Camera authority

    func testCameraAuthorityBlocksEveryStaleContext() {
        let coordinator = MapCameraCoordinator()
        XCTAssertTrue(coordinator.permits(.searchResults))

        let searchToken = coordinator.token()
        coordinator.claim(.routePlanning, reason: "routePlannerOpen")

        XCTAssertEqual(coordinator.authority, .routePlanning)
        XCTAssertFalse(coordinator.isCurrent(searchToken, for: .searchResults))
        XCTAssertFalse(coordinator.isCurrent(searchToken, for: .selectedPlace))
        XCTAssertFalse(coordinator.permits(.searchResults))
        XCTAssertTrue(coordinator.isCurrent(coordinator.token(), for: .activeNavigation))

        coordinator.reset(to: .browse, reason: "routePlannerClosed")
        XCTAssertTrue(coordinator.permits(.searchResults))
        XCTAssertTrue(coordinator.permits(.selectedPlace))
    }

    func testVisibleSpanMetersMatchesRegionDimensions() {
        let region = MKCoordinateRegion(
            center: olomoucCenter,
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        )
        let span = MapCameraCoordinator.visibleSpanMeters(of: region)
        // 0.01° latitude ≈ 1 113 m; longitude at 49.59° is shorter, so latitude dominates.
        XCTAssertEqual(span, 1_113, accuracy: 15)
    }

    // MARK: - Strong title matching

    func testStrongTitleMatchHandlesContainmentDiacriticsAndAbbreviations() {
        XCTAssertTrue(SearchIntentParser.isStrongTitleMatch("Galerie Šantovka", query: "Šantovka"))
        XCTAssertTrue(SearchIntentParser.isStrongTitleMatch("Galerie Šantovka", query: "santovka"))
        XCTAssertTrue(SearchIntentParser.isStrongTitleMatch("Lidl Olomouc", query: "Lidl"))
        XCTAssertTrue(SearchIntentParser.isStrongTitleMatch("McDonald's Praha", query: "mcdonalds"))
        XCTAssertTrue(SearchIntentParser.isStrongTitleMatch("Šantovka Olomouc", query: "Šantovka Olomouc"))

        XCTAssertFalse(SearchIntentParser.isStrongTitleMatch("Eiffel Tower", query: "Eiffelova věž"))
        XCTAssertFalse(SearchIntentParser.isStrongTitleMatch("Globus", query: "Lidl"))
        XCTAssertFalse(SearchIntentParser.isStrongTitleMatch("", query: "Lidl"))
    }
}
