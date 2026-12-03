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
        let slices = TrafficRouteSlicer.slice(
            polyline: polyline,
            segments: [
                TrafficSegment(startOffsetMeters: 150, endOffsetMeters: 350, severity: .moderate),
                TrafficSegment(startOffsetMeters: 350, endOffsetMeters: 550, severity: .heavy),
                TrafficSegment(startOffsetMeters: 550, endOffsetMeters: 680, severity: .severe)
            ]
        )

        var content = RouteMapContent()
        content.paths.append(.init(id: UUID(), geometry: [polyline], style: .alternative))
        content.paths.append(.init(id: UUID(), geometry: [polyline], style: .selected))
        for slice in slices {
            content.paths.append(.init(id: slice.id, geometry: [slice.points], style: .trafficSegment(slice.severity)))
        }
        content.paths.append(.init(id: UUID(), geometry: [Array(polyline.prefix(2))], style: .traveled))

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
        XCTAssertGreaterThanOrEqual(map.overlays.count, 6)

        // Verify deterministic zRank ordering: alternative < selected < trafficSegment < traveled
        XCTAssertLessThan(RouteMapContent.Path.Style.alternative.zRank, RouteMapContent.Path.Style.selected.zRank)
        XCTAssertLessThan(RouteMapContent.Path.Style.selected.zRank, RouteMapContent.Path.Style.trafficSegment(.heavy).zRank)
        XCTAssertLessThan(RouteMapContent.Path.Style.trafficSegment(.heavy).zRank, RouteMapContent.Path.Style.traveled.zRank)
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
        XCTAssertEqual(manager.diagnostics.activeOverlayCount, 1) // single HollowRouteCorridorRenderer (zero opaque casing underneath)
        XCTAssertEqual(manager.diagnostics.trafficRenderState, TrafficRenderState.appleCorridorFallback.rawValue)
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
