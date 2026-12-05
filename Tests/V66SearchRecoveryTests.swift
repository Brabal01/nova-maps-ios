import MapKit
import XCTest
@testable import NovaMaps

final class V66SearchRecoveryTests: XCTestCase {
    private let olomouc = CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509)

    @MainActor
    func testCategorySubmissionDoesNotStartAutocompleteAndSurvivesLateCallback() async throws {
        let provider = V66StubProvider()
        let engine = SearchEngine(provider: provider)
        let region = categoryRegion()
        let local = result("Restaurace Na Dlouhé", latitude: 49.5945, longitude: 17.2515)
        provider.results = [local]

        engine.userEditedQuery("Restau", region: region)
        try await Task.sleep(for: .milliseconds(340))
        XCTAssertEqual(provider.suggestCount, 1)

        engine.submitCategory(.restaurants, region: region, entryPoint: .mainSearchPanel)
        await waitFor { engine.batch != nil }

        XCTAssertEqual(engine.query, PlaceCategory.restaurants.displayTitle)
        XCTAssertEqual(engine.places.map(\.title), [local.title])
        XCTAssertEqual(engine.diagnostics.entryPoint, .mainSearchPanel)
        XCTAssertEqual(engine.diagnostics.action, .category)
        XCTAssertEqual(engine.diagnostics.committedCategory, PlaceCategory.restaurants.rawValue)
        XCTAssertGreaterThanOrEqual(engine.diagnostics.autocompleteCancelled, 1)
        XCTAssertEqual(provider.suggestCount, 1, "A programmatic category title must not start autocomplete")

        let distant = suggestion(title: "Restaurace 29", subtitle: "Boskovice")
        provider.suggestCallbacks.last?([distant])

        XCTAssertEqual(engine.places.map(\.title), [local.title],
                       "A late autocomplete callback must never replace a committed category batch")
        if case .results = engine.state {} else {
            XCTFail("Committed results must remain in results state")
        }
    }

    @MainActor
    func testLocalCategoryRejectsDistantResultsAndFiltersMarkers() async throws {
        let provider = V66StubProvider()
        provider.results = [
            result("Restaurace Na Dlouhé", latitude: 49.5945, longitude: 17.2515),
            result("Restaurace 29", latitude: 49.3630, longitude: 16.6440),
            result("Restaurace Q", latitude: 49.1951, longitude: 16.6068)
        ]
        let engine = SearchEngine(provider: provider)
        engine.submitCategory(.restaurants, region: categoryRegion(), entryPoint: .upperCategoryStrip)
        await waitFor { engine.batch != nil }

        XCTAssertEqual(engine.places.map(\.title), ["Restaurace Na Dlouhé"])
        XCTAssertEqual(engine.diagnostics.rejectedDistantCount, 2)
        XCTAssertEqual(engine.diagnostics.locallyRelevantCount, 1)
        XCTAssertEqual(engine.diagnostics.cameraTargetCount, 1)
        XCTAssertEqual(engine.partition?.allResults.map(\.title), ["Restaurace Na Dlouhé"])
    }

    @MainActor
    func testBothCategoryEntryPointsProduceEquivalentBatch() async throws {
        let data = [
            result("Kikiriki", latitude: 49.5940, longitude: 17.2510),
            result("Hi5h", latitude: 49.5960, longitude: 17.2540)
        ]
        let upperProvider = V66StubProvider()
        upperProvider.results = data
        let mainProvider = V66StubProvider()
        mainProvider.results = data
        let upper = SearchEngine(provider: upperProvider)
        let main = SearchEngine(provider: mainProvider)

        upper.submitCategory(.restaurants, region: categoryRegion(), entryPoint: .upperCategoryStrip)
        main.submitCategory(.restaurants, region: categoryRegion(), entryPoint: .mainSearchPanel)
        await waitFor { upper.batch != nil && main.batch != nil }

        XCTAssertEqual(upper.places.map(\.title), main.places.map(\.title))
        XCTAssertEqual(upper.diagnostics.committedCategory, main.diagnostics.committedCategory)
        XCTAssertEqual(upper.diagnostics.action, main.diagnostics.action)
        XCTAssertEqual(upper.diagnostics.entryPoint, .upperCategoryStrip)
        XCTAssertEqual(main.diagnostics.entryPoint, .mainSearchPanel)
    }

    @MainActor
    func testExplicitRemoteLocalityKeepsDistantResults() async throws {
        let provider = V66StubProvider()
        let brno = result("Restaurace Q", latitude: 49.1951, longitude: 16.6068)
        provider.results = [brno]
        let engine = SearchEngine(provider: provider)

        engine.run(.text("Restaurace Brno"), region: categoryRegion(),
                   entryPoint: .typedSearch, action: .text)
        await waitFor { engine.batch != nil }

        XCTAssertEqual(engine.places.map(\.title), [brno.title])
        XCTAssertEqual(engine.diagnostics.rejectedDistantCount, 0)
        XCTAssertEqual(engine.diagnostics.intent, .categoryInCity)
    }

    @MainActor
    func testSearchWiderAreaActuallyBypassesLocalEligibility() async throws {
        let provider = V66StubProvider()
        let brno = result("Restaurace Q", latitude: 49.1951, longitude: 16.6068)
        provider.results = [brno]
        let engine = SearchEngine(provider: provider)

        engine.submitCategory(.restaurants, region: categoryRegion(), entryPoint: .mainSearchPanel)
        await waitForEmpty(engine)
        XCTAssertTrue(engine.places.isEmpty)

        engine.searchWiderArea(from: categoryRegion())
        await waitFor { engine.batch != nil && !engine.places.isEmpty }

        XCTAssertEqual(engine.places.map(\.title), [brno.title])
        XCTAssertEqual(engine.diagnostics.action, .widerArea)
        XCTAssertEqual(engine.diagnostics.entryPoint, .searchWiderArea)
    }

    @MainActor
    func testSearchThisAreaRestrictsCommittedResultsToViewport() async throws {
        let provider = V66StubProvider()
        provider.results = [
            result("Inside", latitude: 49.5940, longitude: 17.2510),
            result("Outside", latitude: 49.7000, longitude: 17.4000)
        ]
        let engine = SearchEngine(provider: provider)
        engine.run(.category(.restaurants), region: categoryRegion(), inArea: true,
                   entryPoint: .searchThisArea, action: .areaSearch)
        await waitFor { engine.batch != nil }

        XCTAssertEqual(engine.places.map(\.title), ["Inside"])
        XCTAssertEqual(engine.diagnostics.rejectedDistantCount, 1)
        XCTAssertEqual(engine.diagnostics.intent, .visibleArea)
    }

    func testPhotonCategoryURLUsesQlessIncludeFiltersAndBoundingBox() throws {
        let region = MKCoordinateRegion(center: olomouc, latitudinalMeters: 12_000, longitudinalMeters: 12_000)
        let url = try XCTUnwrap(PhotonPlaceSearchProvider.buildRequestURL(
            query: "",
            region: region,
            inVisibleRegion: true,
            limit: 18,
            includeCategories: ["osm.amenity.restaurant", "osm.amenity.fast_food"]
        ))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertNil(items["q"])
        XCTAssertEqual(items["include"], "osm.amenity.restaurant,osm.amenity.fast_food")
        XCTAssertNotNil(items["bbox"])
        XCTAssertNotNil(items["lat"])
        XCTAssertNotNil(items["lon"])
        XCTAssertEqual(items["limit"], "18")
    }

    func testPhotonCategoryFiltersCoverApprovedCategories() {
        XCTAssertEqual(PhotonPlaceSearchProvider.categoryIncludeFilters(for: .restaurants),
                       ["osm.amenity.restaurant", "osm.amenity.fast_food"])
        XCTAssertEqual(PhotonPlaceSearchProvider.categoryIncludeFilters(for: .pharmacies),
                       ["osm.amenity.pharmacy"])
        XCTAssertEqual(PhotonPlaceSearchProvider.categoryIncludeFilters(for: .parking),
                       ["osm.amenity.parking"])
    }

    @MainActor
    func testHybridAugmentationTriggersBelowSixLocalResults() {
        let center = try? XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        let five = (0..<5).map { index in
            result("Local \(index)", latitude: 49.594 + Double(index) * 0.001, longitude: 17.251)
        }
        XCTAssertTrue(HybridSearchQualityEvaluator.shouldAugmentWithSecondary(
            primaryResults: five, query: .category(.restaurants), center: center, lowDataMode: false
        ))
        let six = (0..<6).map { index in
            result("Local \(index)", latitude: 49.594 + Double(index) * 0.001, longitude: 17.251)
        }
        XCTAssertFalse(HybridSearchQualityEvaluator.shouldAugmentWithSecondary(
            primaryResults: six, query: .category(.restaurants), center: center, lowDataMode: false
        ))
    }

    // MARK: - Helpers

    private func categoryRegion() -> MKCoordinateRegion {
        MKCoordinateRegion(center: olomouc, latitudinalMeters: 10_000, longitudinalMeters: 10_000)
    }

    private func result(_ title: String, latitude: Double, longitude: Double) -> PlaceResult {
        let point = GeoPoint(latitude: latitude, longitude: longitude)!
        let placemark = MKPlacemark(coordinate: point.coordinate)
        let item = MKMapItem(placemark: placemark)
        item.name = title
        return PlaceResult(
            item: item,
            point: point,
            customCategory: .restaurants
        )
    }

    private func suggestion(title: String, subtitle: String) -> PlaceSuggestion {
        let point = GeoPoint(latitude: 49.3630, longitude: 16.6440)!
        let record = PhotonPlaceRecord(
            osmID: 42, osmType: "N", name: title, subtitle: subtitle,
            street: nil, houseNumber: nil, city: "Boskovice", country: "CZ",
            osmKey: "amenity", osmValue: "restaurant", point: point
        )
        return PlaceSuggestion(title: title, subtitle: subtitle, provider: .photonOSM, token: .photon(record))
    }

    @MainActor
    private func waitFor(_ predicate: () -> Bool) async {
        for _ in 0..<100 {
            if predicate() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Search request did not complete")
    }

    @MainActor
    private func waitForEmpty(_ engine: SearchEngine) async {
        await waitFor {
            if case .empty = engine.state { return true }
            return false
        }
    }
}

@MainActor
private final class V66StubProvider: PlaceSearchProvider {
    var results: [PlaceResult] = []
    var suggestCallbacks: [@MainActor @Sendable ([PlaceSuggestion]) -> Void] = []
    var suggestCount = 0

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        suggestCount += 1
        suggestCallbacks.append(onUpdate)
    }

    func cancelSuggestions() {}
    func cancelSearch() {}

    func results(for query: SearchQuery, region: MKCoordinateRegion,
                 inVisibleRegion: Bool) async throws -> [PlaceResult] {
        self.results
    }
}
