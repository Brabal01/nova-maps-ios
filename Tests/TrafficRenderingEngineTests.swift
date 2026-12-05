import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class TrafficRenderingEngineTests: XCTestCase {
    private func sampleRoutePolyline() -> [GeoPoint] {
        [
            GeoPoint(latitude: 49.5900, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5920, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5940, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5960, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5980, longitude: 17.2500)!
        ]
    }

    func testTrafficRouteSlicerResolvesOverlapsByHighestSeverity() {
        let polyline = sampleRoutePolyline()
        let total = TrafficRouteSlicer.polylineLength(polyline)
        XCTAssertGreaterThan(total, 800)

        let segments: [TrafficSegment] = [
            TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 500, severity: .moderate),
            TrafficSegment(startOffsetMeters: 250, endOffsetMeters: 400, severity: .heavy),
            TrafficSegment(startOffsetMeters: 300, endOffsetMeters: 360, severity: .severe)
        ]

        let slices = TrafficRouteSlicer.slice(polyline: polyline, segments: segments, traveledMeters: 0)
        XCTAssertEqual(slices.map(\.severity), [.moderate, .heavy, .severe, .heavy, .moderate])
        for slice in slices {
            XCTAssertGreaterThanOrEqual(slice.points.count, 2)
        }
    }

    func testTrafficRouteSlicerClipsBehindTraveledOffset() {
        let polyline = sampleRoutePolyline()
        let segments: [TrafficSegment] = [
            TrafficSegment(startOffsetMeters: 50, endOffsetMeters: 200, severity: .moderate),
            TrafficSegment(startOffsetMeters: 300, endOffsetMeters: 600, severity: .heavy)
        ]

        let slices = TrafficRouteSlicer.slice(polyline: polyline, segments: segments, traveledMeters: 350)
        XCTAssertEqual(slices.count, 1)
        XCTAssertEqual(slices.first?.severity, .heavy)
        let slicedLength = TrafficRouteSlicer.polylineLength(slices[0].points)
        XCTAssertEqual(slicedLength, 250, accuracy: 5)
    }

    func testRouteOverlayManagerRegistersTrafficSegmentsBeforeAddOverlaysWithZeroMissingRenderers() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = ImmediateOverlayDelegate(manager: manager)
        map.delegate = delegate

        let polyline = sampleRoutePolyline()
        let segments = [
            TrafficSegment(startOffsetMeters: 150, endOffsetMeters: 350, severity: .moderate),
            TrafficSegment(startOffsetMeters: 350, endOffsetMeters: 550, severity: .heavy),
            TrafficSegment(startOffsetMeters: 550, endOffsetMeters: 680, severity: .severe)
        ]

        var content = RouteMapContent()
        let routeID = UUID()
        content.paths.append(.init(id: UUID(), geometry: [polyline], style: .alternative))
        content.paths.append(.init(id: routeID, geometry: [polyline], style: .driving))
        content.drivingPaint[routeID] = DrivingRoutePaint.make(legs: [polyline], segments: segments)

        manager.update(
            on: map,
            content: content,
            mapStyle: .standard,
            provider: .apple,
            trafficState: .segmentedActive,
            trafficSource: .structuredFeed
        )

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.trafficSegmentCount, 3)
        XCTAssertEqual(manager.diagnostics.trafficRenderState, TrafficRenderState.segmentedActive.rawValue)
        XCTAssertEqual(manager.diagnostics.renderState, "rendered")
        XCTAssertEqual(map.overlays.count, 4) // alternative casing+fill, driving casing+fill
        let route = try? XCTUnwrap(map.overlays.last)
        XCTAssertTrue(route.flatMap { map.renderer(for: $0) } is MKPolylineRenderer)

        let overlays = map.overlays.map { ObjectIdentifier($0 as AnyObject) }
        content.drivingPaint[routeID] = DrivingRoutePaint.make(legs: [polyline], segments: segments,
                                                              traveledMeters: 220)
        manager.update(on: map, content: content, trafficState: .segmentedActive, trafficSource: .structuredFeed)
        XCTAssertEqual(map.overlays.map { ObjectIdentifier($0 as AnyObject) }, overlays)
    }

    func testNativeDrivingStyleKeepsCasingAndFillWidthsAcrossMapStyles() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = ImmediateOverlayDelegate(manager: manager)
        map.delegate = delegate

        let leg = sampleRoutePolyline()
        let content = RouteMapContent(
            paths: [.init(id: UUID(), geometry: [leg], style: .driving)],
            markers: []
        )

        for style in [MapStyle.standard, .satellite, .hybrid] {
            manager.update(on: map, content: content, mapStyle: style, provider: .apple,
                           trafficState: .segmentedActive, trafficSource: .structuredFeed)
            let renderers = withExtendedLifetime(delegate) {
                map.overlays.compactMap { map.renderer(for: $0) as? MKPolylineRenderer }
            }
            XCTAssertEqual(renderers.count, 2)
            XCTAssertEqual(Set(renderers.map(\.lineWidth)),
                           [RouteStyleSpec.drivingCasingWidth, RouteStyleSpec.drivingFillWidth])
            XCTAssertTrue(renderers.allSatisfy { $0.lineCap == .round && $0.lineJoin == .round })
            // Traffic bands are intentionally suppressed in build 21; the solid blue fill always exists.
            XCTAssertTrue(renderers.contains { $0.strokeColor == RouteStyleSpec.drivingBlue })
        }
    }

    func testStructuredPaintAndNativeMapTrafficAreIndependent() {
        let snapshot = RouteTrafficSnapshot(
            routeID: UUID(), segments: [TrafficSegment(startOffsetMeters: 5, endOffsetMeters: 50, severity: .heavy)],
            incidents: [], totalDelaySeconds: nil, coverage: .partial, source: .structuredFeed,
            timestamp: Date(), advisories: [], providerDisplayName: "© TomTom"
        )
        let structured = TrafficRenderState.resolve(integrated: true, appleFallback: true,
                                                   provider: .osrm, snapshot: snapshot)
        XCTAssertEqual(structured, .segmentedActive)
        XCTAssertFalse(structured.showsNativeTraffic(surrounding: false))
        XCTAssertTrue(structured.showsNativeTraffic(surrounding: true))
        XCTAssertEqual(snapshot.attribution(showSegments: true, showIncidents: false, showDelay: false), "© TomTom")
        XCTAssertNil(snapshot.attribution(showSegments: false, showIncidents: false, showDelay: false))
        let fallback = TrafficRenderState.resolve(integrated: true, appleFallback: true, provider: .apple, snapshot: nil)
        XCTAssertTrue(fallback.showsNativeTraffic(surrounding: false))
    }

    func testSelectedTrafficCorridorFallbackRendersCleanly() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = ImmediateOverlayDelegate(manager: manager)
        map.delegate = delegate

        let content = RouteMapContent(
            paths: [.init(id: UUID(), geometry: [sampleRoutePolyline()], style: .selectedTrafficCorridor)],
            markers: []
        )
        manager.update(
            on: map,
            content: content,
            mapStyle: .standard,
            provider: .apple,
            trafficState: .appleCorridorFallback,
            trafficSource: .appleNativeMapLayer
        )

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.activeOverlayCount, 2) // native casing + translucent fill
        XCTAssertEqual(manager.diagnostics.trafficRenderState, TrafficRenderState.appleCorridorFallback.rawValue)
        for overlay in map.overlays {
            XCTAssertTrue(map.renderer(for: overlay) is MKPolylineRenderer)
        }
    }

    func testTrafficSettingsRemainIndependentAndResetToDefaults() {
        let suiteName = "cz.novamaps.tests.traffic.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = MapSettings(defaults: defaults)
        XCTAssertFalse(settings.traffic)
        XCTAssertTrue(settings.integrateTrafficIntoRoute)

        settings.traffic = false
        settings.integrateTrafficIntoRoute = true
        settings.searchProvider = .photonOSM
        settings.lowDataMode = true

        XCTAssertFalse(settings.traffic)
        XCTAssertTrue(settings.integrateTrafficIntoRoute)

        settings.resetToDefaults()
        XCTAssertFalse(settings.traffic)
        XCTAssertTrue(settings.integrateTrafficIntoRoute)
        XCTAssertEqual(settings.searchProvider, .automaticHybrid)
        XCTAssertEqual(settings.poiProvider, .automaticHybrid)
        XCTAssertFalse(settings.lowDataMode)
    }
}

@MainActor
private final class ImmediateOverlayDelegate: NSObject, MKMapViewDelegate {
    let manager: RouteOverlayManager
    init(manager: RouteOverlayManager) { self.manager = manager }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        manager.renderer(for: overlay) ?? MKOverlayRenderer(overlay: overlay)
    }
}
