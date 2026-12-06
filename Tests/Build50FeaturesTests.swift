import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class Build50FeaturesTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "cz.novamaps.tests.features50.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    // MARK: - Feature A: Pinned Destinations in Search

    func testFeatureAPinnedDestinationsOfflineAccessCapRenameAndDeleteCleanup() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let library = LocalLibrary(defaults: defaults)
        XCTAssertTrue(library.pinnedDestinations.isEmpty, "No invented placeholders when user has no saved pins")

        let points = (0..<5).map { i in
            GeoPoint(latitude: 49.59 + Double(i) * 0.002, longitude: 17.25)!
        }
        for (idx, pt) in points.enumerated() {
            library.save(reference: .coordinate(pt), name: "Destination \(idx)", role: .favorite, coordinate: pt)
        }
        let savedIDs = library.pins.map(\.id)
        XCTAssertEqual(savedIDs.count, 5)

        // Pin all 5 -> capped at 4 most recent
        for id in savedIDs {
            library.pinDestination(id)
        }
        XCTAssertEqual(library.pinnedDestinations.count, LocalLibrary.maxPinnedDestinations)
        XCTAssertEqual(library.pinnedDestinations.first?.id, savedIDs.last)

        // Rename reflects immediately in pinnedDestinations
        let target = try XCTUnwrap(library.pinnedDestinations.first)
        library.updatePin(target, name: "Renamed Gym", note: nil, role: .favorite, collectionID: nil)
        XCTAssertEqual(library.pinnedDestinations.first?.name, "Renamed Gym")

        // Reload from UserDefaults (offline persistence roundtrip)
        let reloaded = LocalLibrary(defaults: defaults)
        XCTAssertEqual(reloaded.pinnedDestinations.count, LocalLibrary.maxPinnedDestinations)
        XCTAssertEqual(reloaded.pinnedDestinations.first?.name, "Renamed Gym")

        // Deleting a pinned place cleans up its pinned link immediately
        let toDelete = try XCTUnwrap(reloaded.pinnedDestinations.first)
        reloaded.remove(toDelete)
        XCTAssertFalse(reloaded.isPinnedDestination(toDelete.id))
        XCTAssertFalse(reloaded.pinnedDestinations.contains(where: { $0.id == toDelete.id }))
    }

    func testFeatureAPinnedDestinationsIncludesHomeAndWorkAutomatically() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let library = LocalLibrary(defaults: defaults)
        let home = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let work = try XCTUnwrap(GeoPoint(latitude: 49.598, longitude: 17.259))
        library.save(reference: .coordinate(home), name: "My Home", role: .home, coordinate: home)
        library.save(reference: .coordinate(work), name: "My Office", role: .work, coordinate: work)

        XCTAssertEqual(library.pinnedDestinations.count, 2)
        XCTAssertTrue(library.pinnedDestinations.contains(where: { $0.role == .home }))
        XCTAssertTrue(library.pinnedDestinations.contains(where: { $0.role == .work }))
    }

    // MARK: - Feature B: Viewport Coverage & Sources (zero network trigger on read)

    func testFeatureBInspectingRadarLayerStateTriggersZeroNetworkCalls() async throws {
        actor CountingProvider: RadarDataProviding {
            private(set) var calls = 0
            func load(_ request: RadarRequest) async throws -> RadarFetchResult {
                calls += 1
                let now = Date()
                return RadarFetchResult(markers: [], osmBase: now, fetchedAt: now,
                                        receivedElements: 0, parsedCandidates: 0,
                                        deduplicatedCount: 0, rejectedCount: 0, source: "OpenStreetMap Overpass")
            }
            func cachedBytes() async -> Int { 0 }
            func clear() async {}
        }

        let provider = CountingProvider()
        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        // Reading all metadata exposed in Layers -> Coverage and sources must trigger 0 network calls.
        _ = store.statusTitle
        _ = store.visibleMarkers
        _ = store.sourceUpdatedAt
        _ = store.lastFetchedAt
        _ = store.diagnostics.source
        let calls = await provider.calls
        XCTAssertEqual(calls, 0, "Inspecting layer coverage metadata must not trigger network requests")
    }

    // MARK: - Section 6.5: Official Waze HTTPS deep link validation

    func testSection65WazeDeepLinkUsesPublicHTTPSWithValidCoordinates() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.593812, longitude: 17.250934))
        let url = try XCTUnwrap(PlaceDetailView.wazeURL(for: point))
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "waze.com")
        XCTAssertEqual(url.path, "/ul")
        let query = url.query ?? ""
        XCTAssertTrue(query.contains("ll=49.593812,17.250934"))
        XCTAssertTrue(query.contains("navigate=yes"))
    }
}
