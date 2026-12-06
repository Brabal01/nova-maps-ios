import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V7PerformanceAndStabilityTests: XCTestCase {
    func testAsyncImportPreviewValidatesOffMainActorAndMatchesSyncResult() async throws {
        let suite = "V7PerfTests.import.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let source = LocalLibrary(defaults: defaults)
        for index in 0..<25 {
            let point = try XCTUnwrap(GeoPoint(latitude: 49.59 + Double(index) * 0.001, longitude: 17.25))
            source.save(reference: .coordinate(point), name: "Place \(index)", role: .favorite, coordinate: point)
        }
        let archive = try source.exportArchiveData()

        let targetSuite = "V7PerfTests.importTarget.\(UUID().uuidString)"
        let targetDefaults = try XCTUnwrap(UserDefaults(suiteName: targetSuite))
        defer { targetDefaults.removePersistentDomain(forName: targetSuite) }
        let target = LocalLibrary(defaults: targetDefaults)

        let syncPreview = try target.previewImport(archive, mode: .merge)
        let asyncPreview = try await target.previewImportAsync(archive, mode: .merge)
        XCTAssertEqual(asyncPreview.newPinCount, syncPreview.newPinCount)
        XCTAssertEqual(asyncPreview.validPins.count, 25)
        XCTAssertEqual(asyncPreview.invalidItemCount, 0)
    }

    func testRadarLayerCoalescesRepeatedIdenticalViewportUpdates() async throws {
        actor Counter {
            var calls = 0
            func increment() { calls += 1 }
            func value() -> Int { calls }
        }
        struct CountingRadarProvider: RadarDataProviding {
            let counter: Counter
            func load(_ request: RadarRequest) async throws -> RadarFetchResult {
                await counter.increment()
                let now = Date()
                return RadarFetchResult(markers: [], osmBase: now, fetchedAt: now,
                                        receivedElements: 0, parsedCandidates: 0,
                                        deduplicatedCount: 0, rejectedCount: 0, source: "stub")
            }
            func cachedBytes() async -> Int { 0 }
            func clear() async {}
        }

        let counter = Counter()
        let store = RadarLayerStore(provider: CountingRadarProvider(counter: counter))
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        options.radarMapConsent = true
        store.configure(options: options, hasConsent: true)

        let viewport = RadarViewport(
            center: try XCTUnwrap(GeoPoint(latitude: 49.594, longitude: 17.251)),
            latitudeSpan: 0.03,
            longitudeSpan: 0.04
        )
        // Rapid duplicate viewport updates must coalesce into a single debounced provider fetch.
        for _ in 0..<5 {
            store.update(viewport)
        }
        try await Task.sleep(for: .milliseconds(700))
        let count = await counter.value()
        XCTAssertEqual(count, 1, "Identical rapid viewport updates must not trigger a request storm")
    }
}
