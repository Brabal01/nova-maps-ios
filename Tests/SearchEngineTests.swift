import MapKit
import XCTest
@testable import NovaMaps

final class SearchEngineTests: XCTestCase {
    @MainActor
    func testTypingLeavesPinsEmptyAndSubmittingCategoryCommitsResponse() async throws {
        let provider = ControlledProvider()
        let engine = SearchEngine(provider: provider)
        let region = scope()
        engine.query = "Restaurace"
        let suggested = expectation(description: "The completer receives the draft")
        provider.didSuggest = { suggested.fulfill() }
        engine.queryChanged(region: region)
        await fulfillment(of: [suggested], timeout: 2)
        guard case .typing = engine.state else { return XCTFail("Expected typing state") }
        XCTAssertTrue(engine.places.isEmpty)
        XCTAssertNil(engine.batch)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery(engine.query), .restaurants)
        XCTAssertNil(PlaceCategory.fromGeneralQuery("Restaurace v Praze"))

        let started = expectation(description: "The category search begins")
        provider.didStart = { started.fulfill() }
        engine.run(.category(.restaurants), region: region)
        await fulfillment(of: [started], timeout: 2)
        guard case .loading = engine.state else { return XCTFail("Expected a submitted request") }
        let result = place(latitude: 49.59, longitude: 17.25)
        try XCTUnwrap(provider.pending.removeValue(forKey: "restaurants")).resume(returning: [result, result])
        await waitFor { engine.batch != nil }
        XCTAssertEqual(engine.places.map(\.id), [result.id])
        XCTAssertTrue(engine.canSearchArea)
    }

    @MainActor
    func testChangingAreaRetainsOldMapBatchUntilNewQueryFinishes() async throws {
        let provider = ControlledProvider()
        let engine = SearchEngine(provider: provider)
        let original = scope()
        let moved = scope(latitude: 49.70)
        let oldStarted = expectation(description: "Original query")
        provider.didStart = { oldStarted.fulfill() }
        engine.run(.category(.restaurants), region: original)
        await fulfillment(of: [oldStarted], timeout: 2)
        let initial = place(latitude: 49.59, longitude: 17.25)
        try XCTUnwrap(provider.pending.removeValue(forKey: "restaurants")).resume(returning: [initial])
        await waitFor { engine.batch != nil }
        let batchID = engine.batch?.id

        let newStarted = expectation(description: "Same query in the new visible region")
        provider.didStart = { newStarted.fulfill() }
        engine.repeatLast(region: moved, inArea: true)
        await fulfillment(of: [newStarted], timeout: 2)
        XCTAssertTrue(provider.latestRestriction)
        XCTAssertEqual(provider.latestRegion?.center.latitude, moved.center.latitude)
        XCTAssertEqual(engine.batch?.id, batchID)
        XCTAssertEqual(engine.places.map(\.id), [initial.id])

        try XCTUnwrap(provider.pending.removeValue(forKey: "restaurants")).resume(returning: [])
        await waitForEmpty(engine)
        XCTAssertNotEqual(engine.batch?.id, batchID)
        XCTAssertTrue(engine.places.isEmpty)
    }

    func testViewportFitsClusterWithoutAnExceptionalResult() {
        let cluster = [
            GeoPoint(latitude: 49.595, longitude: 17.25),
            GeoPoint(latitude: 49.597, longitude: 17.26),
            GeoPoint(latitude: 49.590, longitude: 17.25),
            GeoPoint(latitude: 49.580, longitude: 17.24)
        ].compactMap { $0 }
        let outlier = GeoPoint(latitude: 50.07, longitude: 14.43)!
        XCTAssertEqual(SearchViewport.fitPoints(cluster + [outlier]), cluster)
        let region = scope()
        XCTAssertFalse(SearchViewport.changedMeaningfully(from: region, to: scope(latitude: 49.59001)))
        XCTAssertTrue(SearchViewport.changedMeaningfully(from: region, to: scope(latitude: 49.70)))
    }

    func testNearbySearchWidensCloseCameraAndKeepsExplicitArea() {
        let center = CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25)
        let close = MKCoordinateRegion(center: center, latitudinalMeters: 80, longitudinalMeters: 80)
        XCTAssertGreaterThan(SearchViewport.nearby(close, location: nil, scoped: false).span.latitudeDelta, 0.04)
        XCTAssertEqual(SearchViewport.nearby(close, location: nil, scoped: true).span.latitudeDelta,
                       close.span.latitudeDelta)
    }

    @MainActor
    func testLateResponseCannotOverwriteNewerSearch() async throws {
        let provider = ControlledProvider()
        let engine = SearchEngine(provider: provider)
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
            latitudinalMeters: 10_000, longitudinalMeters: 10_000
        )

        let oldStarted = expectation(description: "Old request started")
        provider.didStart = { oldStarted.fulfill() }
        engine.run(.text("old"), region: region)
        await fulfillment(of: [oldStarted], timeout: 2)

        let newStarted = expectation(description: "New request started")
        provider.didStart = { newStarted.fulfill() }
        engine.inVisibleRegion = true
        engine.run(.text("new"), region: region)
        await fulfillment(of: [newStarted], timeout: 2)
        XCTAssertTrue(provider.latestRestriction)

        try XCTUnwrap(provider.pending.removeValue(forKey: "new")).resume(returning: [])
        await waitForEmpty(engine)

        let point = try XCTUnwrap(GeoPoint(latitude: 49.59, longitude: 17.25))
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate))
        try XCTUnwrap(provider.pending.removeValue(forKey: "old"))
            .resume(returning: [PlaceResult(item: item, point: point)])
        for _ in 0..<10 { await Task.yield() }
        guard case .empty = engine.state else {
            return XCTFail("The cancelled request replaced the new result")
        }
    }

    @MainActor
    private func waitForEmpty(_ engine: SearchEngine) async {
        await waitFor {
            if case .empty = engine.state { return true }
            return false
        }
    }

    private func scope(latitude: Double = 49.59) -> MKCoordinateRegion {
        MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: latitude, longitude: 17.25),
                           latitudinalMeters: 10_000, longitudinalMeters: 10_000)
    }

    private func place(latitude: Double, longitude: Double) -> PlaceResult {
        let point = GeoPoint(latitude: latitude, longitude: longitude)!
        return PlaceResult(item: MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate)), point: point)
    }

    @MainActor
    private func waitFor(_ predicate: () -> Bool) async {
        for _ in 0..<50 {
            if predicate() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("New request did not complete")
    }
}

@MainActor
private final class ControlledProvider: PlaceSearchProvider {
    var pending: [String: CheckedContinuation<[PlaceResult], any Error>] = [:]
    var didStart: (() -> Void)?
    var didSuggest: (() -> Void)?
    var latestRestriction = false
    var latestRegion: MKCoordinateRegion?

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        didSuggest?()
    }
    func cancelSuggestions() {}
    func cancelSearch() {}

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        let key: String
        switch query {
        case let .text(text): key = text
        case let .category(category): key = category.rawValue
        case .suggestion: return []
        }
        latestRestriction = inVisibleRegion
        latestRegion = region
        return try await withCheckedThrowingContinuation { continuation in
            pending[key] = continuation
            didStart?()
        }
    }
}
