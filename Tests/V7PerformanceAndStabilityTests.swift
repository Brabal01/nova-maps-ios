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

    func testRouteOverlayManagerSkipsRedundantReconciliationsOnIdenticalUpdates() throws {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        let p1 = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let p2 = try XCTUnwrap(GeoPoint(latitude: 49.598, longitude: 17.259))
        let routeID = UUID()
        let content = RouteMapContent(
            paths: [RouteMapContent.Path(id: routeID, geometry: [[p1, p2]], style: .driving)],
            markers: [RouteMapMarker(point: p2, title: "Destination", kind: .finish)]
        )

        manager.update(on: map, content: content, mapStyle: .standard, provider: .valhalla,
                       trafficState: .disabled, trafficSource: .none)
        let baseline = manager.updateReconciliations
        XCTAssertEqual(baseline, 1)

        // Simulate 50 steady GPS ticks with unchanged route content
        for _ in 0..<50 {
            manager.update(on: map, content: content, mapStyle: .standard, provider: .valhalla,
                           trafficState: .disabled, trafficSource: .none)
        }
        XCTAssertEqual(manager.updateReconciliations, baseline, "Identical route ticks must be O(1) no-op")
    }

    func testSearchMapMarkersCachesSteadyViewportLayout() throws {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        map.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
            span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
        )
        let manager = SearchMapMarkers()
        let pt = try XCTUnwrap(GeoPoint(latitude: 49.594, longitude: 17.251))
        let item = MKMapItem(placemark: MKPlacemark(coordinate: pt.coordinate))
        item.name = "Test Place"
        let places = [PlaceResult(item: item, point: pt)]

        manager.update(on: map, results: places, selected: nil, topInset: 20, bottomInset: 240)
        XCTAssertEqual(manager.layoutPasses, 1)

        for _ in 0..<25 {
            manager.update(on: map, results: places, selected: nil, topInset: 20, bottomInset: 240)
        }
        XCTAssertEqual(manager.layoutPasses, 1, "Unchanged results and viewport must skip redundant layout passes")
    }

    func testAlongRouteSearchCachesRepeatedCategoryPerRoute() async throws {
        @MainActor
        final class CountingNearbyProvider: NearbyRouteSearchProvider {
            var calls = 0
            let place: PlaceResult
            init(place: PlaceResult) { self.place = place }
            func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
                calls += 1
                return [place]
            }
        }

        let p1 = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let p2 = try XCTUnwrap(GeoPoint(latitude: 49.598, longitude: 17.259))
        let item = MKMapItem(placemark: MKPlacemark(coordinate: p1.coordinate))
        item.name = "Fuel Stop"
        let provider = CountingNearbyProvider(place: PlaceResult(item: item, point: p1, customCategory: .fuel))
        let engine = AlongRouteSearchEngine(provider: provider)

        let now = Date()
        let legOption = LegOption(
            name: "Main",
            distance: 1_200,
            duration: 180,
            geometry: [p1, p2],
            steps: [],
            notices: [],
            tolls: .absent,
            highways: .absent,
            providerMetadata: .fixture
        )
        let route = RouteAlternative(
            id: UUID(),
            legs: [RouteLeg(index: 0, option: legOption, departure: now, arrival: now.addingTimeInterval(180))]
        )

        engine.find(.fuel, along: route)
        let deadline = ContinuousClock.now + .seconds(2)
        while engine.status == .loading && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        let callsAfterFirst = provider.calls
        XCTAssertGreaterThan(callsAfterFirst, 0)

        // Second lookup for identical route + category must hit cache with 0 additional calls.
        engine.find(.fuel, along: route)
        XCTAssertEqual(provider.calls, callsAfterFirst)
        XCTAssertEqual(engine.status, .found)
    }
}
