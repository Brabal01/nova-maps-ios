import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class Build50RadarIntegrityTests: XCTestCase {
    private let olomoucA = GeoPoint(latitude: 49.591, longitude: 17.247)!
    private let brnoB = GeoPoint(latitude: 49.195, longitude: 16.607)!

    private func makeMarker(id: String, point: GeoPoint, kind: SpeedCameraEncounter.Kind = .fixedSpeed,
                            role: RadarEnforcementMarker.Role = .device) -> RadarEnforcementMarker {
        RadarEnforcementMarker(
            id: id, kind: kind, role: role, point: point,
            limit: .kilometers(50),
            directionDegrees: nil, directionRaw: nil, osmType: "node", osmID: Int64(abs(id.hashValue % 100_000)),
            relationID: nil, sourceUpdatedAt: Date(), evidence: .mappedNode, sectionLength: nil
        )
    }

    private func makeResult(markers: [RadarEnforcementMarker], now: Date = Date()) -> RadarFetchResult {
        RadarFetchResult(
            markers: markers, osmBase: now, fetchedAt: now,
            receivedElements: markers.count, parsedCandidates: markers.count,
            deduplicatedCount: 0, rejectedCount: 0, source: "OpenStreetMap Overpass"
        )
    }

    // MARK: - R2: A -> B -> A race & snapshot restoration

    func testR2ViewportABABeforeDebounceRestoresAAndCancelsB() async throws {
        let ptA = olomoucA
        let resA = makeResult(markers: [makeMarker(id: "node-A", point: ptA)])
        let resB = makeResult(markers: [makeMarker(id: "node-B", point: brnoB)])
        let provider = ScriptedRadarProvider()
        await provider.setHandler { request in
            request.bounds.contains(ptA) ? resA : resB
        }

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 120_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        let vpA = RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04)
        let vpB = RadarViewport(center: brnoB, latitudeSpan: 0.03, longitudeSpan: 0.04)

        // 1. Load A
        store.update(vpA)
        await waitFor(store) { $0.state == .available && $0.visibleMarkers.first?.id == "node-A" }
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"])

        // 2. Pan to B, then return to A BEFORE B's 120ms debounce fires
        store.update(vpB)
        store.update(vpA)
        try await Task.sleep(for: .milliseconds(220))

        XCTAssertEqual(store.state, .available)
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"], "Returning to A must cancel pending B and restore A's marker")
        let calls = await provider.callCount
        XCTAssertEqual(calls, 1, "Cancelled B must never hit the provider")
    }

    func testR2ViewportABAWhileBInFlightIgnoresLateB() async throws {
        let ptA = olomoucA
        let resA = makeResult(markers: [makeMarker(id: "node-A", point: ptA)])
        let resB = makeResult(markers: [makeMarker(id: "node-B", point: brnoB)])
        let provider = ScriptedRadarProvider()
        await provider.setHandler { request in
            if request.bounds.contains(ptA) {
                return resA
            }
            try await Task.sleep(for: .milliseconds(120))
            return resB
        }

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 15_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        let vpA = RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04)
        let vpB = RadarViewport(center: brnoB, latitudeSpan: 0.03, longitudeSpan: 0.04)

        store.update(vpA)
        await waitFor(store) { $0.state == .available }

        // Start B and let B enter in-flight state
        store.update(vpB)
        await waitFor(store) { $0.state == .loading }

        // Return to A while B is still in flight
        store.update(vpA)
        XCTAssertEqual(store.state, .available)
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"])

        // Wait past B's completion window
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(store.state, .available)
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"], "Late B completion must never overwrite A")
    }

    // MARK: - R2: Busy/Deferred honesty & stationary recovery

    func testR2BusyErrorDoesNotLieAsAvailableAndAutoRecoversStationary() async throws {
        let camA = makeMarker(id: "node-A", point: olomoucA)
        let provider = ScriptedRadarProvider()
        await provider.setNextAllowedDate(Date().addingTimeInterval(0.08))
        await provider.setSequence([
            .failure(RadarDataError.busy),
            .success(makeResult(markers: [camA]))
        ])

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        let vpA = RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04)
        store.update(vpA)

        // First attempt returns .busy -> must NOT report .available; then stationary auto-retry succeeds!
        await waitFor(store) { $0.diagnostics.phase == "deferred" || $0.state == .available }
        if store.diagnostics.phase == "deferred" {
            XCTAssertNotEqual(store.state, .available, ".busy without fresh snapshot must never report .available")
        }
        await waitFor(store, timeoutMs: 2_000) { $0.state == .available && $0.visibleMarkers.count == 1 }
        XCTAssertEqual(store.state, .available)
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"])
    }

    // MARK: - R1: Consent matrix & revocation while in-flight

    func testR1AllowsRadarMapDataConsentMatrix() {
        // Fresh install: nil + enabled=false -> false
        var fresh = NavigationSettings.RoadValues()
        XCTAssertNil(fresh.radarMapConsent)
        XCTAssertFalse(fresh.allowsRadarMapData)

        // Legacy upgrade: nil + enabled=true -> true
        fresh.enabled = true
        XCTAssertTrue(fresh.allowsRadarMapData)

        // Explicit false overrides enabled=true
        fresh.radarMapConsent = false
        XCTAssertFalse(fresh.allowsRadarMapData)

        // Explicit true allows even when enabled=false
        fresh.enabled = false
        fresh.radarMapConsent = true
        XCTAssertTrue(fresh.allowsRadarMapData)
    }

    func testR1ConsentRevokedWhileLoadingDropsMarkers() async throws {
        let resA = makeResult(markers: [makeMarker(id: "node-A", point: olomoucA)])
        let provider = ScriptedRadarProvider()
        await provider.setHandler { _ in
            try await Task.sleep(for: .milliseconds(120))
            return resA
        }

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)
        store.update(RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04))
        await waitFor(store) { $0.state == .loading }

        // Revoke consent mid-flight
        store.configure(options: options, hasConsent: false)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(store.state, .consentRequired)
        XCTAssertTrue(store.visibleMarkers.isEmpty)
    }

    // MARK: - R1/R2: Partial coverage, border filtering, composer dedup & cached visibleMarkers

    func testR2PartialCoverageAndBorderMarkerFiltering() async throws {
        let camCZ = makeMarker(id: "node-cz", point: olomoucA)
        let camDE = makeMarker(id: "node-de", point: GeoPoint(latitude: 50.11, longitude: 8.68)!)
        let res = makeResult(markers: [camCZ, camDE])
        let provider = ScriptedRadarProvider()
        await provider.setHandler { _ in res }

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        // Wide viewport (> maximumLatitudeSpan 0.20) -> partial coverage
        let wideVP = RadarViewport(center: olomoucA, latitudeSpan: 0.45, longitudeSpan: 0.55)
        store.update(wideVP)
        await waitFor(store) { $0.state == .partial }
        XCTAssertEqual(store.state, .partial)
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-cz"], "Restricted-country camera must be filtered out")
    }

    func testR1RadarMapComposerDeduplicatesCoincidentEnforcementAndPreservesDistinctNearby() {
        let p1 = GeoPoint(latitude: 49.5910, longitude: 17.2470)!
        let p2 = GeoPoint(latitude: 49.59105, longitude: 17.24705)! // ~6m away (same physical camera)
        let p3 = GeoPoint(latitude: 49.5920, longitude: 17.2470)!   // ~111m away (distinct camera)

        var content = RouteMapContent()
        content.markers.append(RouteMapMarker(
            point: p1, title: "Fixed speed camera",
            kind: .enforcement(id: "enf-1", kind: .fixedSpeed, role: .device, passed: false)
        ))

        let coincident = makeMarker(id: "node-99", point: p2, kind: .fixedSpeed, role: .device)
        let distinct = makeMarker(id: "node-100", point: p3, kind: .fixedSpeed, role: .device)

        let composed = RadarMapComposer.appending([coincident, distinct], to: content)
        XCTAssertEqual(composed.markers.count, 2, "Coincident enforcement+radar must dedup; distinct camera 111m away must remain")
    }

    func testP2VisibleMarkersCapPreservesSelectedMarker() async throws {
        let markers = (0..<200).map { i in
            makeMarker(
                id: "node-\(i)",
                point: GeoPoint(latitude: 49.55 + Double(i) * 0.001, longitude: 17.247)!
            )
        }
        let res = makeResult(markers: markers)
        let provider = ScriptedRadarProvider()
        await provider.setHandler { _ in res }

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)
        store.selectedMarkerID = "node-199" // Farthest camera

        store.update(RadarViewport(center: olomoucA, latitudeSpan: 0.04, longitudeSpan: 0.04))
        await waitFor(store) { $0.state == .available }
        XCTAssertEqual(store.visibleMarkers.count, 160)
        XCTAssertTrue(store.visibleMarkers.contains(where: { $0.id == "node-199" }), "Selected camera must survive 160-marker cap")
    }

    // MARK: - P0: The layer must appear from cache and recover from transient provider states

    func testLayerPaintsFromCachedBatchWithoutWaitingForTheNetwork() async throws {
        let camA = makeMarker(id: "node-A", point: olomoucA)
        let provider = SuspendedRadarProvider(cached: makeResult(markers: [camA]))

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        store.update(RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04))

        // The network never answers. The cached batch alone must paint the layer.
        await waitFor(store, timeoutMs: 1_500) { $0.visibleMarkers.count == 1 }
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"],
                       "A cached batch must be visible without waiting for the network")
        await provider.release()
    }

    func testRateLimitedResponseIsRetriedInsteadOfEndingAsUnavailable() async throws {
        let camA = makeMarker(id: "node-A", point: olomoucA)
        let provider = ScriptedRadarProvider()
        await provider.setNextAllowedDate(Date().addingTimeInterval(0.05))
        await provider.setSequence([
            .failure(RadarDataError.http(429)),
            .success(makeResult(markers: [camA]))
        ])

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        store.update(RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04))

        await waitFor(store, timeoutMs: 3_000) { $0.state == .available && $0.visibleMarkers.count == 1 }
        XCTAssertEqual(store.state, .available, "A rate-limited response must be retried, not abandoned")
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"])
    }

    func testRepeatedTransientFailureStopsAfterABoundedNumberOfAttempts() async throws {
        let provider = ScriptedRadarProvider()
        await provider.setNextAllowedDate(Date().addingTimeInterval(0.02))
        await provider.setSequence(Array(repeating: .failure(RadarDataError.busy), count: 20))

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        store.update(RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04))
        try await Task.sleep(for: .milliseconds(900))

        let calls = await provider.callCount
        XCTAssertGreaterThanOrEqual(calls, 2, "A transient failure must be retried at least once")
        XCTAssertLessThanOrEqual(calls, 4, "Automatic retries must stay bounded")
        XCTAssertNotEqual(store.state, .available, "A failed load must never claim available data")
    }

    func testFailedRefreshKeepsUsableMarkersAndReportsStale() async throws {
        let camA = makeMarker(id: "node-A", point: olomoucA)
        let initial = makeResult(markers: [camA])
        let provider = ScriptedRadarProvider()
        await provider.setHandler { _ in initial }

        let store = RadarLayerStore(provider: provider, debounceNanoseconds: 10_000_000)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        store.configure(options: options, hasConsent: true)

        let viewport = RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04)
        store.update(viewport)
        await waitFor(store) { $0.state == .available }
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"])

        // The refresh fails. Usable points stay on the map and the layer reports stale data.
        await provider.setHandler { _ in throw RadarDataError.http(503) }
        store.refresh()

        await waitFor(store, timeoutMs: 1_200) { $0.state == .stale }
        XCTAssertEqual(store.state, .stale)
        XCTAssertEqual(store.visibleMarkers.map(\.id), ["node-A"],
                       "Usable points must stay visible during a failed refresh")
    }

    func testNearbyViewportsShareOneAcquisitionKey() throws {
        let first = RadarViewport(center: olomoucA, latitudeSpan: 0.03, longitudeSpan: 0.04)
        let nearby = RadarViewport(center: GeoPoint(latitude: 49.5912, longitude: 17.2471)!,
                                   latitudeSpan: 0.03, longitudeSpan: 0.04)
        let far = RadarViewport(center: brnoB, latitudeSpan: 0.03, longitudeSpan: 0.04)

        let firstBounds = try XCTUnwrap(first.requestBounds())
        let nearbyBounds = try XCTUnwrap(nearby.requestBounds())
        let farBounds = try XCTUnwrap(far.requestBounds())

        XCTAssertEqual(RadarRequest(bounds: firstBounds).cacheKey,
                       RadarRequest(bounds: nearbyBounds).cacheKey,
                       "A small pan must reuse the cached acquisition instead of issuing a new request")
        XCTAssertNotEqual(RadarRequest(bounds: firstBounds).cacheKey,
                          RadarRequest(bounds: farBounds).cacheKey)
        XCTAssertTrue(firstBounds.contains(olomoucA),
                      "The acquisition box must still cover the whole viewport")
    }

    func testViewportAcrossAntiMeridianIsReportedAsPartialCoverage() throws {
        let viewport = RadarViewport(center: GeoPoint(latitude: 0, longitude: 179.95)!,
                                     latitudeSpan: 0.05, longitudeSpan: 0.20)
        XCTAssertTrue(viewport.crossesAntiMeridian)
        XCTAssertTrue(viewport.isPartiallyBounded,
                      "A viewport across the anti-meridian must report reduced coverage")
        let bounds = try XCTUnwrap(viewport.requestBounds())
        XCTAssertGreaterThan(bounds.east - bounds.west, 0)
        XCTAssertLessThanOrEqual(bounds.east, 180)
    }

    // MARK: - Helpers

    private func waitFor(_ store: RadarLayerStore, timeoutMs: Int = 1_500, predicate: (RadarLayerStore) -> Bool) async {
        let deadline = ContinuousClock.now + .milliseconds(timeoutMs)
        while ContinuousClock.now < deadline {
            if predicate(store) { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}

private actor ScriptedRadarProvider: RadarDataProviding {
    private var handler: (@Sendable (RadarRequest) async throws -> RadarFetchResult)?
    private var sequence: [Result<RadarFetchResult, Error>] = []
    private var nextAllowed: Date?
    private(set) var callCount = 0

    func setHandler(_ block: @escaping @Sendable (RadarRequest) async throws -> RadarFetchResult) {
        handler = block
    }

    func setSequence(_ items: [Result<RadarFetchResult, Error>]) {
        sequence = items
    }

    func setNextAllowedDate(_ date: Date?) {
        nextAllowed = date
    }

    func load(_ request: RadarRequest) async throws -> RadarFetchResult {
        callCount += 1
        if !sequence.isEmpty {
            let next = sequence.removeFirst()
            return try next.get()
        }
        if let handler {
            return try await handler(request)
        }
        throw RadarDataError.invalidData
    }

    func cachedBytes() async -> Int { 0 }
    func clear() async {}
    func nextAllowedRequestDate() async -> Date? { nextAllowed }
}

/// A provider whose network never answers but that already holds a cached batch.
/// The layer must paint the cached batch instead of waiting for the network.
private actor SuspendedRadarProvider: RadarDataProviding {
    private let cached: RadarFetchResult
    private var released = false
    private(set) var loadCount = 0

    init(cached: RadarFetchResult) {
        self.cached = cached
    }

    func load(_ request: RadarRequest) async throws -> RadarFetchResult {
        loadCount += 1
        while !released {
            try await Task.sleep(for: .milliseconds(10))
        }
        return cached
    }

    func release() {
        released = true
    }

    func cachedResult(for request: RadarRequest) async -> RadarFetchResult? { cached }
    func cachedBytes() async -> Int { 0 }
    func clear() async {}
}
