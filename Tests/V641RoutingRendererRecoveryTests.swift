import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

/// V6.4.1 Checkpoint 1 — the production "select a place → Directions → route renders" path after the
/// custom driving renderer was removed. Every route overlay in these tests goes through
/// `RouteOverlayManager.update` and MapKit's own `MKPolylineRenderer`.
@MainActor
final class V641RoutingRendererRecoveryTests: XCTestCase {

    /// `MKMapView.delegate` is weak; tests must retain the delegate for renderer callbacks.
    private var delegates: [ObjectIdentifier: MKMapViewDelegate] = [:]

    private func makeMap(_ manager: RouteOverlayManager) -> MKMapView {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V641OverlayDelegate(manager: manager)
        delegates[ObjectIdentifier(map)] = delegate
        map.delegate = delegate
        return map
    }

    private func twoLegRoute() -> RouteMapContent.Path {
        let first = (0..<12).map { index in
            GeoPoint(latitude: 49.587 + Double(index) * 0.0006,
                     longitude: 17.251 + Double(index) * 0.0009)!
        }
        let second = (0..<10).map { index in
            GeoPoint(latitude: 49.5942 + Double(index) * 0.0005,
                     longitude: 17.2618 + Double(index) * 0.0004)!
        }
        return .init(id: UUID(), geometry: [first, second], style: .driving)
    }

    func testDrivingRouteWithTwoLegsCreatesOneCasingAndOneFillPerLeg() {
        let manager = RouteOverlayManager()
        let map = makeMap(manager)
        let path = twoLegRoute()

        manager.update(on: map, content: RouteMapContent(paths: [path], markers: []),
                       mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)

        XCTAssertEqual(map.overlays.count, 4)
        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.renderersCreated, 4)
        XCTAssertEqual(manager.diagnostics.renderState, "rendered")
        let renderers = map.overlays.compactMap { map.renderer(for: $0) as? MKPolylineRenderer }
        XCTAssertEqual(renderers.count, 4)
        XCTAssertEqual(renderers.filter { $0.lineWidth == RouteStyleSpec.drivingCasingWidth }.count, 2)
        XCTAssertEqual(renderers.filter { $0.lineWidth == RouteStyleSpec.drivingFillWidth }.count, 2)
        XCTAssertTrue(renderers.allSatisfy { $0.strokeColor != nil && $0.alpha > 0 })
    }

    func testRepeatedRouteReplacementKeepsOverlayIdentityPerGenerationAndBoundedCount() {
        let manager = RouteOverlayManager()
        let map = makeMap(manager)

        var previousIdentities: [ObjectIdentifier] = []
        for iteration in 0..<5 {
            let path = twoLegRoute()
            manager.update(on: map, content: RouteMapContent(paths: [path], markers: []),
                           mapStyle: .standard, provider: .apple, reason: "iteration-\(iteration)")
            XCTAssertEqual(map.overlays.count, 4)
            let identities = map.overlays.map { ObjectIdentifier($0 as AnyObject) }
            XCTAssertNotEqual(identities, previousIdentities, "a new route must replace the old overlays")
            previousIdentities = identities
            XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        }

        // Clearing the route removes every overlay instead of leaving stale geometry behind.
        manager.update(on: map, content: RouteMapContent(), mapStyle: .standard, reason: "cleared")
        XCTAssertEqual(map.overlays.count, 0)
        XCTAssertEqual(manager.diagnostics.renderState, "idle")
    }

    func testWorldScaleAndDegenerateGeometryDoNotCreateCustomRenderers() {
        let manager = RouteOverlayManager()
        let map = makeMap(manager)

        let worldSpanning = [
            GeoPoint(latitude: -78, longitude: -170)!,
            GeoPoint(latitude: 12, longitude: -80)!,
            GeoPoint(latitude: 49.59, longitude: 17.25)!,
            GeoPoint(latitude: 62, longitude: 120)!
        ]
        let invalid = [GeoPoint(latitude: 49.59, longitude: 17.25)!]
        let content = RouteMapContent(
            paths: [
                .init(id: UUID(), geometry: [worldSpanning], style: .driving),
                .init(id: UUID(), geometry: [invalid], style: .driving),
                .init(id: UUID(), geometry: [], style: .driving)
            ],
            markers: []
        )
        manager.update(on: map, content: content, mapStyle: .satellite, provider: .apple)

        XCTAssertGreaterThanOrEqual(manager.diagnostics.invalidGeometrySegments, 1)
        XCTAssertEqual(map.overlays.count, 2) // only the valid world-spanning leg survives
        for overlay in map.overlays {
            let renderer = map.renderer(for: overlay)
            XCTAssertTrue(renderer is MKPolylineRenderer)
            let rendererOverlay = renderer.map { ObjectIdentifier($0.overlay as AnyObject) }
            XCTAssertEqual(rendererOverlay, ObjectIdentifier(overlay as AnyObject))
        }
    }

    func testDrivingAndWalkingStylesCoexistWithoutRendererConfusion() {
        let manager = RouteOverlayManager()
        let map = makeMap(manager)
        let leg = twoLegRoute().geometry[0]

        let content = RouteMapContent(
            paths: [
                .init(id: UUID(), geometry: [leg], style: .driving),
                .init(id: UUID(), geometry: [leg], style: .walking),
                .init(id: UUID(), geometry: [leg], style: .alternative)
            ],
            markers: []
        )
        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple)

        XCTAssertEqual(map.overlays.count, 6)
        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        let renderers = map.overlays.compactMap { map.renderer(for: $0) as? MKPolylineRenderer }
        XCTAssertEqual(renderers.count, 6)
        XCTAssertTrue(renderers.contains { $0.strokeColor == RouteStyleSpec.walkingCyan })
        XCTAssertTrue(renderers.contains { $0.strokeColor == RouteStyleSpec.drivingBlue })
    }

    func testNativeDrivingRendererIsNotAnOverlayPathSubclassThatTouchesCustomDrawing() {
        // Guard against reintroducing a custom `draw(_:zoomScale:in:)` renderer on the driving path.
        let manager = RouteOverlayManager()
        let map = makeMap(manager)
        manager.update(on: map, content: RouteMapContent(paths: [twoLegRoute()], markers: []),
                       mapStyle: .standard, provider: .apple)

        let forbiddenNames = ["SegmentedDrivingRouteRenderer", "TranslucentTrafficCorridorRenderer"]
        for overlay in map.overlays {
            guard let renderer = map.renderer(for: overlay) else { continue }
            XCTAssertEqual(String(describing: type(of: renderer)), "MKPolylineRenderer")
            XCTAssertFalse(forbiddenNames.contains(String(describing: type(of: renderer))))
        }
    }
}

@MainActor
private final class V641OverlayDelegate: NSObject, MKMapViewDelegate {
    let manager: RouteOverlayManager
    init(manager: RouteOverlayManager) { self.manager = manager }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        manager.renderer(for: overlay) ?? MKOverlayRenderer(overlay: overlay)
    }
}
