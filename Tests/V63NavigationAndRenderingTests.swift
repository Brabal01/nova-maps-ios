import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V63NavigationAndRenderingTests: XCTestCase {
    // MARK: - B1: Solid Route Rendering & V6.2 Upgrade Migration

    func testDrivingRouteDefaultsToSolidBlueAndMigratesUntouchedV62Install() {
        let suite = "cz.novamaps.tests.v63.migration.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        // Simulate existing V6.2 install that had default appleFallback = true without explicit user toggle
        defaults.set(true, forKey: "map.traffic.appleFallback")
        let migrated = MapSettings(defaults: defaults)
        XCTAssertFalse(migrated.appleNativeTrafficFallback, "V6.2 default hollow fallback must migrate to solid blue OFF")

        // User explicitly enables fallback -> must persist across subsequent launches
        migrated.appleNativeTrafficFallback = true
        let reloaded = MapSettings(defaults: defaults)
        XCTAssertTrue(reloaded.appleNativeTrafficFallback, "Explicit user opt-in must be preserved")
    }

    func testSelectedRouteUsesSolidBlueFillAndFullWidthTrafficAndContinuousWalkingLine() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let coords = [
            GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            GeoPoint(latitude: 49.5968, longitude: 17.2549)!
        ]
        let content = RouteMapContent(paths: [
            .init(id: UUID(), geometry: [coords], style: .selected),
            .init(id: UUID(), geometry: [coords], style: .trafficSegment(.heavy)),
            .init(id: UUID(), geometry: [coords], style: .walking)
        ])
        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)

        var selectedFillWidth: CGFloat?
        var trafficWidth: CGFloat?
        var walkingHasDashes = false
        for overlay in map.overlays {
            guard let renderer = manager.renderer(for: overlay) as? MKPolylineRenderer else { continue }
            if renderer.strokeColor == RouteStyleSpec.drivingBlue {
                selectedFillWidth = renderer.lineWidth
            } else if renderer.strokeColor == TrafficSeverity.heavy.overlayColor {
                trafficWidth = renderer.lineWidth
            } else if renderer.strokeColor == RouteStyleSpec.walkingCyan {
                walkingHasDashes = (renderer.lineDashPattern?.isEmpty == false)
            }
        }
        XCTAssertEqual(selectedFillWidth, RouteStyleSpec.drivingFillWidth)
        XCTAssertEqual(trafficWidth, RouteStyleSpec.drivingFillWidth)
        XCTAssertFalse(walkingHasDashes, "Walking route must remain continuous solid cyan")
    }

    // MARK: - B2: Smooth Navigation Recenter State Machine

    func testRecenterCoalescesIncomingGPSUpdatesAndManualGestureInterrupts() {
        let controller = NavigationCameraController()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let start = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let next = GeoPoint(latitude: 49.5945, longitude: 17.2512)!

        // Enter free exploration
        controller.update(on: map, frame: NavigationCameraFrame(
            point: start, heading: 45, speed: 12, maneuverDistance: 300,
            walking: false, follows: false, pitch: true, autoZoom: true,
            fresh: true, renderMotion: true, cameraState: .freeExploration
        ))
        XCTAssertEqual(controller.state, .freeExploration)

        // Tap recenter -> starts a single controlled animation
        let nonce = UUID()
        controller.update(on: map, frame: NavigationCameraFrame(
            point: start, heading: 45, speed: 12, maneuverDistance: 300,
            walking: false, follows: true, pitch: true, autoZoom: true,
            fresh: true, renderMotion: true, cameraState: .recentering, recenterNonce: nonce
        ))
        XCTAssertEqual(controller.state, .recentering)
        XCTAssertEqual(controller.metrics.recenterAnimationsStarted, 1)

        // Incoming GPS tick while recentering must coalesce, NOT start a second competing animation
        controller.update(on: map, frame: NavigationCameraFrame(
            point: next, heading: 46, speed: 12, maneuverDistance: 280,
            walking: false, follows: true, pitch: true, autoZoom: true,
            fresh: true, renderMotion: true, cameraState: .recentering, recenterNonce: nonce
        ))
        XCTAssertEqual(controller.metrics.recenterAnimationsStarted, 1)
        XCTAssertEqual(controller.metrics.coalescedUpdatesDuringRecenter, 1)

        // Manual gesture immediately interrupts recentering
        controller.interruptForManualGesture()
        XCTAssertEqual(controller.state, .freeExploration)
        XCTAssertEqual(controller.metrics.manualInterruptions, 1)
    }

    // MARK: - B3: Compass & Per-Mode Orientation Persistence

    func testCompassOrientationDefaultsAndStrictHeadingResolution() {
        let suite = "cz.novamaps.tests.v63.orientation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = MapSettings(defaults: defaults)
        XCTAssertEqual(settings.browseOrientation, .northUp)
        XCTAssertEqual(settings.walkingOrientation, .northUp)
        XCTAssertEqual(settings.drivingOrientation, .courseUp)
        XCTAssertEqual(settings.cyclingOrientation, .courseUp)
        XCTAssertEqual(settings.freeDriveOrientation, .courseUp)

        // North Up ALWAYS holds map heading at 0 regardless of phone heading or travel course
        XCTAssertEqual(
            NavigationCameraController.resolvedCameraHeading(
                orientationMode: .northUp, travelHeading: 140, deviceHeading: 270, lastReliableHeading: 140
            ),
            0
        )
        // Course Up uses travel heading and ignores physical phone rotation
        XCTAssertEqual(
            NavigationCameraController.resolvedCameraHeading(
                orientationMode: .courseUp, travelHeading: 140, deviceHeading: 270, lastReliableHeading: 140
            ),
            140
        )
        // Heading Up follows filtered device heading
        XCTAssertEqual(
            NavigationCameraController.resolvedCameraHeading(
                orientationMode: .headingUp, travelHeading: 140, deviceHeading: 270, lastReliableHeading: 140
            ),
            270
        )

        // Toggle persists independently per mode
        XCTAssertEqual(settings.toggleOrientation(for: .walking), .headingUp)
        XCTAssertEqual(settings.drivingOrientation, .courseUp)
        let reloaded = MapSettings(defaults: defaults)
        XCTAssertEqual(reloaded.walkingOrientation, .headingUp)
        XCTAssertEqual(reloaded.drivingOrientation, .courseUp)
    }

    // MARK: - B4: User Location Indicator & Heading Cone Math

    func testHeadingFilterWraparoundAndConeRelativeAnglePreventsDoubleRotation() {
        var filter = HeadingFilter()
        let t0 = Date()
        let r1 = filter.ingest(trueHeading: 355, magneticHeading: 355, accuracy: 10, timestamp: t0, now: t0)
        XCTAssertEqual(r1?.quality, .reliable)
        XCTAssertEqual(r1?.degrees ?? -1, 355, accuracy: 0.01)

        // Crossing 359° -> 5° must interpolate across North (around ~358°), never jump backward through 180°
        let r2 = filter.ingest(trueHeading: 5, magneticHeading: 5, accuracy: 10, timestamp: t0.addingTimeInterval(0.5), now: t0.addingTimeInterval(0.5))
        let deg = r2?.degrees ?? -1
        XCTAssertTrue(deg > 355 || deg < 5, "Shortest-arc 0/360 interpolation expected, got \(deg)")

        // Invalid accuracy rejects unreliable reading
        let bad = filter.ingest(trueHeading: 90, magneticHeading: 90, accuracy: -1, timestamp: t0.addingTimeInterval(1), now: t0.addingTimeInterval(1))
        XCTAssertNil(bad)

        // North Up: cone rotates to device heading; Heading Up: map == device -> cone stays 0° (zero double rotation)
        XCTAssertEqual(UserLocationConeMath.relativeConeAngle(deviceHeading: 90, mapHeading: 0), 90, accuracy: 0.01)
        XCTAssertEqual(UserLocationConeMath.relativeConeAngle(deviceHeading: 90, mapHeading: 90), 0, accuracy: 0.01)
        XCTAssertEqual(UserLocationConeMath.coneOpacity(quality: .reliable, isLocationStale: true), 0)

        // Real accuracy ring scales with metersPerPoint and hides when smaller than dot
        XCTAssertNil(UserLocationConeMath.accuracyRadiusPoints(horizontalAccuracyMeters: 5, metersPerPoint: 1.0))
        let halo = UserLocationConeMath.accuracyRadiusPoints(horizontalAccuracyMeters: 30, metersPerPoint: 1.0)
        XCTAssertEqual(halo ?? 0, 30, accuracy: 0.1)
    }

    // MARK: - B6: Swipeable Maneuver Preview & Smart Auto-Return

    func testManeuverPreviewStepsForwardBackwardAndAutoReturnsSmartly() {
        let now = Date(timeIntervalSince1970: 0)
        let p0 = GeoPoint(latitude: 49.5900, longitude: 17.2500)!
        let p1 = GeoPoint(latitude: 49.5930, longitude: 17.2500)!
        let p2 = GeoPoint(latitude: 49.5960, longitude: 17.2500)!
        let s0 = RouteManeuver(instruction: "Continue north", notice: nil, distance: 330, geometry: [p0, p1], source: .fixture)
        let s1 = RouteManeuver(instruction: "Turn right onto Main St", notice: nil, distance: 330, geometry: [p1, p2], source: .fixture)
        let s2 = RouteManeuver(instruction: "Arrive at destination", notice: nil, distance: 10, geometry: [p2], source: .fixture)
        let leg = RouteLeg(index: 0, option: LegOption(name: "Test", distance: 670, duration: 120,
                                                       geometry: [p0, p1, p2], steps: [s0, s1, s2],
                                                       notices: [], tolls: .unavailable, highways: .unavailable),
                           departure: now, arrival: now)
        let route = RouteAlternative(legs: [leg])
        let routeID = route.id
        let index = RouteGeometryIndex(route)!
        let maneuvers = ManeuverPreviewController.upcomingManeuvers(from: index, legIndex: 0, currentOffset: 0, currentManeuverID: nil)
        XCTAssertGreaterThanOrEqual(maneuvers.count, 2)

        var controller = ManeuverPreviewController()
        let t0 = Date()
        let previewed = controller.stepForward(maneuvers: maneuvers, routeID: routeID, now: t0)
        XCTAssertNotNil(previewed)
        XCTAssertTrue(controller.isPreviewing)

        // Driving stationary: NO inactivity timeout after 30s
        XCTAssertNil(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 0.0,
            realManeuverDistance: 400, realManeuverKind: .right, now: t0.addingTimeInterval(30)
        ))
        // Driving moving: 15s inactivity triggers auto-return
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 12.0,
            realManeuverDistance: 400, realManeuverKind: .right, now: t0.addingTimeInterval(16)
        ), .inactivityTimeout)
        // Driving imminent <= 150m triggers auto-return immediately
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 10.0,
            realManeuverDistance: 120, realManeuverKind: .right, now: t0.addingTimeInterval(2)
        ), .imminentManeuver)
        // Walking: no inactivity timeout, returns at <= 40m
        XCTAssertNil(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .walking, speed: 1.3,
            realManeuverDistance: 90, realManeuverKind: .right, now: t0.addingTimeInterval(60)
        ))
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .walking, speed: 1.3,
            realManeuverDistance: 35, realManeuverKind: .right, now: t0.addingTimeInterval(2)
        ), .imminentManeuver)

        // Route recalculation immediately invalidates preview
        XCTAssertEqual(controller.validate(routeID: UUID(), maneuvers: maneuvers), .routeRecalculated)
        XCTAssertFalse(controller.isPreviewing)
    }
}
