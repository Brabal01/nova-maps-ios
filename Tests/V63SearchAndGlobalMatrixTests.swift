import Contacts
import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V63SearchAndGlobalMatrixTests: XCTestCase {
    private final class StubSearchProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
        var resultsHandler: ((SearchQuery) async throws -> [PlaceResult])?
        var callCount = 0

        func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                     onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
            onUpdate([])
        }

        func cancelSuggestions() {}

        func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
            callCount += 1
            return try await resultsHandler?(query) ?? []
        }

        func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] { [] }
        func cancelSearch() {}
    }

    private func makePlace(
        title: String,
        lat: Double,
        lon: Double,
        category: PlaceCategory? = nil,
        provider: PlaceProviderKind = .appleMaps,
        street: String? = nil,
        houseNumber: String? = nil,
        subtitle: String? = nil
    ) -> PlaceResult {
        let addr = CNMutablePostalAddress()
        if let street { addr.street = [street, houseNumber].compactMap { $0 }.joined(separator: " ") }
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon), postalAddress: addr)
        let item = MKMapItem(placemark: placemark)
        item.name = title
        if let mk = category?.mapKitCategories.first { item.pointOfInterestCategory = mk }
        return PlaceResult(
            item: item,
            point: GeoPoint(latitude: lat, longitude: lon)!,
            provider: provider,
            customSubtitle: subtitle,
            customCategory: category
        )
    }

    // MARK: - C1: Unified Single-Tap Selection & Stale Cancellation

    func testSingleTapPhotonSuggestionResolvesImmediatelyAndCategorySuggestionRunsCategory() {
        let coordinator = PlaceSelectionCoordinator()
        let stub = StubSearchProvider()
        let region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
                                        latitudinalMeters: 5_000, longitudinalMeters: 5_000)

        let record = PhotonPlaceRecord(
            osmID: 12345, osmType: "N", name: "Café Opera", subtitle: "Horní náměstí, Olomouc",
            street: "Horní náměstí", houseNumber: "1", city: "Olomouc", country: "Czechia",
            osmKey: "amenity", osmValue: "cafe", point: GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        )
        let placeSuggestion = PlaceSuggestion(title: record.name, subtitle: record.subtitle ?? "",
                                              provider: .photonOSM, token: .photon(record))
        var resolvedPlace: PlaceResult?
        coordinator.resolveSuggestion(
            placeSuggestion, provider: stub, region: region, inVisibleRegion: false,
            onCategory: { _ in XCTFail("Specific place should not trigger category") },
            onResolved: { resolvedPlace = $0 },
            onMultiple: { _ in XCTFail("Specific place should resolve directly") }
        )
        XCTAssertEqual(resolvedPlace?.title, "Café Opera")
        XCTAssertEqual(stub.callCount, 0, "Photon suggestion with coordinates resolves in 0ms without network")

        // Category suggestion triggers category search in 1 tap
        let catSuggestion = PlaceSuggestion(title: "Restaurace", subtitle: "", provider: .photonOSM, token: .photon(record))
        var triggeredCategory: PlaceCategory?
        coordinator.resolveSuggestion(
            catSuggestion, provider: stub, region: region, inVisibleRegion: false,
            onCategory: { triggeredCategory = $0 },
            onResolved: { _ in XCTFail("Category should run category search") },
            onMultiple: { _ in }
        )
        XCTAssertEqual(triggeredCategory, .restaurants)
    }

    func testBatchPagingStepsCleanlyAcrossResults() {
        let coordinator = PlaceSelectionCoordinator()
        let p1 = makePlace(title: "Lidl A", lat: 49.59, lon: 17.25, category: .supermarkets)
        let p2 = makePlace(title: "Lidl B", lat: 49.60, lon: 17.26, category: .supermarkets)
        let p3 = makePlace(title: "Lidl C", lat: 49.61, lon: 17.27, category: .supermarkets)
        coordinator.bindBatch([p1, p2, p3], selectedID: p1.id)
        XCTAssertEqual(coordinator.activeBatchIndex, 0)
        XCTAssertEqual(coordinator.stepResult(delta: 1)?.id, p2.id)
        XCTAssertEqual(coordinator.stepResult(delta: 1)?.id, p3.id)
        XCTAssertNil(coordinator.stepResult(delta: 1))
        XCTAssertEqual(coordinator.stepResult(delta: -1)?.id, p2.id)
    }

    // MARK: - C7: Audit Fixes F-006, F-007, F-024

    func testHybridSearchF006AugmentsSparseAppleResultsWithPhoton() async throws {
        let suite = "cz.novamaps.tests.v63.hybrid.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = MapSettings(defaults: defaults)
        settings.searchProvider = .automaticHybrid
        settings.lowDataMode = false

        let apple = StubSearchProvider()
        let photon = StubSearchProvider()
        apple.resultsHandler = { _ in
            [self.makePlace(title: "Cafe Central", lat: 49.5938, lon: 17.2509, category: .cafes, provider: .appleMaps, subtitle: "Olomouc")]
        }
        photon.resultsHandler = { _ in
            [self.makePlace(title: "Cafe Central Annex", lat: 49.5945, lon: 17.2515, category: .cafes, provider: .photonOSM, subtitle: "Olomouc")]
        }

        let hybrid = HybridPlaceSearchProvider(settings: settings, apple: apple, photon: photon)
        let region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
                                        latitudinalMeters: 4_000, longitudinalMeters: 4_000)
        let combined = try await hybrid.results(for: .text("Cafe Central"), region: region, inVisibleRegion: false)
        XCTAssertEqual(apple.callCount, 1)
        XCTAssertEqual(photon.callCount, 1, "Sparse Apple result (< 3) must be augmented by Photon (F-006)")
        XCTAssertEqual(combined.count, 2)
    }

    func testPhotonCategoryURLsUseOfficialOSMTagFiltersF007() {
        let region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 50.0755, longitude: 14.4378),
                                        latitudinalMeters: 4_000, longitudinalMeters: 4_000)
        for category in [PlaceCategory.restaurants, .cafes, .supermarkets, .hotels, .parking, .pharmacies] {
            let tags = PhotonPlaceSearchProvider.osmTagFilters(for: category)
            XCTAssertFalse(tags.isEmpty, "Category \(category.rawValue) must define OSM tag filters")
            let url = PhotonPlaceSearchProvider.buildRequestURL(query: category.rawValue, region: region,
                                                                inVisibleRegion: true, limit: 15, osmTags: tags)
            XCTAssertNotNil(url)
            let query = url?.query ?? ""
            XCTAssertTrue(query.contains("osm_tag="), "Photon category URL must include osm_tag parameter (F-007)")
        }
    }

    func testDeduplicationF024PreservesDistinctBusinessesInSameBuilding() {
        // Two different businesses at the exact same coordinate/building must NEVER be collapsed
        let hotel = makePlace(title: "Grand Hotel", lat: 49.59380, lon: 17.25090, category: .hotels, provider: .appleMaps)
        let cafe = makePlace(title: "Grand Hotel", lat: 49.59381, lon: 17.25091, category: .cafes, provider: .photonOSM)
        let pharmacy = makePlace(title: "Dr. Max", lat: 49.59380, lon: 17.25090, category: .pharmacies, provider: .appleMaps)
        let unique = PlaceResult.unique([hotel, cafe, pharmacy])
        XCTAssertEqual(unique.count, 3, "Distinct categories or names in the same building must stay separate (F-024)")

        // True duplicate (same name, compatible category, <= 35m) merges cleanly
        let hotelDup = makePlace(title: "Grand Hotel", lat: 49.59382, lon: 17.25091, category: .hotels, provider: .photonOSM)
        XCTAssertEqual(PlaceResult.unique([hotel, hotelDup]).count, 1)
    }

    func testSameNameBranchesWithDifferentAddressesStayAvailable() {
        // Same brand, same category, ~20 m apart, different street numbers: these are two branches,
        // not duplicates. The same address at the same point is still a true duplicate.
        let branchOne = makePlace(title: "Kavárna", lat: 49.59380, lon: 17.25090,
                                  category: .cafes, provider: .photonOSM,
                                  subtitle: "Polská 1, Olomouc")
        let branchTwo = makePlace(title: "Kavárna", lat: 49.59400, lon: 17.25100,
                                  category: .cafes, provider: .photonOSM,
                                  subtitle: "Polská 3, Olomouc")
        let duplicate = makePlace(title: "Kavárna", lat: 49.59381, lon: 17.25091,
                                  category: .cafes, provider: .appleMaps,
                                  subtitle: "Polská 1, Olomouc")

        let unique = PlaceResult.unique([branchOne, branchTwo, duplicate])
        XCTAssertEqual(unique.count, 2)
        XCTAssertEqual(Set(unique.compactMap(\.shortAddress)),
                       Set(["Polská 1, Olomouc", "Polská 3, Olomouc"]))
    }

    func testHybridSuggestionsKeepSameNameBranchesWithDifferentAddresses() {
        let suite = "V63SuggestionBranches-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = MapSettings(defaults: defaults)
        settings.searchProvider = .automaticHybrid
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let apple = SuggestionStubProvider(suggestions: [
            suggestion("Kavárna", "Polská 1, Olomouc", point)
        ])
        let photon = SuggestionStubProvider(suggestions: [
            suggestion("Kavárna", "Polská 1, Olomouc", point),
            suggestion("Kavárna", "Polská 3, Olomouc", point)
        ])
        let hybrid = HybridPlaceSearchProvider(settings: settings, apple: apple, photon: photon)
        let expected = expectation(description: "hybrid suggestions")
        expected.assertForOverFulfill = false
        var latest: [PlaceSuggestion] = []
        hybrid.suggest(
            "kavarna",
            region: MKCoordinateRegion(center: point.coordinate,
                                       span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)),
            inVisibleRegion: false
        ) { suggestions in
            latest = suggestions
            expected.fulfill()
        }
        wait(for: [expected], timeout: 1)

        XCTAssertEqual(latest.count, 2)
        XCTAssertEqual(Set(latest.map(\.subtitle)),
                       Set(["Polská 1, Olomouc", "Polská 3, Olomouc"]))
    }

    func testGlobalRankingDoesNotSuppressExactDistantDestination() {
        let olomouc = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let tokyoTower = makePlace(title: "Tokyo Tower", lat: 35.6586, lon: 139.7454, category: .sights, subtitle: "Tokyo, Japan")
        let localWeak = makePlace(title: "Tower Bar", lat: 49.5940, lon: 17.2510, category: .restaurants, subtitle: "Olomouc")
        let ranked = PlaceResult.ranked([localWeak, tokyoTower], query: "Tokyo Tower", around: olomouc)
        XCTAssertEqual(ranked.first?.title, "Tokyo Tower", "Exact distant destination must outrank weak nearby partial match")
    }

    // MARK: - Global 16-City Verification Matrix & Persistence Safety

    func testGlobalVerificationMatrix16Cities() {
        let cities: [(name: String, lat: Double, lon: Double, query: String)] = [
            ("Olomouc", 49.5938, 17.2509, "Horní náměstí"),
            ("Prague", 50.0755, 14.4378, "Václavské náměstí"),
            ("London", 51.5074, -0.1278, "Trafalgar Square"),
            ("Paris", 48.8566, 2.3522, "Tour Eiffel"),
            ("Rome", 41.9028, 12.4964, "Colosseo"),
            ("Berlin", 52.5200, 13.4050, "Brandenburger Tor"),
            ("Warsaw", 52.2297, 21.0122, "Zamek Królewski"),
            ("Barcelona", 41.3874, 2.1686, "Sagrada Família"),
            ("New York", 40.7128, -74.0060, "Central Park"),
            ("Toronto", 43.6532, -79.3832, "CN Tower"),
            ("Tokyo", 35.6762, 139.6503, "東京タワー"),
            ("Seoul", 37.5665, 126.9780, "서울역"),
            ("Dubai", 25.2048, 55.2708, "برج خليفة"),
            ("Sydney", -33.8688, 151.2093, "Sydney Opera House"),
            ("São Paulo", -23.5505, -46.6333, "Avenida Paulista"),
            ("Cape Town", -33.9249, 18.4241, "Table Mountain")
        ]
        XCTAssertEqual(cities.count, 16)
        for city in cities {
            let center = GeoPoint(latitude: city.lat, longitude: city.lon)!
            let place = makePlace(title: city.query, lat: city.lat, lon: city.lon, subtitle: city.name)
            let ranked = PlaceResult.ranked([place], query: city.query, around: center)
            XCTAssertEqual(ranked.first?.title, city.query, "Global ranking must handle \(city.name) script cleanly")
        }
    }

    func testPersistenceSafetyAndEnrichmentPolicyRemainIntact() {
        XCTAssertFalse(PlaceEnrichmentPolicy.isTemporarilySuspended,
                       "V6.4.2 replaces the global hold with exact-OSM-id opt-in eligibility")

        let suite = "cz.novamaps.tests.v63.library.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let library = LocalLibrary(defaults: defaults)
        library.record("Olomouc")
        library.record("Praha")
        library.removeHistoryItem("Olomouc")
        XCTAssertEqual(library.history, ["Praha"])

        let pt = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        library.recordRecentPlace(title: "Horní náměstí", subtitle: "Olomouc", point: pt, provider: .appleMaps)
        XCTAssertEqual(library.recentPlaces.count, 1)

        let reloaded = LocalLibrary(defaults: defaults)
        XCTAssertEqual(reloaded.recentPlaces.first?.title, "Horní náměstí")
        XCTAssertEqual(reloaded.healthState, .healthy)
    }

    private func suggestion(_ title: String, _ address: String, _ point: GeoPoint) -> PlaceSuggestion {
        let record = PhotonPlaceRecord(
            osmID: nil, osmType: nil, name: title, subtitle: address,
            street: nil, houseNumber: nil, city: "Olomouc", country: "Czechia",
            osmKey: nil, osmValue: nil, point: point
        )
        return PlaceSuggestion(title: title, subtitle: address, provider: .photonOSM,
                               token: .photon(record))
    }

    private final class SuggestionStubProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
        let suggestions: [PlaceSuggestion]

        init(suggestions: [PlaceSuggestion]) {
            self.suggestions = suggestions
        }

        func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                     onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
            onUpdate(suggestions)
        }

        func cancelSuggestions() {}

        func results(for query: SearchQuery, region: MKCoordinateRegion,
                     inVisibleRegion: Bool) async throws -> [PlaceResult] { [] }

        func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] { [] }

        func cancelSearch() {}
    }
}
