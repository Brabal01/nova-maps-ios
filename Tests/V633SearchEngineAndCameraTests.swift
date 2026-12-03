import Contacts
import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V633SearchEngineAndCameraTests: XCTestCase {
    private let olomoucRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.10)
    )
    private let pragueRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 50.0755, longitude: 14.4378),
        span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.16)
    )
    private let europeWideRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
        span: MKCoordinateSpan(latitudeDelta: 14.0, longitudeDelta: 18.0)
    )

    private func makePlace(
        name: String,
        lat: Double,
        lon: Double,
        city: String? = nil,
        street: String? = nil,
        houseNumber: String? = nil,
        category: PlaceCategory? = nil,
        provider: PlaceProviderKind = .appleMaps,
        externalID: String? = nil
    ) -> PlaceResult {
        let addr = CNMutablePostalAddress()
        if let street { addr.street = [street, houseNumber].compactMap { $0 }.joined(separator: " ") }
        if let city { addr.city = city }
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon), postalAddress: addr)
        let item = MKMapItem(placemark: placemark)
        item.name = name
        if let mk = category?.mapKitCategories.first { item.pointOfInterestCategory = mk }
        let ext = externalID.map { PlaceIdentifier(provider: provider, rawValue: $0) }
        return PlaceResult(
            item: item,
            point: GeoPoint(latitude: lat, longitude: lon)!,
            provider: provider,
            externalID: ext,
            customSubtitle: [street, houseNumber, city].compactMap { $0 }.joined(separator: ", "),
            customCategory: category
        )
    }

    // MARK: - Scenario 1: Olomouc + Lidl
    func testScenario01_OlomoucLidlKeepsLocalFocusWithoutAutoSelectingOneBranch() {
        let lidls = [
            makePlace(name: "Lidl", lat: 49.5890, lon: 17.2460, city: "Olomouc", street: "Velkomoravská", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.6050, lon: 17.2740, city: "Olomouc", street: "Týnecká", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.5800, lon: 17.2320, city: "Olomouc", street: "Brněnská", category: .supermarkets)
        ]
        let parsed = SearchIntentParser.parseText("Lidl")
        XCTAssertEqual(parsed.intent, .localChain)
        let partition = SearchSpatialAnalyzer.partition(results: lidls, parsed: parsed, viewport: olomoucRegion, userLocation: GeoPoint(latitude: 49.5938, longitude: 17.2509))
        XCTAssertEqual(partition.cameraTargets.count, 3)
        XCTAssertFalse(partition.hasDistantOutliers)

        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: olomoucRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        // All 3 are already visible in Olomouc viewport -> keepCurrent (Q2 rule!)
        XCTAssertEqual(decision.strategy, .keepCurrent)
        XCTAssertEqual(decision.reason, "alreadyVisibleInViewport")
        XCTAssertFalse(decision.autoSelectSingleResult)
    }

    // MARK: - Scenario 2: Olomouc + restaurace
    func testScenario02_OlomoucRestaurantsRecognizesCategoryAndRespectsLocalCapFromContinentZoom() {
        let restaurants = [
            makePlace(name: "Entrée", lat: 49.5945, lon: 17.2570, city: "Olomouc", category: .restaurants),
            makePlace(name: "Moravská restaurace", lat: 49.5936, lon: 17.2512, city: "Olomouc", category: .restaurants)
        ]
        let parsed = SearchIntentParser.parseText("Restaurace")
        XCTAssertEqual(parsed.intent, .localCategory)
        XCTAssertEqual(parsed.matchedCategory, .restaurants)

        // Even when map is zoomed out to Europe, local cap MUST NOT inherit continent span (Q2 rule!)
        let partition = SearchSpatialAnalyzer.partition(
            results: restaurants, parsed: parsed, viewport: europeWideRegion,
            userLocation: GeoPoint(latitude: 49.5938, longitude: 17.2509)
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: europeWideRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .fitLocalCluster)
        XCTAssertNotNil(decision.maximumSpanMeters)
        XCTAssertLessThanOrEqual(decision.maximumSpanMeters ?? .infinity, 25_000)
    }

    // MARK: - Scenario 3: Olomouc + distant unrelated result in another country
    func testScenario03_OlomoucWithForeignOutlierNeverZoomsToEurope() {
        let places = [
            makePlace(name: "Lidl", lat: 49.5890, lon: 17.2460, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.6050, lon: 17.2740, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl Berlin", lat: 52.5200, lon: 13.4050, city: "Berlin", category: .supermarkets)
        ]
        let parsed = SearchIntentParser.parseText("Lidl")
        let partition = SearchSpatialAnalyzer.partition(results: places, parsed: parsed, viewport: olomoucRegion, userLocation: nil)
        XCTAssertEqual(partition.allResults.count, 3, "Distant results must stay in complete list")
        XCTAssertEqual(partition.distantResults.count, 1)
        XCTAssertTrue(partition.hasDistantOutliers)
        XCTAssertEqual(partition.cameraTargets.count, 2)
        XCTAssertFalse(partition.cameraTargets.contains(where: { $0.title == "Lidl Berlin" }))
    }

    // MARK: - Scenario 4: Two results (1 local + 1 abroad)
    func testScenario04_TwoResultsOneLocalOneAbroadRejectsOutlier() {
        let places = [
            makePlace(name: "Albert", lat: 49.5910, lon: 17.2520, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Albert", lat: 48.8566, lon: 2.3522, city: "Paris", category: .supermarkets)
        ]
        let parsed = SearchIntentParser.parseText("Albert")
        let partition = SearchSpatialAnalyzer.partition(results: places, parsed: parsed, viewport: olomoucRegion, userLocation: nil)
        XCTAssertEqual(partition.cameraTargets.count, 1)
        XCTAssertEqual(partition.cameraTargets.first?.point.latitude, 49.5910)
        XCTAssertEqual(partition.distantResults.count, 1)

        // Direct SearchViewport.fitPoints also rejects 2 wildly separated points
        let fitted = SearchViewport.fitPoints(places.map(\.point), contextCenter: GeoPoint(latitude: 49.5938, longitude: 17.2509))
        XCTAssertEqual(fitted.count, 1)
    }

    // MARK: - Scenario 5: Multiple geographic clusters
    func testScenario05_MultipleGeographicClustersSelectsActiveContextCluster() {
        let places = [
            makePlace(name: "Lidl", lat: 49.589, lon: 17.246, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.605, lon: 17.274, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl", lat: 50.075, lon: 14.437, city: "Praha", category: .supermarkets),
            makePlace(name: "Lidl", lat: 50.088, lon: 14.421, city: "Praha", category: .supermarkets),
            makePlace(name: "Lidl", lat: 50.062, lon: 14.455, city: "Praha", category: .supermarkets)
        ]
        let parsed = SearchIntentParser.parseText("Lidl")
        // User manually views Prague while physically in Olomouc -> must respect Prague!
        let partition = SearchSpatialAnalyzer.partition(
            results: places, parsed: parsed, viewport: pragueRegion,
            userLocation: GeoPoint(latitude: 49.5938, longitude: 17.2509)
        )
        XCTAssertEqual(partition.clusters.count, 2)
        XCTAssertEqual(partition.cameraTargets.count, 3)
        XCTAssertTrue(partition.cameraTargets.allSatisfy { $0.point.latitude > 50.0 })
    }

    // MARK: - Scenario 6: "Lidl Olomouc" while viewing Prague
    func testScenario06_LidlOlomoucWhileViewingPragueFliesToOlomouc() {
        let places = [
            makePlace(name: "Lidl", lat: 50.075, lon: 14.437, city: "Praha", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.589, lon: 17.246, city: "Olomouc", category: .supermarkets),
            makePlace(name: "Lidl", lat: 49.605, lon: 17.274, city: "Olomouc", category: .supermarkets)
        ]
        let parsed = SearchIntentParser.parseText("Lidl Olomouc")
        XCTAssertEqual(parsed.intent, .chainInCity)
        XCTAssertEqual(parsed.explicitLocality, "olomouc")

        let ranked = PlaceResult.ranked(places, parsedQuery: parsed, contextCenter: GeoPoint(latitude: 50.0755, longitude: 14.4378)!)
        XCTAssertEqual(ranked.first?.item.placemark.locality, "Olomouc")

        let partition = SearchSpatialAnalyzer.partition(results: ranked, parsed: parsed, viewport: pragueRegion, userLocation: nil)
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: pragueRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .fitExplicitLocality)
        XCTAssertEqual(decision.targetPoints.count, 2)
        XCTAssertTrue(decision.targetPoints.allSatisfy { $0.latitude < 49.7 })
    }

    // MARK: - Scenario 7: Explicit search "Eiffelova věž"
    func testScenario07_ExplicitDistantLandmarkEiffelTowerMovesToParis() {
        let eiffel = makePlace(name: "Eiffelova věž", lat: 48.8584, lon: 2.2945, city: "Paris", category: .sights)
        let initial = SearchIntentParser.parseText("Eiffelova věž")
        let refined = SearchIntentParser.refine(initial, with: [eiffel], contextCenter: GeoPoint(latitude: 49.5938, longitude: 17.2509))
        XCTAssertEqual(refined.intent, .distantExplicit)

        let partition = SearchSpatialAnalyzer.partition(results: [eiffel], parsed: refined, viewport: olomoucRegion, userLocation: nil)
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: refined, currentRegion: olomoucRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .focusPoint)
        XCTAssertEqual(decision.focusPoint, eiffel.point)
        XCTAssertTrue(decision.autoSelectSingleResult)
    }

    // MARK: - Scenario 8: Explicit address in Rome
    func testScenario08_ExplicitAddressInRomeFocusesRome() {
        let romeAddress = makePlace(name: "Via del Corso 12", lat: 41.9028, lon: 12.4800, city: "Rome", street: "Via del Corso", houseNumber: "12")
        let parsed = SearchIntentParser.parseText("Via del Corso 12, Rome")
        XCTAssertEqual(parsed.intent, .specificAddress)
        let partition = SearchSpatialAnalyzer.partition(results: [romeAddress], parsed: parsed, viewport: olomoucRegion, userLocation: nil)
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: olomoucRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .focusPoint)
        XCTAssertEqual(decision.focusPoint, romeAddress.point)
    }

    // MARK: - Scenario 9: Manual pan during loading suppresses camera override
    func testScenario09_ManualPanDuringLoadingSuppressesCameraOverride() {
        let place = makePlace(name: "Kavárna", lat: 49.594, lon: 17.251, city: "Olomouc", category: .cafes)
        let parsed = SearchIntentParser.parseText("Kavárna")
        let partition = SearchSpatialAnalyzer.partition(results: [place], parsed: parsed, viewport: olomoucRegion, userLocation: nil)
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: olomoucRegion,
            movedWhileSearching: true, inVisibleAreaSearch: false
        )
        XCTAssertEqual(decision.strategy, .keepCurrent)
        XCTAssertEqual(decision.reason, "manualPanDuringLoad")
    }

    // MARK: - Scenario 10 & 11: Rapid query changes & provider switch cancellation
    func testScenario10And11_RapidQueryChangesAndProviderSwitchCancelStaleWork() async {
        let mock = DelayedMockProvider(delayMs: 80, results: [
            makePlace(name: "Lidl", lat: 49.59, lon: 17.25, city: "Olomouc", category: .supermarkets)
        ])
        let engine = SearchEngine(provider: mock)
        engine.run(.text("Lidl"), region: olomoucRegion)
        engine.run(.text("Albert"), region: olomoucRegion)
        engine.providerPreferenceChanged()
        try? await Task.sleep(for: .milliseconds(140))
        // Cancelled before completing -> stale results must not overwrite idle state
        XCTAssertTrue(engine.places.isEmpty)
    }

    // MARK: - Scenario 12 & 13: Apple failure -> Photon fallback, Photon failure -> Apple fallback
    func testScenario12And13_HybridFallbacksBetweenAppleAndPhoton() async throws {
        let suite = "V633HybridFallback-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = MapSettings(defaults: defaults)
        settings.searchProvider = .automaticHybrid

        let photonPlace = makePlace(name: "Lidl", lat: 49.589, lon: 17.246, city: "Olomouc", category: .supermarkets, provider: .photonOSM, externalID: "N100")
        let applePlace = makePlace(name: "Lidl", lat: 49.589, lon: 17.246, city: "Olomouc", category: .supermarkets, provider: .appleMaps)

        // Scenario 12: Apple fails -> Photon succeeds
        let hybrid1 = HybridPlaceSearchProvider(
            settings: settings,
            apple: FailingMockProvider(),
            photon: StaticMockProvider(results: [photonPlace])
        )
        let r1 = try await hybrid1.results(for: .text("Lidl"), region: olomoucRegion, inVisibleRegion: false)
        XCTAssertEqual(r1.count, 1)
        XCTAssertEqual(r1.first?.provider, .photonOSM)

        // Scenario 13: Photon fails in Photon-primary mode -> Apple succeeds
        settings.searchProvider = .photonOSM
        let hybrid2 = HybridPlaceSearchProvider(
            settings: settings,
            apple: StaticMockProvider(results: [applePlace]),
            photon: FailingMockProvider()
        )
        let r2 = try await hybrid2.results(for: .text("Lidl"), region: olomoucRegion, inVisibleRegion: false)
        XCTAssertEqual(r2.count, 1)
        XCTAssertEqual(r2.first?.provider, .appleMaps)
    }

    // MARK: - Scenario 14: Rapid switching between results
    func testScenario14_RapidResultSteppingMaintainsConsistentOrder() {
        let p1 = makePlace(name: "A", lat: 49.591, lon: 17.251, city: "Olomouc")
        let p2 = makePlace(name: "B", lat: 49.592, lon: 17.252, city: "Olomouc")
        let p3 = makePlace(name: "C", lat: 49.593, lon: 17.253, city: "Olomouc")
        let coord = PlaceSelectionCoordinator()
        coord.bindBatch([p1, p2, p3], selectedID: p1.id)
        XCTAssertEqual(coord.stepResult(delta: 1)?.id, p2.id)
        XCTAssertEqual(coord.stepResult(delta: 1)?.id, p3.id)
        XCTAssertNil(coord.stepResult(delta: 1))
        XCTAssertEqual(coord.stepResult(delta: -1)?.id, p2.id)
    }

    // MARK: - Scenario 15: Search this area preserves viewport
    func testScenario15_SearchThisAreaPreservesCurrentViewport() {
        let places = [
            makePlace(name: "Café 1", lat: 49.594, lon: 17.251, city: "Olomouc", category: .cafes),
            makePlace(name: "Café Far", lat: 51.507, lon: -0.127, city: "London", category: .cafes)
        ]
        let parsed = SearchIntentParser.parseText("Kavárny", inVisibleRegion: true)
        let partition = SearchSpatialAnalyzer.partition(results: places, parsed: parsed, viewport: olomoucRegion, userLocation: nil)
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: parsed, currentRegion: olomoucRegion,
            movedWhileSearching: false, inVisibleAreaSearch: true
        )
        XCTAssertEqual(decision.strategy, .keepCurrent)
        XCTAssertEqual(decision.reason, "searchThisArea")
    }

    // MARK: - Scenario 16 & 17: Searching abroad & International Date Line
    func testScenario16And17_AbroadAndInternationalDateLine() {
        let tokyoRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 35.6762, longitude: 139.6503),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
        let tokyoCafe = makePlace(name: "Blue Bottle Coffee", lat: 35.6780, lon: 139.6520, city: "Tokyo", category: .cafes)
        let parsedTokyo = SearchIntentParser.parseText("Cafes")
        let partTokyo = SearchSpatialAnalyzer.partition(results: [tokyoCafe], parsed: parsedTokyo, viewport: tokyoRegion, userLocation: nil)
        XCTAssertEqual(partTokyo.inAreaResults.count, 1)

        // International Date Line (Fiji / Taveuni ~179.95°E and -179.95°W, only ~11 km apart!)
        let fijiRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: -16.82, longitude: 179.98),
            span: MKCoordinateSpan(latitudeDelta: 0.25, longitudeDelta: 0.30)
        )
        let westSide = makePlace(name: "Resort West", lat: -16.82, lon: 179.95, category: .hotels)
        let eastSide = makePlace(name: "Resort East", lat: -16.82, lon: -179.95, category: .hotels)
        let parsedHotels = SearchIntentParser.parseText("Hotels")
        let partFiji = SearchSpatialAnalyzer.partition(results: [westSide, eastSide], parsed: parsedHotels, viewport: fijiRegion, userLocation: nil)
        XCTAssertEqual(partFiji.clusters.count, 1, "Date-line neighbors must belong to the same cluster")
        XCTAssertEqual(partFiji.cameraTargets.count, 2)
    }

    // MARK: - Scenario 18: Invalid coordinates rejected
    func testScenario18_InvalidCoordinatesRejectedSafely() {
        XCTAssertNil(GeoPoint(latitude: .nan, longitude: 17.25))
        XCTAssertNil(GeoPoint(latitude: 95, longitude: 17.25))
        XCTAssertNil(GeoPoint(latitude: 49.59, longitude: -185))
        XCTAssertNil(GeoPoint.parse("95.0, 17.25"))
    }

    // MARK: - Scenario 19: Multiple branches of same chain never collapsed
    func testScenario19_MultipleBranchesOfSameChainRemainDistinctWithStableIDs() {
        let b1 = makePlace(name: "Lidl", lat: 49.5890, lon: 17.2460, city: "Olomouc", street: "Velkomoravská", category: .supermarkets)
        let b2 = makePlace(name: "Lidl", lat: 49.6050, lon: 17.2740, city: "Olomouc", street: "Týnecká", category: .supermarkets)
        let b1Repeat = makePlace(name: "Lidl", lat: 49.5890, lon: 17.2460, city: "Olomouc", street: "Velkomoravská", category: .supermarkets)

        XCTAssertEqual(b1.id, b1Repeat.id, "Identical place must produce deterministic stable UUID across refreshes")
        XCTAssertNotEqual(b1.id, b2.id)
        let unique = PlaceResult.unique([b1, b2, b1Repeat])
        XCTAssertEqual(unique.count, 2)
    }

    // MARK: - Scenario 20: Selected result outside initial marker limit
    func testScenario20_SelectedResultOutsideMarkerLimitAlwaysRetained() {
        let results = (0..<70).map { i in
            makePlace(
                name: "Restaurant \(i)",
                lat: 49.590 + Double(i) * 0.0004,
                lon: 17.245 + Double(i % 7) * 0.0005,
                city: "Olomouc",
                category: .restaurants
            )
        }
        let target = results[65]
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        map.setRegion(olomoucRegion, animated: false)
        let markers = SearchMapMarkers()
        markers.update(on: map, results: results, selected: target.id)
        let shownIDs = map.annotations.compactMap { ($0 as? SearchResultAnnotation)?.place.id }
        XCTAssertTrue(shownIDs.contains(target.id), "Selected result must always be shown even beyond marker cap")
    }
}

@MainActor
private final class StaticMockProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    let results: [PlaceResult]
    init(results: [PlaceResult]) { self.results = results }
    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) { onUpdate([]) }
    func cancelSuggestions() {}
    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] { results }
    func cancelSearch() {}
    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] { results }
}

@MainActor
private final class FailingMockProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) { onUpdate([]) }
    func cancelSuggestions() {}
    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        throw URLError(.notConnectedToInternet)
    }
    func cancelSearch() {}
    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        throw URLError(.notConnectedToInternet)
    }
}

@MainActor
private final class DelayedMockProvider: PlaceSearchProvider {
    let delayMs: Int
    let results: [PlaceResult]
    init(delayMs: Int, results: [PlaceResult]) { self.delayMs = delayMs; self.results = results }
    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) { onUpdate([]) }
    func cancelSuggestions() {}
    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        try await Task.sleep(for: .milliseconds(delayMs))
        try Task.checkCancellation()
        return results
    }
    func cancelSearch() {}
}
