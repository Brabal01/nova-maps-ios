import Foundation
import MapKit
import UIKit
import XCTest
@testable import NovaMaps

@MainActor
final class GlobalTrafficAndRenderingV62Tests: XCTestCase {
    private func sampleNorthboundRoute() -> [GeoPoint] {
        [
            GeoPoint(latitude: 49.5900, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5920, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5940, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5960, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5980, longitude: 17.2500)!
        ]
    }

    private func makeRoute(polyline: [GeoPoint], provider: RoutingProviderKind = .apple) -> RouteAlternative {
        let option = LegOption(
            name: "Test Route",
            distance: TrafficRouteSlicer.polylineLength(polyline),
            duration: 240,
            geometry: polyline,
            steps: [],
            notices: [],
            tolls: .unavailable,
            highways: .unavailable,
            providerMetadata: RouteProviderMetadata(
                provider: provider,
                fallbackFrom: nil,
                dataQuality: provider == .apple ? .textInferred : .structured,
                attribution: provider.attribution
            )
        )
        let now = Date()
        return RouteAlternative(legs: [RouteLeg(index: 0, option: option, departure: now, arrival: now.addingTimeInterval(240))])
    }

    // MARK: - Traffic Matching & Global Coordinator (Milestone 2, F-001)

    func testUnavailableSourceNeverFabricatesTrafficSegments() async {
        let coordinator = GlobalTrafficCoordinator(adapters: [])
        let route = makeRoute(polyline: sampleNorthboundRoute(), provider: .apple)
        let snapshot = await coordinator.traffic(for: route, mode: .driving)
        XCTAssertNotNil(snapshot)
        XCTAssertTrue(snapshot?.segments.isEmpty == true)
        XCTAssertEqual(snapshot?.source, .appleNativeMapLayer)
        XCTAssertEqual(snapshot?.hasStructuredSegments, false)
    }

    func testAppleGeometryCannotReachEligibleTrafficAdapter() async {
        let coordinator = GlobalTrafficCoordinator(adapters: [MeasuredTrafficAdapter()])
        let points = sampleNorthboundRoute()
        let apple = makeRoute(polyline: points, provider: .apple)
        let open = makeRoute(polyline: points, provider: .osrm)
        let appleEligible = await coordinator.hasStructuredAdapter(for: apple)
        let openEligible = await coordinator.hasStructuredAdapter(for: open)
        let appleSnapshot = await coordinator.traffic(for: apple, mode: .driving)
        let openSnapshot = await coordinator.traffic(for: open, mode: .driving)
        XCTAssertFalse(appleEligible)
        XCTAssertTrue(openEligible)
        XCTAssertEqual(appleSnapshot?.source, .appleNativeMapLayer)
        XCTAssertTrue(appleSnapshot?.segments.isEmpty == true)
        XCTAssertEqual(openSnapshot?.segments.map(\.severity), [.heavy])
    }

    func testRouteTrafficRefreshKeepsValidSnapshotWhenProviderReturnsEmpty() async throws {
        let now = Date()
        let adapter = OnceMeasuredTrafficAdapter(now: now)
        let coordinator = GlobalTrafficCoordinator(adapters: [adapter], cacheTTL: 0, clock: { now })
        let route = makeRoute(polyline: sampleNorthboundRoute(), provider: .osrm)
        let initialValue = await coordinator.traffic(for: route, mode: .driving)
        let initial = try XCTUnwrap(initialValue)
        XCTAssertEqual(initial.availability(at: now), .partial)
        XCTAssertEqual(initial.expiresAt, now.addingTimeInterval(30))
        XCTAssertEqual(initial.receivedObservations, 1)
        XCTAssertEqual(initial.segments.map(\.severity), [.heavy])

        let refresh = await coordinator.traffic(for: route, mode: .driving)
        XCTAssertEqual(refresh, initial)
        XCTAssertEqual(refresh?.availability(at: now.addingTimeInterval(30)), .stale)

        await coordinator.invalidateAll()
        let cleared = await coordinator.traffic(for: route, mode: .driving)
        XCTAssertEqual(cleared?.source, TrafficDataSource.none)
        XCTAssertEqual(cleared?.availability(at: now), .unavailable)
    }

    func testMeasuredFreeFlowOnSecondLegDoesNotPaintGap() throws {
        let now = Date()
        let first = Array(sampleNorthboundRoute().prefix(2))
        let second = [
            GeoPoint(latitude: 49.598, longitude: 17.25)!,
            GeoPoint(latitude: 49.599, longitude: 17.25)!,
            GeoPoint(latitude: 49.600, longitude: 17.25)!
        ]
        let gap = RawExternalTrafficObservation(providerID: "test",
            coordinates: [GeoPoint(latitude: 49.595, longitude: 17.25)!], severity: .heavy,
            isMeasured: false, updatedAt: now, incidentTitle: "Gap")
        let measured = RawExternalTrafficObservation(providerID: "test",
            coordinates: [second[1], second[2]], bearingDegrees: 0, severity: .normal, updatedAt: now)
        let match = TrafficSegmentMatcher.match(observations: [gap, measured], ontoLegs: [first, second], now: now)
        XCTAssertTrue(match.incidents.isEmpty)
        let segment = try XCTUnwrap(match.segments.first)
        XCTAssertEqual(segment.severity, .normal)
        XCTAssertEqual(segment.startOffsetMeters,
                       TrafficRouteSlicer.polylineLength(first) + second[0].distance(to: second[1]), accuracy: 1)
        XCTAssertTrue(DrivingRoutePaint.make(legs: [first, second], segments: match.segments).allSatisfy { $0.congestion.isEmpty })
    }

    func testStaleTrafficObservationsAreDropped() {
        let polyline = sampleNorthboundRoute()
        let now = Date()
        let staleObs = RawExternalTrafficObservation(
            providerID: "test",
            coordinates: [polyline[1], polyline[2]],
            bearingDegrees: 0,
            severity: .heavy,
            confidence: 0.95,
            updatedAt: now.addingTimeInterval(-600),
            maxAgeSeconds: 300
        )
        let matched = TrafficSegmentMatcher.match(observations: [staleObs], onto: polyline, now: now)
        XCTAssertTrue(matched.segments.isEmpty)
    }

    func testOppositeDirectionTrafficIsRejected() {
        let polyline = sampleNorthboundRoute() // bearing ~0° (north)
        let now = Date()
        let oppositeObs = RawExternalTrafficObservation(
            providerID: "test",
            coordinates: [polyline[2], polyline[1]], // southbound ~180°
            bearingDegrees: 180,
            severity: .severe,
            confidence: 0.95,
            updatedAt: now
        )
        let matched = TrafficSegmentMatcher.match(observations: [oppositeObs], onto: polyline, now: now)
        XCTAssertTrue(matched.segments.isEmpty, "Opposite-direction traffic must never match active route")
    }

    func testParallelRoadTrafficIsRejected() {
        let polyline = sampleNorthboundRoute()
        let now = Date()
        // Parallel road ~60m east (~0.00083 deg longitude at 49.59°N)
        let parallelCoords = [
            GeoPoint(latitude: 49.5920, longitude: 17.25085)!,
            GeoPoint(latitude: 49.5940, longitude: 17.25085)!
        ]
        let parallelObs = RawExternalTrafficObservation(
            providerID: "test",
            coordinates: parallelCoords,
            bearingDegrees: 0,
            severity: .heavy,
            confidence: 0.95,
            updatedAt: now
        )
        let matched = TrafficSegmentMatcher.match(observations: [parallelObs], onto: polyline, now: now)
        XCTAssertTrue(matched.segments.isEmpty, "Parallel road traffic outside lateral tolerance must be rejected")
    }

    func testGradeSeparatedBridgeTunnelMismatchIsRejected() {
        let polyline = sampleNorthboundRoute()
        let now = Date()
        let tunnelObs = RawExternalTrafficObservation(
            providerID: "test",
            coordinates: [polyline[1], polyline[2]],
            bearingDegrees: 0,
            severity: .heavy,
            confidence: 0.95,
            updatedAt: now,
            structureHint: .tunnel
        )
        let matched = TrafficSegmentMatcher.match(
            observations: [tunnelObs],
            onto: polyline,
            routeStructureAtOffset: { _ in .bridge },
            now: now
        )
        XCTAssertTrue(matched.segments.isEmpty)
    }

    func testMatchedSameDirectionTrafficAndRoadClosureSucceed() {
        let polyline = sampleNorthboundRoute()
        let now = Date()
        let sameDirJam = RawExternalTrafficObservation(
            providerID: "tomtom-user-key",
            regionCode: "CZ",
            coordinates: [polyline[1], polyline[2]],
            bearingDegrees: 0,
            currentSpeedMetersPerSecond: 4.0,
            freeFlowSpeedMetersPerSecond: 13.9,
            severity: .heavy,
            confidence: 0.92,
            delaySeconds: 180,
            updatedAt: now
        )
        let closure = RawExternalTrafficObservation(
            providerID: "autobahn-de-open",
            regionCode: "DE",
            coordinates: [polyline[3]],
            severity: .closed,
            isClosure: true,
            confidence: 0.90,
            updatedAt: now,
            incidentTitle: "Road closed"
        )
        let matched = TrafficSegmentMatcher.match(observations: [sameDirJam, closure], onto: polyline, now: now)
        XCTAssertEqual(matched.segments.map(\.severity), [.heavy])
        XCTAssertEqual(matched.incidents.map(\.severity), [.closed])
    }

    func testCrossBorderRouteDetectsBothCountriesAndInvalidatesOnRouteChange() async {
        // Cross-border route from Prague (CZ) to Dresden (DE)
        let crossBorder = [
            GeoPoint(latitude: 50.0755, longitude: 14.4378)!,
            GeoPoint(latitude: 50.6607, longitude: 14.0323)!,
            GeoPoint(latitude: 51.0504, longitude: 13.7373)!
        ]
        let countries = GlobalRegionEngine.traversedCountries(along: crossBorder)
        XCTAssertTrue(countries.contains("CZ"))
        XCTAssertTrue(countries.contains("DE"))

        let coordinator = GlobalTrafficCoordinator(adapters: [])
        let routeA = makeRoute(polyline: crossBorder)
        let routeB = makeRoute(polyline: sampleNorthboundRoute())
        let snapA = await coordinator.traffic(for: routeA, mode: .driving)
        let snapB = await coordinator.traffic(for: routeB, mode: .driving)
        XCTAssertEqual(snapA?.routeID, routeA.id)
        XCTAssertEqual(snapB?.routeID, routeB.id)
        XCTAssertNotEqual(snapA?.routeID, snapB?.routeID)
    }

    // MARK: - Pixel-Level Translucent Corridor Verification (V6.3 B1 Solid Route Hotfix)

    func testTranslucentTrafficCorridorRendererHasContinuousTranslucentBlueFillAndOpaqueOuterBorder() throws {
        let coords = [
            CLLocationCoordinate2D(latitude: 49.5900, longitude: 17.2500),
            CLLocationCoordinate2D(latitude: 49.5920, longitude: 17.2500)
        ]
        let polyline = MKPolyline(coordinates: coords, count: coords.count)
        let renderer = TranslucentTrafficCorridorRenderer(
            polyline: polyline,
            outerColor: RouteStyleSpec.drivingCasingBlue,
            innerFillColor: RouteStyleSpec.drivingTranslucentFallbackBlue,
            outerWidth: 14.0,
            innerFillWidth: 8.5
        )

        // Render straight horizontal test stroke into a deterministic 60x60 RGBA bitmap
        let size = CGSize(width: 60, height: 60)
        let width = Int(size.width)
        let height = Int(size.height)
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return XCTFail("Unable to create CGContext")
        }

        let horizontalPath = CGMutablePath()
        horizontalPath.move(to: CGPoint(x: 5, y: 30))
        horizontalPath.addLine(to: CGPoint(x: 55, y: 30))
        renderer.path = horizontalPath
        renderer.draw(.world, zoomScale: 1.0, in: ctx)

        func alphaAt(x: Int, y: Int) -> UInt8 {
            pixels[(y * width + x) * 4 + 3]
        }

        // Center of the route (y = 30) MUST have continuous translucent blue fill (never hollow alpha == 0).
        let centerAlpha = alphaAt(x: 30, y: 30)
        XCTAssertGreaterThan(centerAlpha, 120, "Translucent fallback center must have visible blue fill")
        XCTAssertLessThan(centerAlpha, 220, "Translucent fallback center must remain semi-translucent")
        // Outer border at y = 24 and y = 36 MUST remain crisp and opaque.
        XCTAssertGreaterThan(alphaAt(x: 30, y: 24), 180, "Top corridor border must be visible")
        XCTAssertGreaterThan(alphaAt(x: 30, y: 36), 180, "Bottom corridor border must be visible")
    }

    // MARK: - Full-Width Traffic, Solid Walking Route, F-014, F-015, F-016

    func testWalkingRouteIsContinuousSolid() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V62OverlayDelegate(manager: manager)
        map.delegate = delegate

        let polyline = sampleNorthboundRoute()
        let content = RouteMapContent(
            paths: [
                .init(id: UUID(), geometry: [polyline], style: .selected),
                .init(id: UUID(), geometry: [polyline], style: .walking),
                .init(id: UUID(), geometry: [Array(polyline.prefix(2))], style: .traveled)
            ],
            markers: []
        )
        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple, trafficState: .segmentedActive)

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        // Verify every walking polyline renderer has ZERO dash pattern (continuous solid line!)
        for overlay in map.overlays {
            if let polyRenderer = manager.renderer(for: overlay) as? MKPolylineRenderer {
                if polyRenderer.strokeColor == RouteStyleSpec.walkingCyan {
                    XCTAssertNil(polyRenderer.lineDashPattern, "Walking route must be continuous solid with zero dashes")
                }
            }
        }
    }

    func testDuplicateOverlayIDsAreDeduplicatedWithoutCrashing() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V62OverlayDelegate(manager: manager)
        map.delegate = delegate

        let duplicateID = UUID()
        let polyline = sampleNorthboundRoute()
        let content = RouteMapContent(
            paths: [
                .init(id: duplicateID, geometry: [polyline], style: .alternative),
                .init(id: duplicateID, geometry: [polyline], style: .selected)
            ],
            markers: []
        )
        manager.update(on: map, content: content)
        XCTAssertEqual(manager.diagnostics.duplicateIDConflicts, 1)
        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.renderState, "rendered")
    }

    func testOverlaySyncRepairsMissingOverlaysAndAnnotationsAfterBasemapChange() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V62OverlayDelegate(manager: manager)
        map.delegate = delegate

        let polyline = sampleNorthboundRoute()
        let content = RouteMapContent(
            paths: [.init(id: UUID(), geometry: [polyline], style: .selected)],
            markers: [RouteMapMarker(point: polyline[0], title: "Start", kind: .start)]
        )
        manager.update(on: map, content: content, mapStyle: .standard)
        XCTAssertEqual(map.overlays.count, 2)

        // Simulate MapKit dropping overlays & annotations during basemap / background transition
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations)
        manager.verifySynchronization(on: map)
        XCTAssertEqual(map.overlays.count, 2)
        XCTAssertGreaterThanOrEqual(manager.diagnostics.desyncRepairs, 1)
    }

    func testEquivalentTrafficSnapshotWithNewTimestampDoesNotTriggerVisualChange() {
        let routeID = UUID()
        let t1 = Date(timeIntervalSince1970: 1_000)
        let t2 = Date(timeIntervalSince1970: 1_090)
        let seg1 = TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 300, severity: .heavy, timestamp: t1, providerID: "tomtom-user-key")
        let seg2 = TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 300, severity: .heavy, timestamp: t2, providerID: "tomtom-user-key")

        let snap1 = RouteTrafficSnapshot(routeID: routeID, segments: [seg1], incidents: [], totalDelaySeconds: 120,
                                         coverage: .full, source: .structuredFeed, timestamp: t1, advisories: [], providerID: "tomtom-user-key")
        let snap2 = RouteTrafficSnapshot(routeID: routeID, segments: [seg2], incidents: [], totalDelaySeconds: 120,
                                         coverage: .full, source: .structuredFeed, timestamp: t2, advisories: [], providerID: "tomtom-user-key")

        XCTAssertNotEqual(snap1, snap2) // raw timestamps differ
        XCTAssertTrue(snap1.hasEquivalentVisualContent(to: snap2), "F-016: Identical traffic with newer timestamp must be visually equivalent")
    }

    // MARK: - ETA Bubble Unique Placement & Collision Solver (F-022)

    func testETABubblesChooseUniqueDivergentSectionsAndAvoidScreenCollisions() {
        let routeA = [
            GeoPoint(latitude: 49.590, longitude: 17.250)!,
            GeoPoint(latitude: 49.595, longitude: 17.250)!,
            GeoPoint(latitude: 49.600, longitude: 17.250)!
        ]
        let routeB = [
            GeoPoint(latitude: 49.590, longitude: 17.250)!,
            GeoPoint(latitude: 49.595, longitude: 17.265)!, // diverges east
            GeoPoint(latitude: 49.600, longitude: 17.250)!
        ]
        let anchorsA = ETABubbleLayout.rankedUniqueAnchors(for: routeA, against: [routeB])
        let anchorsB = ETABubbleLayout.rankedUniqueAnchors(for: routeB, against: [routeA])
        XCTAssertFalse(anchorsA.isEmpty)
        XCTAssertFalse(anchorsB.isEmpty)
        XCTAssertGreaterThan(anchorsA[0].distance(to: anchorsB[0]), 400)

        let idA = UUID()
        let idB = UUID()
        // Simulate tight screen where two bubbles collide at their first candidate -> solver shifts or prioritizes selected
        let bubbles: [ETABubbleLayout.CandidateBubble] = [
            .init(routeID: idA, isSelected: true, candidateAnchors: [routeA[1]], estimatedSize: CGSize(width: 80, height: 34)),
            .init(routeID: idB, isSelected: false, candidateAnchors: [routeA[1], routeB[1]], estimatedSize: CGSize(width: 80, height: 34))
        ]
        let placements = ETABubbleLayout.resolveCollisions(
            bubbles: bubbles,
            mapSize: CGSize(width: 390, height: 844),
            topInset: 90,
            bottomInset: 220
        ) { pt in
            CGPoint(x: pt.longitude > 17.255 ? 280 : 150, y: 400)
        }
        XCTAssertEqual(placements.count, 2)
        XCTAssertEqual(placements.first { $0.routeID == idB }?.anchor, routeB[1])
    }
}

private actor OnceMeasuredTrafficAdapter: RegionalTrafficAdapter {
    nonisolated let providerID = "once-measured"
    nonisolated let displayName = "Once measured"
    nonisolated let requiresUserKey = false
    private let now: Date
    private var hasReturned = false

    init(now: Date) { self.now = now }
    nonisolated func supports(countries: [String]) -> Bool { true }

    func fetchObservations(for legs: [[GeoPoint]], countries: [String]) async throws -> [RawExternalTrafficObservation] {
        guard !hasReturned, let polyline = legs.first, polyline.count > 2 else { return [] }
        hasReturned = true
        return [RawExternalTrafficObservation(providerID: providerID, coordinates: [polyline[1], polyline[2]],
                                               bearingDegrees: 0, severity: .heavy, updatedAt: now, maxAgeSeconds: 30)]
    }
}

private struct MeasuredTrafficAdapter: RegionalTrafficAdapter {
    let providerID = "measured-test"
    let displayName = "Measured test"
    let requiresUserKey = false

    func supports(countries: [String]) -> Bool { true }

    func fetchObservations(for legs: [[GeoPoint]], countries: [String]) async throws -> [RawExternalTrafficObservation] {
        guard let polyline = legs.first, polyline.count > 2 else { return [] }
        return [
            RawExternalTrafficObservation(providerID: providerID, coordinates: [polyline[1], polyline[2]],
                                          bearingDegrees: 0, severity: .heavy, confidence: 1, updatedAt: Date())
        ]
    }
}

@MainActor
private final class V62OverlayDelegate: NSObject, MKMapViewDelegate {
    let manager: RouteOverlayManager
    init(manager: RouteOverlayManager) { self.manager = manager }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        manager.renderer(for: overlay) ?? MKOverlayRenderer(overlay: overlay)
    }
}
