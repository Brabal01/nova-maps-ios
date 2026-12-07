import Contacts
import Foundation
import MapKit
import UIKit
import XCTest
@testable import NovaMaps

@MainActor
final class Build50SearchIntegrityTests: XCTestCase {
    private let olomoucCenter = CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509)
    private lazy var olomoucRegion = MKCoordinateRegion(
        center: olomoucCenter,
        span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
    )

    private func makeSettings() -> (MapSettings, String) {
        let suite = "cz.novamaps.tests.search50.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (MapSettings(defaults: defaults), suite)
    }

    private func makePlace(
        name: String,
        street: String? = nil,
        houseNumber: String? = nil,
        city: String? = "Olomouc",
        lat: Double,
        lon: Double,
        category: PlaceCategory? = nil,
        provider: PlaceProviderKind = .appleMaps,
        subtitle: String? = nil,
        externalID: String? = nil
    ) -> PlaceResult {
        let addr = CNMutablePostalAddress()
        if let street {
            addr.street = [street, houseNumber].compactMap { $0 }.joined(separator: " ")
        }
        if let city { addr.city = city }
        let placemark = MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon), postalAddress: addr)
        let item = MKMapItem(placemark: placemark)
        item.name = name
        if let mkCat = category?.mapKitCategories.first {
            item.pointOfInterestCategory = mkCat
        }
        let formattedSub = subtitle ?? [street.map { [ $0, houseNumber ].compactMap { $0 }.joined(separator: " ") }, city]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        return PlaceResult(
            item: item,
            point: GeoPoint(latitude: lat, longitude: lon)!,
            provider: provider,
            externalID: externalID.map { PlaceIdentifier(provider: provider, rawValue: $0) },
            customSubtitle: formattedSub.isEmpty ? nil : formattedSub,
            customCategory: category
        )
    }

    // MARK: - P0: Authorized result thumbnails

    func testOnlyAnExactOSMIdentityMayCarryASourceImage() throws {
        let osm = makePlace(name: "Museum", lat: 49.5939, lon: 17.2510, provider: .photonOSM, externalID: "N123")
        let identity = try XCTUnwrap(PlaceEnrichmentPolicy.exactOSMIdentity(for: osm))
        XCTAssertEqual(identity.kind, "node")
        XCTAssertEqual(identity.id, 123)

        // A result without an exact OpenStreetMap identity never carries an image.
        let apple = makePlace(name: "Apple Place", lat: 49.5939, lon: 17.2510, provider: .appleMaps)
        XCTAssertNil(PlaceEnrichmentPolicy.exactOSMIdentity(for: apple))
    }

    func testThumbnailWindowIsBoundedAndNeverResolvesUnidentifiedRows() async throws {
        let provider = PlacePhotoProvider(enrichment: PlaceEnrichmentService(network: FailingEnrichmentNetwork()))
        let results = (0..<12).map { index in
            index % 3 == 0
                ? makePlace(name: "Identified \(index)", lat: 49.59 + Double(index) * 0.001, lon: 17.25,
                            provider: .photonOSM, externalID: "N\(index)")
                : makePlace(name: "Unidentified \(index)", lat: 49.59 + Double(index) * 0.001, lon: 17.25,
                            provider: .appleMaps)
        }

        await provider.prepareWindow(results)
        XCTAssertLessThanOrEqual(provider.issuedRequestCount, 1,
                                 "One visible window must not issue one OpenStreetMap request per row")
        for result in results where result.provider == .appleMaps {
            XCTAssertNil(provider.photo(for: result.id),
                         "A result without an exact identity must never show a source image")
        }

        // A confirmed miss is remembered, so a scroll never repeats the same lookup.
        await provider.prepareWindow(results)
        XCTAssertLessThanOrEqual(provider.issuedRequestCount, 1)
    }

    func testThumbnailIsDownsampledToTheRealSlotSize() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 400))
        let image = renderer.image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 400, height: 400))
        }
        let data = try XCTUnwrap(image.pngData())
        let downsampled = try XCTUnwrap(PlaceThumbnailLoader.downsample(data: data, maxPixelSize: 156))
        XCTAssertLessThanOrEqual(max(downsampled.size.width, downsampled.size.height), 156,
                                 "A result row must never decode a full resolution image")
    }

    // MARK: - S1: Provider-aware cache, POI Off gate & strict openDataOnly

    func testS1ProviderSwitchPOIOffAndLongitudeDeltaDifferentiateCache() async throws {
        let (settings, suite) = makeSettings()
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        let apple = ControlledSearchProviderStub()
        let photon = ControlledSearchProviderStub()
        apple.resultsHandler = { _ in
            [self.makePlace(name: "Apple Bistro", street: "Horní", houseNumber: "1", lat: 49.5939, lon: 17.2510, category: .restaurants, provider: .appleMaps)]
        }
        photon.resultsHandler = { _ in
            [self.makePlace(name: "OSM Bistro", street: "Dolní", houseNumber: "2", lat: 49.5941, lon: 17.2512, category: .restaurants, provider: .photonOSM, externalID: "N101")]
        }

        settings.poiProvider = .appleOnly
        let hybrid = HybridPlaceSearchProvider(settings: settings, apple: apple, photon: photon)
        let engine = SearchEngine(provider: hybrid)

        // 1. Apple-only category search populates cache.
        engine.submitCategory(.restaurants, region: olomoucRegion, entryPoint: .mainSearchPanel)
        await waitForState(engine) { if case .results = $0 { return true }; return false }
        XCTAssertEqual(apple.resultCalls, 1)
        XCTAssertEqual(photon.resultCalls, 0)
        XCTAssertEqual(engine.places.first?.provider, .appleMaps)

        // 2. Switching POI provider to OFF must NOT serve cached Apple results and must make 0 calls.
        settings.poiProvider = .off
        engine.submitCategory(.restaurants, region: olomoucRegion, entryPoint: .mainSearchPanel)
        if case .failed = engine.state {
            XCTAssertEqual(engine.failureReason, .categoriesDisabled)
        } else {
            XCTFail("Expected .failed(.categoriesDisabled), got \(engine.state)")
        }
        XCTAssertEqual(apple.resultCalls, 1)
        XCTAssertEqual(photon.resultCalls, 0)
        XCTAssertTrue(engine.places.isEmpty)
        XCTAssertEqual(engine.diagnostics.intent, .localCategory)

        engine.submitCategory(.restaurants, region: olomoucRegion, inVisibleRegion: true, entryPoint: .mainSearchPanel)
        XCTAssertEqual(engine.failureReason, .categoriesDisabled)
        XCTAssertEqual(engine.diagnostics.intent, .visibleArea)
        XCTAssertEqual(apple.resultCalls, 1)
        XCTAssertEqual(photon.resultCalls, 0)

        // 3. Switching POI provider to openDataOnly must query Photon strictly (never Apple).
        settings.poiProvider = .openDataOnly
        engine.submitCategory(.restaurants, region: olomoucRegion, entryPoint: .mainSearchPanel)
        await waitForState(engine) { if case .results = $0 { return true }; return false }
        XCTAssertEqual(apple.resultCalls, 1)
        XCTAssertEqual(photon.resultCalls, 1)
        XCTAssertEqual(engine.places.first?.provider, .photonOSM)

        // 4. Different longitudeDelta at identical center & latitudeDelta must NOT hit previous cache.
        let widerLonRegion = MKCoordinateRegion(
            center: olomoucCenter,
            span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.18)
        )
        engine.submitCategory(.restaurants, region: widerLonRegion, entryPoint: .mainSearchPanel)
        await waitForState(engine) { if case .results = $0 { return true }; return false }
        XCTAssertEqual(photon.resultCalls, 2)
    }

    func testS1OpenDataOnlyNeverSilentlyFallsBackToAppleOnError() async throws {
        let (settings, suite) = makeSettings()
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        let apple = ControlledSearchProviderStub()
        let photon = ControlledSearchProviderStub()
        photon.resultsHandler = { _ in throw RoutingIssue.throttled }
        apple.resultsHandler = { _ in
            [self.makePlace(name: "Unexpected Apple Fallback", lat: 49.5939, lon: 17.2510, category: .cafes)]
        }

        settings.poiProvider = .openDataOnly
        let hybrid = HybridPlaceSearchProvider(settings: settings, apple: apple, photon: photon)
        let engine = SearchEngine(provider: hybrid)

        engine.submitCategory(.cafes, region: olomoucRegion, entryPoint: .mainSearchPanel)
        await waitForState(engine) { if case .failed = $0 { return true }; return false }
        XCTAssertEqual(engine.failureReason, .throttled)
        XCTAssertEqual(photon.resultCalls, 1)
        XCTAssertEqual(apple.resultCalls, 0, "openDataOnly must never silently call Apple Maps")
    }

    func testS1CacheHitReRanksForChangedUserLocation() async throws {
        let stub = ControlledSearchProviderStub()
        let north = makePlace(name: "Kavárna", street: "Severní", houseNumber: "1", lat: 49.6050, lon: 17.2509, category: .cafes)
        let south = makePlace(name: "Kavárna", street: "Jižní", houseNumber: "2", lat: 49.5820, lon: 17.2509, category: .cafes)
        stub.resultsHandler = { _ in [north, south] }

        let engine = SearchEngine(provider: stub)
        let southUser = GeoPoint(latitude: 49.5825, longitude: 17.2509)!
        let northUser = GeoPoint(latitude: 49.6045, longitude: 17.2509)!

        engine.run(.text("Kavárna"), region: olomoucRegion, userLocation: southUser)
        await waitForState(engine) { if case .results = $0 { return true }; return false }
        XCTAssertEqual(stub.resultCalls, 1)
        XCTAssertEqual(engine.places.first?.id, south.id)

        // Same query & region (cache hit), but user moved north -> must re-rank north #1 with 0 new network calls.
        engine.run(.text("Kavárna"), region: olomoucRegion, userLocation: northUser)
        XCTAssertEqual(stub.resultCalls, 1)
        XCTAssertTrue(engine.diagnostics.cacheHit)
        XCTAssertEqual(engine.places.first?.id, north.id)
    }

    // MARK: - S2: Single action ownership, cancellation & stable suggestion IDs

    func testS2SlowSuggestionCancelledByNewerActionNeverOverwrites() async throws {
        let coordinator = PlaceSelectionCoordinator()
        let slowProvider = ControlledSearchProviderStub()
        var gate: CheckedContinuation<[PlaceResult], Error>?
        slowProvider.asyncResultsHandler = { _ in
            try await withCheckedThrowingContinuation { continuation in
                gate = continuation
            }
        }

        let slowRecord = GooglePlaceRecord(
            name: "Slow A", subtitle: "Polská 1, Olomouc",
            latitude: 49.59, longitude: 17.25,
            featureID: nil, placeID: "slow-a",
            category: nil, rating: nil, reviewCount: nil,
            website: nil, phone: nil, openStatus: nil,
            description: nil, priceLevel: nil, openingHours: nil,
            accessibility: [], amenities: [], photoURL: nil
        )
        let suggestionA = PlaceSuggestion(title: "Slow A", subtitle: "Polská 1, Olomouc",
                                          provider: .appleMaps, token: .google(slowRecord))
        var actionGen = 1
        var resolvedA = false
        var multipleA = false

        coordinator.resolveSuggestion(
            suggestionA,
            provider: slowProvider,
            region: olomoucRegion,
            inVisibleRegion: false,
            isCurrent: { actionGen == 1 },
            onCategory: { _ in },
            onResolved: { _ in resolvedA = true },
            onMultiple: { _ in multipleA = true }
        )

        // Wait a tick for the task to suspend on gate.
        await Task.yield()
        // User starts search B -> invalidates actionGen and cancels coordinator.
        actionGen = 2
        coordinator.cancel()
        gate?.resume(returning: [makePlace(name: "Slow A", street: "Polská", houseNumber: "1", lat: 49.59, lon: 17.25)])
        await Task.yield()
        try await Task.sleep(for: .milliseconds(30))

        XCTAssertFalse(resolvedA, "Superseded slow suggestion must never publish onResolved")
        XCTAssertFalse(multipleA, "Superseded slow suggestion must never publish onMultiple")
        XCTAssertFalse(coordinator.isResolving)
    }

    func testS2HybridSuggestSparseThenSufficientCancelsPhoton() {
        let (settings, suite) = makeSettings()
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        settings.searchProvider = .automaticHybrid

        let apple = ControlledSearchProviderStub()
        let photon = ControlledSearchProviderStub()
        let hybrid = HybridPlaceSearchProvider(settings: settings, apple: apple, photon: photon)

        var updates: [[PlaceSuggestion]] = []
        hybrid.suggest("kavarna", region: olomoucRegion, inVisibleRegion: false) { updates.append($0) }

        let pRec = { (name: String, street: String, lat: Double) in
            PhotonPlaceRecord(
                osmID: nil, osmType: nil, name: name, subtitle: street,
                street: street, houseNumber: "1", city: "Olomouc", country: "Czechia",
                osmKey: nil, osmValue: nil, point: GeoPoint(latitude: lat, longitude: 17.25)!
            )
        }
        let s1 = PlaceSuggestion(title: "Kavárna 1", subtitle: "Horní 1", provider: .appleMaps, token: .photon(pRec("Kavárna 1", "Horní 1", 49.591)))
        let s2 = PlaceSuggestion(title: "Kavárna 2", subtitle: "Dolní 2", provider: .appleMaps, token: .photon(pRec("Kavárna 2", "Dolní 2", 49.592)))
        let s3 = PlaceSuggestion(title: "Kavárna 3", subtitle: "Polská 3", provider: .appleMaps, token: .photon(pRec("Kavárna 3", "Polská 3", 49.593)))

        // 1. Sparse Apple callback (< 3) triggers Photon augmentation.
        apple.lastSuggestCallback?([s1])
        XCTAssertEqual(photon.suggestCalls, 1)
        let cancelCountBefore = photon.suggestCancels

        // 2. Sufficient Apple callback (>= 3) must cancel in-flight Photon augmentation.
        apple.lastSuggestCallback?([s1, s2, s3])
        XCTAssertGreaterThan(photon.suggestCancels, cancelCountBefore)
        XCTAssertEqual(updates.last?.count, 3)
    }

    func testS2PlaceSuggestionDeterministicIDsPreserveDistinctBranches() {
        let r1 = PhotonPlaceRecord(
            osmID: 10, osmType: "N", name: "Lidl", subtitle: "Polská 1, Olomouc",
            street: "Polská", houseNumber: "1", city: "Olomouc", country: "Czechia",
            osmKey: "shop", osmValue: "supermarket", point: GeoPoint(latitude: 49.590, longitude: 17.250)!
        )
        let r2 = PhotonPlaceRecord(
            osmID: 20, osmType: "N", name: "Lidl", subtitle: "Brněnská 42, Olomouc",
            street: "Brněnská", houseNumber: "42", city: "Olomouc", country: "Czechia",
            osmKey: "shop", osmValue: "supermarket", point: GeoPoint(latitude: 49.575, longitude: 17.245)!
        )
        let a1 = PlaceSuggestion(title: "Lidl", subtitle: "Polská 1, Olomouc", provider: .photonOSM, token: .photon(r1))
        let a1Refresh = PlaceSuggestion(title: "Lidl", subtitle: "Polská 1, Olomouc", provider: .photonOSM, token: .photon(r1))
        let a2 = PlaceSuggestion(title: "Lidl", subtitle: "Brněnská 42, Olomouc", provider: .photonOSM, token: .photon(r2))

        XCTAssertEqual(a1.id, a1Refresh.id, "Identical suggestion must retain stable ID across refreshes")
        XCTAssertNotEqual(a1.id, a2.id, "Distinct branches of the same brand must have distinct IDs")
    }

    // MARK: - S3: Address-aware selectSpecificMatch & query suite

    func testS3SelectSpecificMatchPicksMatchingSecondBranchInsteadOfFirst() {
        let branch1 = makePlace(name: "Lidl", street: "Polská", houseNumber: "1", city: "Olomouc", lat: 49.590, lon: 17.250, category: .supermarkets)
        let branch2 = makePlace(name: "Lidl", street: "Brněnská", houseNumber: "42", city: "Olomouc", lat: 49.575, lon: 17.245, category: .supermarkets)
        let dummy = PhotonPlaceRecord(osmID: 1, osmType: "N", name: "Lidl", subtitle: "Brněnská 42, Olomouc",
                                      street: "Brněnská", houseNumber: "42", city: "Olomouc", country: "Czechia",
                                      osmKey: nil, osmValue: nil, point: branch2.point)
        let suggestion = PlaceSuggestion(title: "Lidl", subtitle: "Brněnská 42, Olomouc", provider: .appleMaps, token: .photon(dummy))

        let matched = PlaceSelectionCoordinator.selectSpecificMatch(suggestion: suggestion, results: [branch1, branch2])
        XCTAssertEqual(matched?.id, branch2.id, "Must pick branch #2 matching subtitle address, not blindly places[0]")
    }

    func testS3SelectSpecificMatchReturnsNilForAmbiguousBranches() {
        let branch1 = makePlace(name: "Lidl", street: "Polská", houseNumber: "1", city: "Olomouc", lat: 49.590, lon: 17.250, category: .supermarkets)
        let branch2 = makePlace(name: "Lidl", street: "Brněnská", houseNumber: "42", city: "Olomouc", lat: 49.575, lon: 17.245, category: .supermarkets)
        let dummy = PhotonPlaceRecord(osmID: 1, osmType: "N", name: "Lidl", subtitle: "Olomouc",
                                      street: nil, houseNumber: nil, city: "Olomouc", country: "Czechia",
                                      osmKey: nil, osmValue: nil, point: branch1.point)
        let ambiguous = PlaceSuggestion(title: "Lidl", subtitle: "Olomouc", provider: .appleMaps, token: .photon(dummy))

        XCTAssertNil(
            PlaceSelectionCoordinator.selectSpecificMatch(suggestion: ambiguous, results: [branch1, branch2]),
            "Two matching branches in the same city without distinguishing street must open disambiguation list"
        )
    }

    func testS3FixedQuerySuiteGlobalScriptsCoordinatesAndAntimeridian() {
        // Coordinates
        XCTAssertNotNil(GeoPoint.parse("49.5938, 17.2509"))
        // Antimeridian spatial distance
        let west = GeoPoint(latitude: 0.0, longitude: 179.95)!
        let east = GeoPoint(latitude: 0.0, longitude: -179.95)!
        XCTAssertLessThan(west.distance(to: east), 15_000, "Antimeridian points 0.1 deg apart must measure ~11 km")

        // Categories CS/EN
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("restaurace"), .restaurants)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("restaurants"), .restaurants)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("lékárna"), .pharmacies)

        // International scripts (CJK, Arabic RTL, Polish, Czech without diacritics)
        let tokyo = makePlace(name: "東京駅", street: "丸の内 1", city: "千代田区", lat: 35.6812, lon: 139.7671, provider: .photonOSM)
        let arabic = makePlace(name: "محطة القطار", street: "شارع الملك 5", city: "الرياض", lat: 24.7136, lon: 46.6753, provider: .photonOSM)
        let warsaw = makePlace(name: "Warszawa Centralna", street: "Al. Jerozolimskie 54", city: "Warszawa", lat: 52.2288, lon: 21.0033)
        let vaclavak = makePlace(name: "Václavské náměstí", street: "Václavské náměstí", city: "Praha", lat: 50.0813, lon: 14.4272)

        let center = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let rankedVaclavak = PlaceResult.ranked([warsaw, vaclavak], query: "Vaclavske namesti", around: center)
        XCTAssertEqual(rankedVaclavak.first?.id, vaclavak.id)

        let rankedTokyo = PlaceResult.ranked([warsaw, tokyo], query: "東京駅", around: center)
        XCTAssertEqual(rankedTokyo.first?.id, tokyo.id)

        let rankedArabic = PlaceResult.ranked([warsaw, arabic], query: "محطة", around: center)
        XCTAssertEqual(rankedArabic.first?.id, arabic.id)
    }

    // MARK: - P2: O(n) precomputed ranking determinism on large batch

    func testP2RankedLargeBatchIsDeterministic() {
        let center = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let places: [PlaceResult] = (0..<200).map { i in
            let name = i == 137 ? "Olomouc hlavní nádraží" : "Place \(i)"
            let lat: Double = 49.55 + Double(i % 20) * 0.005
            let lon: Double = 17.20 + Double(i / 20) * 0.005
            return makePlace(
                name: name,
                street: "Ulice \(i)",
                houseNumber: "\(i + 1)",
                lat: lat,
                lon: lon,
                externalID: "N\(i)"
            )
        }
        let firstRun = PlaceResult.ranked(places, query: "Olomouc hlavní nádraží", around: center)
        let secondRun = PlaceResult.ranked(Array(places.reversed()), query: "Olomouc hlavní nádraží", around: center)
        XCTAssertEqual(firstRun.first?.title, "Olomouc hlavní nádraží")
        XCTAssertEqual(firstRun.map { $0.id }, secondRun.map { $0.id }, "Ranking must be deterministic regardless of input order")
    }

    // MARK: - Helpers

    private func waitForState(
        _ engine: SearchEngine,
        timeoutMs: Int = 1_500,
        predicate: (SearchEngine.State) -> Bool
    ) async {
        let deadline = ContinuousClock.now + .milliseconds(timeoutMs)
        while ContinuousClock.now < deadline {
            if predicate(engine.state) { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}

@MainActor
private final class ControlledSearchProviderStub: PlaceSearchProvider, NearbyRouteSearchProvider {
    var resultCalls = 0
    var suggestCalls = 0
    var suggestCancels = 0
    var searchCancels = 0
    var resultsHandler: ((SearchQuery) throws -> [PlaceResult])?
    var asyncResultsHandler: ((SearchQuery) async throws -> [PlaceResult])?
    var lastSuggestCallback: (@MainActor @Sendable ([PlaceSuggestion]) -> Void)?

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        suggestCalls += 1
        lastSuggestCallback = onUpdate
    }

    func cancelSuggestions() {
        suggestCancels += 1
    }

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        resultCalls += 1
        if let asyncResultsHandler {
            return try await asyncResultsHandler(query)
        }
        if let resultsHandler {
            return try resultsHandler(query)
        }
        return []
    }

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        try await results(for: .category(category),
                          region: MKCoordinateRegion(center: center.coordinate,
                                                     span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)),
                          inVisibleRegion: false)
    }

    func cancelSearch() {
        searchCancels += 1
    }
}

/// A network client that never answers. It keeps the thumbnail tests offline and deterministic.
private struct FailingEnrichmentNetwork: EnrichmentNetworkClient {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        throw URLError(.notConnectedToInternet)
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        throw URLError(.notConnectedToInternet)
    }
}
