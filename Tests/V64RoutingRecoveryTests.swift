import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

/// V6.4 Checkpoint 1 — regression coverage for the production "select a place → tap Directions"
/// path. These tests exercise the real types used by the route planner and map renderer rather
/// than asserting on isolated helper values.
@MainActor
final class V64RoutingRecoveryTests: XCTestCase {

    // MARK: - P0: map rect never escapes `MKMapRect.world`

    func testSafeMapRectClampsAntimeridianOverflowIntoWorld() {
        // A route fitted across the antimeridian unwraps to a rect that is wider than the world
        // and/or starts at a negative origin. MapKit raises an invalid-region exception for that.
        let overflowing = MKMapRect(x: -1_000_000, y: 50_000_000, width: 400_000_000, height: 400_000_000)
        let safe = MapGeometrySafety.safeMapRect(overflowing, minimumMeters: 170, atLatitude: 49.59)
        let rect = try? XCTUnwrap(safe)
        guard let rect else { return XCTFail("expected a clamped rect") }

        XCTAssertGreaterThanOrEqual(rect.origin.x, MKMapRect.world.minX)
        XCTAssertGreaterThanOrEqual(rect.origin.y, MKMapRect.world.minY)
        XCTAssertLessThanOrEqual(rect.origin.x + rect.size.width, MKMapRect.world.maxX + 0.5)
        XCTAssertLessThanOrEqual(rect.origin.y + rect.size.height, MKMapRect.world.maxY + 0.5)
        XCTAssertTrue(rect.size.width.isFinite && rect.size.height.isFinite)
        XCTAssertGreaterThan(rect.size.width, 0)
        XCTAssertGreaterThan(rect.size.height, 0)
    }

    func testSafeMapRectRejectsNonFiniteAndNegativeInput() {
        let nanRect = MKMapRect(x: .nan, y: 0, width: 10, height: 10)
        XCTAssertNil(MapGeometrySafety.safeMapRect(nanRect, minimumMeters: 500, atLatitude: 49.59))

        let infiniteRect = MKMapRect(x: 0, y: 0, width: .infinity, height: 10)
        XCTAssertNil(MapGeometrySafety.safeMapRect(infiniteRect, minimumMeters: 500, atLatitude: 49.59))

        let negativeRect = MKMapRect(x: 0, y: 0, width: -10, height: 10)
        XCTAssertNil(MapGeometrySafety.safeMapRect(negativeRect, minimumMeters: 500, atLatitude: 49.59))

        let zeroMinimum = MKMapRect(x: 0, y: 0, width: 10, height: 10)
        XCTAssertNil(MapGeometrySafety.safeMapRect(zeroMinimum, minimumMeters: 0, atLatitude: 49.59))
    }

    func testSafeMapRectHonoursExplicitMaximum() {
        let point = MKMapRect(x: 1_000_000, y: 1_000_000, width: 0, height: 0)
        let capped = MapGeometrySafety.safeMapRect(
            point, minimumMeters: 520, maximumMeters: 1_200, atLatitude: 49.59
        )
        guard let capped else { return XCTFail("expected a rect") }

        let points = MKMapPointsPerMeterAtLatitude(49.59)
        XCTAssertLessThanOrEqual(capped.size.width, points * 1_200 + 1)
        XCTAssertGreaterThanOrEqual(capped.size.width, points * 520 - 1)
    }

    // MARK: - P0: the real overlay path creates only native renderers at any zoom

    func testDrivingOverlayPathCreatesNativeRenderersAndKeepsOverlayIdentity() throws {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V64OverlayDelegate(manager: manager)
        map.delegate = delegate

        let coordinates = (0..<64).map { index in
            CLLocationCoordinate2D(latitude: 49.59 + Double(index) * 0.01,
                                   longitude: 17.25 + Double(index) * 0.01)
        }
        let leg = coordinates.compactMap(GeoPoint.init(coordinate:))
        let routeID = UUID()
        var content = RouteMapContent()
        content.paths = [.init(id: routeID, geometry: [leg], style: .driving)]
        content.drivingPaint[routeID] = DrivingRoutePaint.make(
            legs: [leg],
            segments: [TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 900, severity: .heavy,
                                      source: .structuredFeed, isMeasured: true)]
        )

        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(manager.diagnostics.renderersCreated, 2)
        XCTAssertEqual(map.overlays.count, 2)
        for overlay in map.overlays {
            XCTAssertTrue(map.renderer(for: overlay) is MKPolylineRenderer)
        }

        // Re-applying identical content must not recreate the overlays.
        let identities = map.overlays.map { ObjectIdentifier($0 as AnyObject) }
        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)
        XCTAssertEqual(map.overlays.map { ObjectIdentifier($0 as AnyObject) }, identities)

        // Switching to satellite recolours the casing without a second custom renderer.
        manager.update(on: map, content: content, mapStyle: .satellite, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)
        XCTAssertEqual(map.overlays.count, 2)
        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
    }

    func testDrivingOverlayIgnoresDegenerateGeometryWithoutCrashing() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V64OverlayDelegate(manager: manager)
        map.delegate = delegate

        let single = GeoPoint(latitude: 49.59, longitude: 17.25)!
        let duplicate = [single, single, single]
        let routeID = UUID()
        var content = RouteMapContent()
        content.paths = [.init(id: routeID, geometry: [duplicate], style: .driving)]
        content.drivingPaint[routeID] = DrivingRoutePaint.make(legs: [duplicate], segments: [])

        manager.update(on: map, content: content, mapStyle: .standard)
        XCTAssertEqual(map.overlays.count, 0)
        XCTAssertGreaterThanOrEqual(manager.diagnostics.invalidGeometrySegments, 1)
        XCTAssertEqual(manager.diagnostics.renderState, "empty-geometry")
    }

    // MARK: - P0: every place kind becomes a safe RouteWaypoint

    func testRouteWaypointFromEverySelectionKind() {
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!

        // Apple result with an identifier.
        var appleItem = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate))
        appleItem.name = "Galerie Šantovka"
        let apple = MapSelection(point: point, item: appleItem, name: "Galerie Šantovka")
        let appleWaypoint = RouteWaypoint(selection: apple)
        XCTAssertEqual(appleWaypoint.point, point)
        XCTAssertEqual(appleWaypoint.title, "Galerie Šantovka")
        XCTAssertNotNil(appleWaypoint.reference)

        // Photon / OSM result without an Apple place identifier.
        let photon = MapSelection(
            point: point,
            name: "Šantovka",
            provider: .photonOSM,
            externalID: PlaceIdentifier(provider: .photonOSM, rawValue: "N123456")
        )
        let photonWaypoint = RouteWaypoint(selection: photon)
        XCTAssertEqual(photonWaypoint.point, point)
        XCTAssertEqual(photonWaypoint.reference, RouteReference.coordinate(point))

        // Dropped pin with no name, no item and no identifiers.
        let pin = MapSelection(point: point)
        let pinWaypoint = RouteWaypoint(selection: pin)
        XCTAssertEqual(pinWaypoint.point, point)
        XCTAssertFalse(pinWaypoint.title.isEmpty)
        XCTAssertEqual(pinWaypoint.reference, RouteReference.coordinate(point))
    }

    func testRoutePlannerOpensAndClosesRepeatedlyWithoutLosingTheDraft() {
        let defaults = UserDefaults(suiteName: "V64RoutingRecoveryTests")!
        defaults.removePersistentDomain(forName: "V64RoutingRecoveryTests")
        let flow = RouteFlow(defaults: defaults)

        let point = GeoPoint(latitude: 49.5871, longitude: 17.2576)!
        let destination = RouteWaypoint(reference: .coordinate(point), point: point, title: "Galerie Šantovka")

        for _ in 0..<5 {
            flow.open(destination: destination)
            XCTAssertTrue(flow.isOpen)
            XCTAssertEqual(flow.session.draft.destination?.point, point)
            flow.close()
            XCTAssertFalse(flow.isOpen)
        }
    }

    func testRoutePlanningSessionCancelIsIdempotent() {
        let defaults = UserDefaults(suiteName: "V64RoutingRecoveryTests.cancel")!
        defaults.removePersistentDomain(forName: "V64RoutingRecoveryTests.cancel")
        let flow = RouteFlow(defaults: defaults)
        flow.open(destination: nil)
        flow.session.cancel()
        flow.session.cancel()
        flow.session.close()
        XCTAssertEqual(flow.session.state, .cancelled)
    }

    // MARK: - Diagnostics breadcrumbs

    func testBreadcrumbsRotateAndRecordStages() {
        let suite = "V64RoutingRecoveryTests.breadcrumbs"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        CrashBreadcrumbs.beginSession(defaults: defaults)
        CrashBreadcrumbs.mark("route.planner.open.begin", defaults: defaults)
        CrashBreadcrumbs.mark("route.calculate.begin", defaults: defaults)

        XCTAssertEqual(CrashBreadcrumbs.currentSession(defaults: defaults).last?.stage, "route.calculate.begin")
        XCTAssertTrue(CrashBreadcrumbs.previousSession(defaults: defaults).isEmpty)

        // A second launch rotates the trail and flags the previous one as unexpected.
        CrashBreadcrumbs.beginSession(defaults: defaults)
        XCTAssertEqual(CrashBreadcrumbs.previousSession(defaults: defaults).last?.stage, "route.calculate.begin")
        XCTAssertTrue(CrashBreadcrumbs.previousSessionEndedUnexpectedly(defaults: defaults))

        CrashBreadcrumbs.mark("app.terminate", defaults: defaults)
        CrashBreadcrumbs.beginSession(defaults: defaults)
        XCTAssertFalse(CrashBreadcrumbs.previousSessionEndedUnexpectedly(defaults: defaults))
    }

    func testBreadcrumbsAreBoundedAndRejectOversizedStages() {
        let suite = "V64RoutingRecoveryTests.breadcrumbs.bound"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        CrashBreadcrumbs.beginSession(defaults: defaults)
        for index in 0..<200 {
            CrashBreadcrumbs.mark("stage.\(index)", defaults: defaults)
        }
        CrashBreadcrumbs.mark(String(repeating: "x", count: 200), defaults: defaults)

        let steps = CrashBreadcrumbs.currentSession(defaults: defaults)
        XCTAssertLessThanOrEqual(steps.count, 64)
        XCTAssertEqual(steps.last?.stage, "stage.199")
        XCTAssertFalse(steps.contains { $0.stage.count > 64 })
    }
}

@MainActor
private final class V64OverlayDelegate: NSObject, MKMapViewDelegate {
    let manager: RouteOverlayManager
    init(manager: RouteOverlayManager) { self.manager = manager }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        manager.renderer(for: overlay) ?? MKOverlayRenderer(overlay: overlay)
    }
}
