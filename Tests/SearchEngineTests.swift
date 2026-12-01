import MapKit
import XCTest
@testable import NovaMaps

final class SearchEngineTests: XCTestCase {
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
        for _ in 0..<50 {
            if case .empty = engine.state { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("New request did not complete")
    }
}

@MainActor
private final class ControlledProvider: PlaceSearchProvider {
    var pending: [String: CheckedContinuation<[PlaceResult], any Error>] = [:]
    var didStart: (() -> Void)?
    var latestRestriction = false

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {}
    func cancelSuggestions() {}
    func cancelSearch() {}

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        guard case let .text(text) = query else { return [] }
        latestRestriction = inVisibleRegion
        return try await withCheckedThrowingContinuation { continuation in
            pending[text] = continuation
            didStart?()
        }
    }
}
