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

    func testSelectedRouteUsesSolidBlueFillAndContinuousWalkingLine() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let coords = [
            GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            GeoPoint(latitude: 49.5968, longitude: 17.2549)!
        ]
        let content = RouteMapContent(paths: [
            .init(id: UUID(), geometry: [coords], style: .selected),
            .init(id: UUID(), geometry: [coords], style: .walking)
        ])
        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)

        var selectedFillWidth: CGFloat?
        var walkingOverlaysFound = 0
        var walkingHasDashes = false
        for overlay in map.overlays {
            guard let renderer = manager.renderer(for: overlay) as? MKPolylineRenderer else { continue }
            if renderer.strokeColor == RouteStyleSpec.drivingBlue && renderer.lineWidth == RouteStyleSpec.drivingFillWidth {
                selectedFillWidth = renderer.lineWidth
            } else if renderer.lineWidth == RouteStyleSpec.walkingFillWidth || renderer.lineWidth == RouteStyleSpec.walkingCasingWidth {
                walkingOverlaysFound += 1
                if renderer.lineDashPattern?.isEmpty == false {
                    walkingHasDashes = true
                }
            }
        }
        XCTAssertEqual(selectedFillWidth, RouteStyleSpec.drivingFillWidth)
        XCTAssertGreaterThanOrEqual(walkingOverlaysFound, 2, "Walking route must render both casing and fill overlays")
        XCTAssertFalse(walkingHasDashes, "Walking route must render a continuous solid blue line without dashes")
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
        let t0 = ContinuousClock().now
        let previewed = controller.stepForward(maneuvers: maneuvers, routeID: routeID, now: t0)
        XCTAssertNotNil(previewed)
        XCTAssertTrue(controller.isPreviewing)

        // A stopped car beside the actual turn can continue reviewing the route.
        XCTAssertNil(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 0.0,
            realManeuverDistance: 8, realManeuverKind: .right, gpsAccuracy: 5,
            isApproaching: false, now: t0.advanced(by: .seconds(60))
        ))
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 12.0,
            realManeuverDistance: 400, realManeuverKind: .right, gpsAccuracy: 5,
            isApproaching: true, now: t0.advanced(by: .seconds(30))
        ), .inactivityTimeout)
        XCTAssertFalse(controller.observeApproach(maneuverID: s0.id, distance: 100, accuracy: 5, now: t0))
        let approaching = controller.observeApproach(maneuverID: s0.id, distance: 89, accuracy: 5,
                                                     now: t0.advanced(by: .seconds(1)))
        XCTAssertTrue(approaching)
        controller.setInteracting(true, now: t0.advanced(by: .seconds(2)))
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 10.0,
            realManeuverDistance: 89, realManeuverKind: .right, gpsAccuracy: 5,
            isApproaching: approaching, now: t0.advanced(by: .seconds(2))
        ), .imminentManeuver)
        XCTAssertNil(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .driving, speed: 12,
            realManeuverDistance: 400, realManeuverKind: .right, gpsAccuracy: 5,
            isApproaching: true, now: t0.advanced(by: .seconds(60))
        ))
        controller.setInteracting(false, now: t0.advanced(by: .seconds(60)))
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: controller.state, mode: .walking, speed: 1.5,
            realManeuverDistance: 35, realManeuverKind: .right, gpsAccuracy: 5,
            isApproaching: true, now: t0.advanced(by: .seconds(120))
        ), .imminentManeuver)
        XCTAssertNil(ManeuverPreviewAutoReturnPolicy.inactivityDeadline(state: controller.state, mode: .walking, speed: 1.5))
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.inactivityDeadline(state: controller.state, mode: .cycling, speed: 5),
                       t0.advanced(by: .seconds(105)))

        // Route recalculation immediately invalidates preview
        XCTAssertEqual(controller.validate(routeID: UUID(), maneuvers: maneuvers), .routeRecalculated)
        XCTAssertFalse(controller.isPreviewing)
    }

    func testTenFastSwipesAndBoundaryInteractionKeepLatestPreview() {
        let routeID = UUID()
        let point = GeoPoint(latitude: 49, longitude: 17)!
        let maneuvers = (0...10).map { index in
            let step = RouteManeuver(instruction: "At the roundabout, take the second exit", notice: nil,
                                     distance: 100, geometry: [point], source: .appleDirections)
            return ManeuverResolver.resolve(
                step, routeID: routeID, legIndex: 0, stepIndex: index, location: point,
                offset: Double(index * 100), shape: .init(angle: nil, circle: false),
                endsLeg: false, finalLeg: false
            )
        }
        var controller = ManeuverPreviewController()
        let start = ContinuousClock().now
        for index in 1...10 {
            let time = start.advanced(by: .milliseconds(index * 100))
            controller.setInteracting(true, now: time)
            let next = controller.stepForward(maneuvers: maneuvers, routeID: routeID, now: time)
            controller.setInteracting(false, now: time)
            XCTAssertEqual(next?.id, maneuvers[index].id)
            XCTAssertEqual(next?.roundabout, maneuvers[index].roundabout)
        }
        let boundary = start.advanced(by: .seconds(29))
        XCTAssertEqual(controller.stepForward(maneuvers: maneuvers, routeID: routeID, now: boundary)?.id,
                       maneuvers[10].id)
        XCTAssertEqual(ManeuverPreviewAutoReturnPolicy.inactivityDeadline(state: controller.state, mode: .driving, speed: 10),
                       boundary.advanced(by: .seconds(30)))
        XCTAssertEqual(controller.stepBackward(maneuvers: maneuvers, routeID: routeID, now: boundary)?.id,
                       maneuvers[9].id)
        XCTAssertEqual(controller.validate(routeID: UUID(), maneuvers: maneuvers), .routeRecalculated)
    }

    func testPanelDragKeepsScrolledContentAndHorizontalCarouselIndependent() {
        let downward = CGSize(width: 8, height: 55)
        let carousel = CGSize(width: 70, height: 8)
        XCTAssertFalse(PanelDrag.canResize(downward, fromScroll: true, atTop: false))
        XCTAssertTrue(PanelDrag.canResize(downward, fromScroll: true, atTop: true))
        XCTAssertFalse(PanelDrag.canResize(carousel, fromScroll: true, atTop: true))
        let heights: [CGFloat] = [58, 250, 480]
        let release = PanelDrag.release(from: 250, translation: 67, heights: heights)
        XCTAssertEqual(release.preset, 1)
        XCTAssertEqual(PanelDrag.settledHeight(heights: heights, selection: release.preset, position: release.position),
                       183, accuracy: 0.01)
        XCTAssertEqual(PanelDrag.release(from: 250, translation: 500, heights: heights).preset, 0)
        XCTAssertEqual(PanelDrag.release(from: 250, translation: -500, heights: heights).preset, 2)
        XCTAssertNil(ManeuverSwipe.step(translation: downward, predicted: downward))
        XCTAssertEqual(ManeuverSwipe.step(translation: carousel, predicted: carousel), -1)
    }
}
