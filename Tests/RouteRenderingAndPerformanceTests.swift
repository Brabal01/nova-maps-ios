import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class RouteRenderingAndPerformanceTests: XCTestCase {
    private final class SpyMapDelegate: NSObject, MKMapViewDelegate {
        let manager: RouteOverlayManager
        var returnedRenderers: [MKOverlayRenderer] = []

        init(manager: RouteOverlayManager) {
            self.manager = manager
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
            if let renderer = manager.renderer(for: overlay) {
                returnedRenderers.append(renderer)
                return renderer
            }
            let fallback = MKOverlayRenderer(overlay: overlay)
            returnedRenderers.append(fallback)
            return fallback
        }
    }

    private func sampleSegment(latOffset: Double = 0, count: Int = 6) -> [GeoPoint] {
        (0..<count).compactMap { index in
            GeoPoint(latitude: 49.594 + latOffset + Double(index) * 0.001,
                     longitude: 17.251 + Double(index) * 0.0012)
        }
    }

    /// P0 Regression Test: Verifies that RouteOverlayManager registers overlay metadata BEFORE calling
    /// `MKMapView.addOverlays`, so synchronous `mapView(_:rendererFor:)` callbacks ALWAYS receive a valid
    /// `MKPolylineRenderer` with non-zero width (never an empty base `MKOverlayRenderer`).
    func testRendererLookupSucceedsSynchronouslyDuringAddOverlays() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        let delegate = SpyMapDelegate(manager: manager)
        map.delegate = delegate

        let styles: [RouteMapContent.Path.Style] = [
            .alternative,
            .selected,
            .walking,
            .cycling,
            .transit(hexColor: "175E81"),
            .traveled
        ]

        var content = RouteMapContent()
        for (idx, style) in styles.enumerated() {
            content.paths.append(.init(id: UUID(), geometry: [sampleSegment(latOffset: Double(idx) * 0.002)], style: style))
        }

        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple, reason: "test-initial")

        // Force renderer lookup for every overlay on the map (simulating both synchronous & deferred MapKit requests).
        XCTAssertEqual(map.overlays.count, manager.diagnostics.registeredOverlayCount)
        XCTAssertGreaterThan(map.overlays.count, 0)
        for overlay in map.overlays {
            let renderer = map.renderer(for: overlay) ?? delegate.mapView(map, rendererFor: overlay)
            guard let polylineRenderer = renderer as? MKPolylineRenderer else {
                return XCTFail("Expected MKPolylineRenderer for route overlay, got \(type(of: renderer))")
            }
            XCTAssertGreaterThanOrEqual(polylineRenderer.lineWidth, 5.0)
            XCTAssertNotNil(polylineRenderer.strokeColor)
        }

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.renderState, "rendered")
        XCTAssertEqual(manager.diagnostics.activeOverlayCount, map.overlays.count)
        XCTAssertTrue(manager.overlayAccessibilitySummary.hasPrefix("visible:"))
    }

    func testDesyncDetectionAndRepairRestoresMissingOverlays() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        let delegate = SpyMapDelegate(manager: manager)
        map.delegate = delegate

        let routeID = UUID()
        let content = RouteMapContent(paths: [
            .init(id: routeID, geometry: [sampleSegment()], style: .selected)
        ])
        manager.update(on: map, content: content, mapStyle: .standard, provider: .valhalla)
        let expectedCount = map.overlays.count
        XCTAssertEqual(expectedCount, 2) // casing + fill

        // Simulate MKMapView losing overlays after backgrounding or style reconfiguration.
        map.removeOverlays(map.overlays)
        XCTAssertEqual(map.overlays.count, 0)

        manager.verifySynchronization(on: map)
        XCTAssertEqual(map.overlays.count, expectedCount)
        XCTAssertEqual(manager.diagnostics.desyncRepairs, 1)
        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.renderState, "rendered")
    }

    func testZOrderingPlacesAlternativesBelowSelectedBelowTraveled() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        let delegate = SpyMapDelegate(manager: manager)
        map.delegate = delegate

        let altID = UUID()
        let selectedID = UUID()
        let traveledID = UUID()

        // Pass paths intentionally out of order (traveled first, alternative last).
        let content = RouteMapContent(paths: [
            .init(id: traveledID, geometry: [sampleSegment(count: 3)], style: .traveled),
            .init(id: selectedID, geometry: [sampleSegment(count: 6)], style: .selected),
            .init(id: altID, geometry: [sampleSegment(latOffset: 0.005, count: 6)], style: .alternative)
        ])
        manager.update(on: map, content: content, mapStyle: .hybrid, provider: .apple)

        // Expected overlay order: [alt casing, alt fill, selected casing, selected fill, traveled]
        XCTAssertEqual(map.overlays.count, 5)
        let widths = map.overlays.compactMap { (manager.renderer(for: $0) as? MKPolylineRenderer)?.lineWidth }
        XCTAssertEqual(widths.count, 5)
        // Alternative fill (6.0) sits below selected fill (8.5), which sits below full-width traveled (8.5).
        XCTAssertEqual(widths[1], RouteStyleSpec.alternativeFillWidth, accuracy: 0.1)
        XCTAssertEqual(widths[3], RouteStyleSpec.drivingFillWidth, accuracy: 0.1)
        XCTAssertEqual(widths[4], RouteStyleSpec.drivingFillWidth, accuracy: 0.1)
    }

    func testInvalidGeometrySegmentsAreRejectedSafelyWithoutFabricatingLines() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        let delegate = SpyMapDelegate(manager: manager)
        map.delegate = delegate

        let p = GeoPoint(latitude: 49.594, longitude: 17.251)!
        let content = RouteMapContent(paths: [
            .init(id: UUID(), geometry: [[p], [p, p]], style: .selected)
        ])
        manager.update(on: map, content: content, mapStyle: .standard, provider: .osrm)

        XCTAssertEqual(map.overlays.count, 0)
        XCTAssertEqual(manager.diagnostics.invalidGeometrySegments, 2)
        XCTAssertEqual(manager.diagnostics.renderState, "empty-geometry")
    }

    func testPerformanceRouteGeometryMatchingAndOverlayUpdates() {
        let geometry = (0..<180).compactMap { i in
            GeoPoint(latitude: 49.580 + Double(i) * 0.0004, longitude: 17.240 + Double(i) * 0.0005)
        }
        let step = RouteManeuver(instruction: "Continue straight", notice: nil, distance: 8_000, geometry: geometry)
        let option = LegOption(name: "Perf Route", distance: 8_000, duration: 480, geometry: geometry,
                               steps: [step], notices: [], tolls: .absent, highways: .absent)
        let now = Date()
        let leg = RouteLeg(index: 0, option: option, departure: now, arrival: now.addingTimeInterval(480))
        let alternative = RouteAlternative(legs: [leg])
        guard let index = RouteGeometryIndex(alternative) else {
            return XCTFail("Failed to build RouteGeometryIndex")
        }

        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        let delegate = SpyMapDelegate(manager: manager)
        map.delegate = delegate
        let routeID = UUID()
        let traveledID = UUID()
        let profile = NavigationProfile(mode: .driving)

        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()]) {
            var previous: NavigationMatch?
            for tick in 0..<120 {
                let samplePoint = geometry[min(geometry.count - 1, tick)]
                let raw = NavigationFix(point: samplePoint, time: now.addingTimeInterval(Double(tick)),
                                        accuracy: 6, speed: 13.8, course: 42, simulated: true)
                let fix = FilteredNavigationFix(raw: raw, point: samplePoint, speed: 13.8, course: 42, isStationary: false)
                previous = index.match(fix, leg: 0, previous: previous, elapsed: 1.0, profile: profile)
                if tick % 10 == 0 {
                    let traveled = Array(geometry.prefix(max(2, tick + 1)))
                    let content = RouteMapContent(paths: [
                        .init(id: routeID, geometry: [geometry], style: .selected),
                        .init(id: traveledID, geometry: [traveled], style: .traveled)
                    ])
                    manager.update(on: map, content: content, mapStyle: .standard, provider: .apple)
                }
            }
        }
        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
    }
}
