import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V633CrashStabilityTests: XCTestCase {

    // MARK: - P0-1: native driving route rendering (V6.4.1 renderer recovery)

    func testDrivingRouteRendersThroughNativePolylineRenderersOnly() throws {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V633OverlayDelegate(manager: manager)
        map.delegate = delegate

        let coords = [
            CLLocationCoordinate2D(latitude: 49.5938, longitude: 17.2509),
            CLLocationCoordinate2D(latitude: 49.5960, longitude: 17.2580),
            CLLocationCoordinate2D(latitude: 49.6010, longitude: 17.2690)
        ]
        let leg = coords.compactMap(GeoPoint.init(coordinate:))
        let routeID = UUID()
        var content = RouteMapContent()
        content.paths = [.init(id: routeID, geometry: [leg], style: .driving)]
        content.drivingPaint[routeID] = DrivingRoutePaint.make(
            legs: [leg],
            segments: [
                TrafficSegment(startOffsetMeters: 20, endOffsetMeters: 250, severity: .heavy,
                               source: .structuredFeed, isMeasured: true)
            ],
            traveledMeters: 60
        )

        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        XCTAssertEqual(map.overlays.count, 2, "driving renders exactly a casing polyline and a fill polyline")
        for overlay in map.overlays {
            let renderer = try XCTUnwrap(map.renderer(for: overlay) as? MKPolylineRenderer)
            XCTAssertNil(renderer.lineDashPattern)
            XCTAssertEqual(ObjectIdentifier(renderer.overlay as AnyObject), ObjectIdentifier(overlay as AnyObject))
        }
        let widths = map.overlays.compactMap { (map.renderer(for: $0) as? MKPolylineRenderer)?.lineWidth }
        XCTAssertEqual(Set(widths), [RouteStyleSpec.drivingCasingWidth, RouteStyleSpec.drivingFillWidth])
    }

    // MARK: - P0-2: Duplicate IDs never crash

    func testSavedMapMarkersHandlesDuplicateCollectionIDsWithoutCrashing() {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let markers = SavedMapMarkers()
        let sharedID = UUID()
        let col1 = SavedCollection(id: sharedID, name: "Cafes", icon: "cup.and.saucer.fill", colorHex: "0A84FF")
        let col2 = SavedCollection(id: sharedID, name: "Cafes Dup", icon: "star", colorHex: "FF9F0A")
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let pin = SavedPin(id: UUID(), reference: .coordinate(point), name: "Test Cafe",
                           role: .favorite, collectionID: sharedID, coordinate: point)
        markers.update(on: map, pins: [pin], collections: [col1, col2], visible: true)
        XCTAssertEqual(map.annotations.count, 1)
    }

    func testLocalLibrarySanitizesDuplicateCollectionAndPinIDs() {
        let sharedColID = UUID()
        let sharedPinID = UUID()
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let cols = [
            SavedCollection(id: sharedColID, name: "First"),
            SavedCollection(id: sharedColID, name: "Second")
        ]
        let pins = [
            SavedPin(id: sharedPinID, reference: .coordinate(point), name: "A", role: .favorite, collectionID: sharedColID),
            SavedPin(id: sharedPinID, reference: .coordinate(point), name: "B", role: .favorite, collectionID: sharedColID)
        ]
        let sanitized = LocalLibrary.sanitizeConsistency(pins: pins, collections: cols)
        XCTAssertEqual(sanitized.collections.count, 1)
        XCTAssertEqual(sanitized.pins.count, 1)
    }

    // MARK: - P0-3: MapGeometrySafety

    func testMapGeometrySafetyRejectsInvalidRegionsAndClampsExtremeEdgePadding() {
        let nanRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: .nan, longitude: 17.25),
            span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
        )
        XCTAssertNil(MapGeometrySafety.sanitizedRegion(nanRegion))

        let outOfRange = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 120, longitude: 200),
            span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
        )
        XCTAssertNil(MapGeometrySafety.sanitizedRegion(outOfRange))

        let zeroSpan = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
            span: MKCoordinateSpan(latitudeDelta: 0, longitudeDelta: -5)
        )
        let sanitized = MapGeometrySafety.sanitizedRegion(zeroSpan)
        XCTAssertNotNil(sanitized)
        XCTAssertGreaterThanOrEqual(sanitized?.span.latitudeDelta ?? 0, MapGeometrySafety.minimumSpanDegrees)
        XCTAssertGreaterThanOrEqual(sanitized?.span.longitudeDelta ?? 0, MapGeometrySafety.minimumSpanDegrees)

        // Extreme bottom sheet height exceeding bounds must clamp to <= 68% of height
        let bounds = CGSize(width: 390, height: 844)
        let padding = MapGeometrySafety.safeEdgePadding(top: 120, left: 24, bottom: 780, right: 84, bounds: bounds)
        XCTAssertLessThanOrEqual(padding.top + padding.bottom, bounds.height * 0.68 + 0.5)
        XCTAssertLessThanOrEqual(padding.left + padding.right, bounds.width * 0.45 + 0.5)
    }

    // MARK: - P0-5: InteractivePanel / PanelDrag bounds

    func testPanelDragHandlesOutOfBoundsAndEmptyDetentsSafely() {
        XCTAssertEqual(PanelDrag.detent(heights: [], current: 0, translation: -80, projected: -120), 0)
        XCTAssertEqual(PanelDrag.detent(heights: [0, 200], current: 5, translation: -80, projected: -120), 0)
    }

    // MARK: - P1-1: NavigationEventLog non-finite numbers & bounded buffer

    func testNavigationEventLogHandlesNonFiniteValuesAndCapsBuffer() {
        let log = NavigationEventLog()
        log.enabled = true
        let wp = RouteWaypoint.coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!)
        let progress = NavigationProgress(
            legIndex: 0,
            offset: .nan,
            previousDistance: 0,
            remainingDistance: 100,
            remainingTime: 10,
            waypointTime: 10,
            eta: Date(),
            current: nil,
            following: nil,
            maneuverDistance: .infinity,
            waypoint: wp,
            remainingStops: 0,
            reliable: true,
            distanceFromRoute: .nan
        )
        log.note(state: .navigating, progress: progress, accuracy: .nan, fixAgeSeconds: .infinity,
                 headingDeltaDegrees: .nan, event: "nonFiniteTest")
        XCTAssertEqual(log.entries.count, 1)
        XCTAssertNil(log.entries.first?.offsetMeters)
        XCTAssertNil(log.entries.first?.maneuverDistanceMeters)
        XCTAssertNil(log.entries.first?.distanceFromRouteMeters)
    }

    // MARK: - P1-4: RoadGraph & Corrupted Cache Recovery

    func testRoadGraphCandidatesHandlesInvalidAndHugeRadiusSafely() throws {
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let tile = try XCTUnwrap(RoadTile(at: point))
        let now = Date()
        let ts = ISO8601DateFormatter().string(from: now)
        let json = """
        {"osm3s":{"timestamp_osm_base":"\(ts)"},"elements":[
          {"type":"way","id":1,"nodes":[10,11],
           "geometry":[{"lat":49.5938,"lon":17.2509},{"lat":49.5948,"lon":17.2519}],
           "tags":{"highway":"residential","name":"Test St"}}
        ]}
        """
        let graph = try RoadGraph(data: Data(json.utf8), tile: tile, fetchedAt: now)
        XCTAssertTrue(graph.candidates(at: point, radius: .nan).isEmpty)
        XCTAssertTrue(graph.candidates(at: point, radius: -10).isEmpty)
        XCTAssertFalse(graph.candidates(at: point, radius: 1_000_000).isEmpty)
    }

    func testOSMRoadDataProviderSelfHealsCorruptedTileCache() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("NovaMapsCorruptCache-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let tile = try XCTUnwrap(RoadTile(at: point))
        let corruptURL = dir.appendingPathComponent("\(tile.key)_q\(OverpassClient.queryVersion).plist")
        try Data("not-a-valid-plist".utf8).write(to: corruptURL)

        let now = Date()
        let ts = ISO8601DateFormatter().string(from: now)
        let validBody = Data("""
        {"osm3s":{"timestamp_osm_base":"\(ts)"},"elements":[
          {"type":"way","id":42,"nodes":[1,2],
           "geometry":[{"lat":49.5938,"lon":17.2509},{"lat":49.5945,"lon":17.2515}],
           "tags":{"highway":"residential"}}
        ]}
        """.utf8)
        let response = HTTPURLResponse(url: OverpassClient.endpoint, statusCode: 200, httpVersion: nil, headerFields: nil)!
        let provider = OSMRoadDataProvider(directory: dir, transport: { _ in (validBody, response) }, clock: { now })
        let loaded = try await provider.load(tile)
        XCTAssertEqual(loaded.ways.count, 1)
    }

    // MARK: - Settings Upgrade & Navigation Lifecycle

    func testSettingsUpgradeFromV631AndV632PreservesUserPreferences() {
        let suite = "V633SettingsMigration-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set(true, forKey: "navigation.roadSetup.v1")
        defaults.set(PlaceProviderPreference.photonOSM.rawValue, forKey: "search.provider")
        defaults.set(true, forKey: "map.traffic.appleFallback")
        defaults.set(true, forKey: "map.traffic.appleFallback.userConfigured")

        let mapSettings = MapSettings(defaults: defaults)
        let navSettings = NavigationSettings(defaults: defaults)
        XCTAssertEqual(mapSettings.searchProvider, .photonOSM)
        XCTAssertTrue(mapSettings.appleNativeTrafficFallback)
        XCTAssertFalse(navSettings.needsRoadSetup)
    }

    func testRepeatedNavigationStartStopAndRouteIdentityInvalidatesPreview() {
        let suite = "V633NavLifecycle-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let session = NavigationSession(defaults: defaults)
        for _ in 0..<5 {
            session.beginFreeDrive()
            XCTAssertTrue(session.visible)
            session.end()
            XCTAssertFalse(session.visible)
        }

        let routeA = UUID()
        let routeB = UUID()
        let p1 = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let p2 = GeoPoint(latitude: 49.5950, longitude: 17.2520)!
        let m1 = NavigationManeuver(
            routeID: routeA, legIndex: 0, stepIndex: 0,
            step: RouteManeuver(instruction: "Continue", notice: nil, distance: 100, geometry: [p1, p2], source: .appleDirections),
            location: p1, offset: 0, kind: .straight, confidence: .confirmed,
            exitNumber: nil, roadName: "A", roadRef: nil,
            signpost: nil, lanes: nil, stepStartOffset: nil, stepEndOffset: nil
        )
        let m2 = NavigationManeuver(
            routeID: routeA, legIndex: 0, stepIndex: 1,
            step: RouteManeuver(instruction: "Turn right", notice: nil, distance: 100, geometry: [p1, p2], source: .appleDirections),
            location: p2, offset: 100, kind: .right, confidence: .confirmed,
            exitNumber: nil, roadName: "B", roadRef: nil,
            signpost: nil, lanes: nil, stepStartOffset: nil, stepEndOffset: nil
        )
        var preview = ManeuverPreviewController()
        _ = preview.stepForward(maneuvers: [m1, m2], routeID: routeA)
        XCTAssertTrue(preview.isPreviewing)
        let reason = preview.validate(routeID: routeB, maneuvers: [m1, m2])
        XCTAssertEqual(reason, .routeRecalculated)
        XCTAssertFalse(preview.isPreviewing)
    }

    func testRouteGeometryIndexRejectsEmptyAndInvalidGeometries() {
        let emptyLeg = RouteLeg(
            index: 0,
            option: LegOption(name: "Empty", distance: 0, duration: 0, geometry: [], steps: [], notices: [], tolls: .unavailable, highways: .unavailable),
            departure: Date(),
            arrival: Date()
        )
        let emptyRoute = RouteAlternative(legs: [emptyLeg])
        XCTAssertNil(RouteGeometryIndex(emptyRoute))
    }
}

@MainActor
private final class V633OverlayDelegate: NSObject, MKMapViewDelegate {
    let manager: RouteOverlayManager
    init(manager: RouteOverlayManager) { self.manager = manager }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        manager.renderer(for: overlay) ?? MKOverlayRenderer(overlay: overlay)
    }
}
