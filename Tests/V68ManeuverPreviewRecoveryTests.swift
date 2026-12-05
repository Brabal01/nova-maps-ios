import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class V68ManeuverPreviewRecoveryTests: XCTestCase {
    // MARK: - Manual camera ownership

    func testGestureOwnershipKeepsManualUntilLastRecognizerEnds() {
        var ownership = NavigationGestureOwnership<Int>()
        XCTAssertTrue(ownership.begin(11))
        XCTAssertFalse(ownership.begin(12), "A second simultaneous recognizer must not restart ownership")
        XCTAssertTrue(ownership.isManual)

        XCTAssertFalse(ownership.end(11), "Ending one recognizer must keep ownership")
        XCTAssertTrue(ownership.isManual)
        XCTAssertTrue(ownership.end(12), "The last recognizer ends ownership")
        XCTAssertFalse(ownership.isManual)
    }

    func testCancelledAndFailedRecognizersReleaseOwnershipCorrectly() {
        var ownership = NavigationGestureOwnership<Int>()
        XCTAssertTrue(ownership.begin(1))
        XCTAssertFalse(ownership.begin(2))
        XCTAssertFalse(ownership.end(2)) // cancelled/failed recognizer
        XCTAssertTrue(ownership.isManual)
        XCTAssertTrue(ownership.end(1))
        XCTAssertFalse(ownership.isManual)
        XCTAssertFalse(ownership.end(999), "Unknown recognizers are ignored")
    }

    func testManualPreviewStateDoesNotResetOnOrdinaryFrames() {
        let controller = NavigationCameraController()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let routeID = UUID()
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let target = ManeuverPreviewCameraTarget(maneuverID: UUID(), focusPoint: point,
                                                 approachBearing: 45, framingPoints: [point])

        var preview = baseFrame(point: point)
        preview.cameraState = .maneuverPreview
        preview.maneuverPreview = target
        preview.maneuverPreviewGeneration = 7
        controller.update(on: map, frame: preview)
        XCTAssertEqual(controller.state, .maneuverPreview)
        let transitions = controller.metrics.maneuverPreviewTransitions
        XCTAssertEqual(transitions, 1)

        var manual = preview
        manual.cameraState = .maneuverPreviewManual
        controller.update(on: map, frame: manual)
        XCTAssertEqual(controller.state, .maneuverPreviewManual)

        // A delayed automatic frame from the gesture's starting generation is stale.
        controller.update(on: map, frame: preview)
        XCTAssertEqual(controller.state, .maneuverPreviewManual)
        XCTAssertEqual(controller.metrics.maneuverPreviewTransitions, transitions)

        // GPS/other unrelated frames keep ownership too.
        var gps = baseFrame(point: GeoPoint(latitude: 49.5940, longitude: 17.2512)!)
        gps.cameraState = .maneuverPreviewManual
        gps.maneuverPreview = manual.maneuverPreview
        gps.maneuverPreviewGeneration = manual.maneuverPreviewGeneration
        controller.update(on: map, frame: gps)
        XCTAssertEqual(controller.state, .maneuverPreviewManual)
        XCTAssertEqual(controller.metrics.maneuverPreviewTransitions, transitions)
    }

    func testNewerPreviewGenerationWinsAndStaleGenerationIsIgnored() {
        let controller = NavigationCameraController()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let first = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let second = GeoPoint(latitude: 49.6010, longitude: 17.2700)!
        let firstTarget = ManeuverPreviewCameraTarget(maneuverID: UUID(), focusPoint: first,
                                                      approachBearing: 0, framingPoints: [first])
        let secondTarget = ManeuverPreviewCameraTarget(maneuverID: UUID(), focusPoint: second,
                                                       approachBearing: 90, framingPoints: [second])

        var newer = baseFrame(point: first)
        newer.cameraState = .maneuverPreview
        newer.maneuverPreview = secondTarget
        newer.maneuverPreviewGeneration = 2
        controller.update(on: map, frame: newer)
        XCTAssertEqual(controller.state, .maneuverPreview)
        let transitions = controller.metrics.maneuverPreviewTransitions

        var stale = baseFrame(point: first)
        stale.cameraState = .maneuverPreview
        stale.maneuverPreview = firstTarget
        stale.maneuverPreviewGeneration = 1
        controller.update(on: map, frame: stale)
        XCTAssertEqual(controller.metrics.maneuverPreviewTransitions, transitions,
                       "A stale generation must not start another preview transition")
        XCTAssertEqual(controller.state, .maneuverPreview)
    }

    func testManualPreviewThenNewSelectionPreservesScaleAndReframes() {
        let controller = NavigationCameraController()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let first = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let second = GeoPoint(latitude: 49.5950, longitude: 17.2540)!
        let firstTarget = ManeuverPreviewCameraTarget(maneuverID: UUID(), focusPoint: first,
                                                      approachBearing: 0, framingPoints: [first])
        let secondTarget = ManeuverPreviewCameraTarget(maneuverID: UUID(), focusPoint: second,
                                                       approachBearing: 90, framingPoints: [second])

        var auto = baseFrame(point: first)
        auto.cameraState = .maneuverPreview
        auto.maneuverPreview = firstTarget
        auto.maneuverPreviewGeneration = 1
        controller.update(on: map, frame: auto)

        var manual = auto
        manual.cameraState = .maneuverPreviewManual
        controller.update(on: map, frame: manual)

        var next = auto
        next.maneuverPreview = secondTarget
        next.maneuverPreviewGeneration = 2
        next.maneuverPreviewScale = .preserveManual
        controller.update(on: map, frame: next)
        XCTAssertEqual(controller.state, .maneuverPreview)
        XCTAssertEqual(controller.metrics.maneuverPreviewTransitions, 2)
    }

    // MARK: - Preview scale math

    func testPreviewScaleFactorIsRetainedAcrossOrdinarySwipes() {
        var scale = ManeuverPreviewScaleState()
        scale.preserve(currentDistance: 900, baseDistance: 450)
        XCTAssertEqual(scale.factor, 2.0, accuracy: 0.0001)
        XCTAssertTrue(scale.isManualScale)

        let first = scale.distance(defaultDistance: 450, framingRadius: 40, mode: .driving)
        XCTAssertEqual(first, 900, accuracy: 0.1)
        let next = scale.distance(defaultDistance: 380, framingRadius: 30, mode: .driving)
        XCTAssertEqual(next, 760, accuracy: 0.1, "The factor survives a new maneuver target")

        // Gesture completion and unrelated updates do not touch the state.
        XCTAssertEqual(scale.distance(defaultDistance: 380, framingRadius: 30, mode: .driving),
                       next, accuracy: 0.0001)
    }

    func testPreviewScaleIsClampedToAReadableRange() {
        var scale = ManeuverPreviewScaleState()
        scale.preserve(currentDistance: 1, baseDistance: 1_000)
        XCTAssertEqual(scale.factor, ManeuverPreviewScaleState.minimumFactor, accuracy: 0.0001)
        scale.preserve(currentDistance: 100_000, baseDistance: 1_000)
        XCTAssertEqual(scale.factor, ManeuverPreviewScaleState.maximumFactor, accuracy: 0.0001)

        let tooClose = scale.distance(defaultDistance: 400, framingRadius: 200, mode: .driving)
        XCTAssertGreaterThanOrEqual(tooClose, 380, "Complex junction framing must stay readable")
        scale.reset()
        XCTAssertFalse(scale.isManualScale)
        XCTAssertEqual(scale.distance(defaultDistance: 450, framingRadius: 20, mode: .driving),
                       450, accuracy: 0.1)
    }

    func testWalkingPreviewUsesWalkingScaleBounds() {
        var scale = ManeuverPreviewScaleState()
        scale.preserve(currentDistance: 300, baseDistance: 600)
        let distance = scale.distance(defaultDistance: 600, framingRadius: 30, mode: .walking)
        XCTAssertEqual(distance, 300, accuracy: 0.1)
        XCTAssertLessThanOrEqual(distance, 1_400)
    }

    func testTransitionPolicyIsNearbyAnimatedAndFarOrReducedMotionImmediate() {
        XCTAssertEqual(ManeuverPreviewTransition.resolve(distanceMeters: 80, reduceMotion: false),
                       .animated(ManeuverPreviewTransition.nearbyDuration))
        XCTAssertEqual(ManeuverPreviewTransition.resolve(distanceMeters: 4_000, reduceMotion: false),
                       .immediate)
        XCTAssertEqual(ManeuverPreviewTransition.resolve(distanceMeters: 80, reduceMotion: true),
                       .immediate)
        XCTAssertEqual(ManeuverPreviewTransition.resolve(distanceMeters: .nan, reduceMotion: false),
                       .immediate)
    }

    func testCameraDistanceDerivesFromAltitudeAndPitch() {
        XCTAssertEqual(NavigationCameraController.cameraDistance(altitude: 1_000, pitch: 0) ?? 0,
                       1_000, accuracy: 0.1)
        XCTAssertEqual(NavigationCameraController.cameraDistance(altitude: 1_000, pitch: 60) ?? 0,
                       2_000, accuracy: 0.5)
        XCTAssertNil(NavigationCameraController.cameraDistance(altitude: 0, pitch: 0))
        XCTAssertNil(NavigationCameraController.cameraDistance(altitude: .nan, pitch: 0))
    }

    // MARK: - Selection sequence

    func testTenConsecutiveSwipesSelectLatestManeuverAndBackwardExitsCleanly() {
        let routeID = UUID()
        let maneuvers = (0..<12).map { index in
            makeManeuver(index: index, routeID: routeID)
        }
        var controller = ManeuverPreviewController()
        var selected: NavigationManeuver?
        for _ in 0..<10 {
            selected = controller.stepForward(maneuvers: maneuvers, routeID: routeID)
        }
        XCTAssertEqual(controller.previewedManeuverID, maneuvers[10].id)
        XCTAssertEqual(selected?.id, maneuvers[10].id)
        XCTAssertEqual(controller.activeIndex(in: maneuvers), 10)

        for _ in 0..<10 {
            _ = controller.stepBackward(maneuvers: maneuvers, routeID: routeID)
        }
        XCTAssertFalse(controller.isPreviewing, "Stepping back to the live maneuver exits preview")
        XCTAssertNil(controller.previewedManeuverID)
    }

    func testPreviewValidateRejectsRouteChangeAndPassedManeuver() {
        let routeID = UUID()
        let maneuvers = (0..<4).map { makeManeuver(index: $0, routeID: routeID) }
        var controller = ManeuverPreviewController()
        _ = controller.stepForward(maneuvers: maneuvers, routeID: routeID)
        _ = controller.stepForward(maneuvers: maneuvers, routeID: routeID)
        XCTAssertEqual(controller.previewedManeuverID, maneuvers[2].id)

        XCTAssertEqual(controller.validate(routeID: UUID(), maneuvers: maneuvers), .routeRecalculated)
        XCTAssertFalse(controller.isPreviewing)

        _ = controller.stepForward(maneuvers: maneuvers, routeID: routeID)
        _ = controller.stepForward(maneuvers: maneuvers, routeID: routeID)
        XCTAssertEqual(controller.validate(routeID: routeID, maneuvers: Array(maneuvers.prefix(2))),
                       .maneuverPassed)
        XCTAssertFalse(controller.isPreviewing)
    }

    func testPreviewExitClearsInteractionAndSelection() {
        let routeID = UUID()
        let maneuvers = (0..<4).map { makeManeuver(index: $0, routeID: routeID) }
        var controller = ManeuverPreviewController()
        _ = controller.stepForward(maneuvers: maneuvers, routeID: routeID)
        controller.setInteracting(true)
        controller.exit()
        XCTAssertFalse(controller.isPreviewing)
        XCTAssertFalse(controller.state.isInteracting)
        XCTAssertNil(controller.state.activeRouteID)
    }

    // MARK: - Snapshot index

    func testPreviewIndexCachesSequenceAndCameraTargetsUntilIdentityChanges() throws {
        let fixture = try makeFixture(stepCount: 5)
        let index = ManeuverPreviewIndex()
        var presentCount = 0

        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                   topologyStamp: 0, roadEnabled: true, present: { maneuver in
                                       presentCount += 1
                                       return maneuver
                                   }))
        XCTAssertGreaterThan(presentCount, 1)
        let builtCount = presentCount

        XCTAssertFalse(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                    legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                    topologyStamp: 0, roadEnabled: true, present: { maneuver in
                                        presentCount += 1
                                        return maneuver
                                    }))
        XCTAssertEqual(presentCount, builtCount, "Ordinary body evaluation must reuse snapshots")

        let id = try XCTUnwrap(index.maneuvers.first?.id)
        let hitsBefore = index.metrics.targetHits
        _ = index.target(for: id)
        _ = index.target(for: id)
        _ = index.target(for: id)
        XCTAssertGreaterThanOrEqual(index.metrics.targetHits, hitsBefore + 2)
        XCTAssertEqual(index.metrics.rebuilds, 1)

        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                   topologyStamp: 42, roadEnabled: true, present: { maneuver in
                                       presentCount += 1
                                       return maneuver
                                   }))
        XCTAssertGreaterThan(presentCount, builtCount, "Topology arrival rebuilds resolved snapshots")
    }

    func testPreviewIndexRebuildsForRouteLegAndCurrentManeuverChanges() throws {
        let fixture = try makeFixture(stepCount: 4, legCount: 2)
        let index = ManeuverPreviewIndex()
        let present: (NavigationManeuver) -> NavigationManeuver = { $0 }

        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                   topologyStamp: 0, roadEnabled: true, present: present))
        XCTAssertTrue(index.update(routeID: UUID(), geometry: fixture.geometry,
                                   legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                   topologyStamp: 0, roadEnabled: true, present: present))
        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 1, currentOffset: fixture.legBoundary,
                                   currentManeuverID: nil, topologyStamp: 0, roadEnabled: true, present: present))
        let current = try XCTUnwrap(index.maneuvers.first?.id)
        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 1, currentOffset: fixture.legBoundary,
                                   currentManeuverID: current, topologyStamp: 0, roadEnabled: true, present: present))
        XCTAssertEqual(index.metrics.rebuilds, 4)
    }

    func testLateLaneAndSignboardMetadataAppearsOnTheNextRebuild() throws {
        let fixture = try makeFixture(stepCount: 3)
        let index = ManeuverPreviewIndex()
        var enrich = false
        let lanes = LaneGuidance(
            lanesInTravelOrder: [.init(allowed: [.left], recommended: true)],
            approachBearingDegrees: 0,
            appliesBeforeMeters: nil,
            source: "test"
        )
        let signpost = RouteSignpost(exitNumber: "12", branchNames: ["Brno"],
                                     towardNames: ["Praha"], roadNumbers: ["D1"])

        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                   topologyStamp: 0, roadEnabled: true, present: { maneuver in
                                       guard enrich else { return maneuver }
                                       var updated = maneuver
                                       updated.lanes = lanes
                                       updated.signpost = signpost
                                       return updated
                                   }))
        let id = try XCTUnwrap(index.maneuvers.first?.id)
        XCTAssertNil(index.maneuver(for: id)?.lanes)
        XCTAssertNil(index.maneuver(for: id)?.signpost)

        enrich = true
        XCTAssertTrue(index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                                   legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                                   topologyStamp: 1, roadEnabled: true, present: { maneuver in
                                       var updated = maneuver
                                       updated.lanes = lanes
                                       updated.signpost = signpost
                                       return updated
                                   }))
        XCTAssertEqual(index.maneuver(for: id)?.lanes, lanes)
        XCTAssertEqual(index.maneuver(for: id)?.signpost, signpost)
    }

    func testRoundaboutPreviewTargetUsesExistingRouteGeometry() throws {
        let fixture = try makeFixture(stepCount: 5)
        guard let roundabout = fixture.geometry.legs.first?.maneuvers.first(where: { $0.offset > 80 }) else {
            XCTFail("Fixture must contain a resolvable maneuver")
            return
        }
        var preview = roundabout
        preview.kind = .roundabout
        let target = ManeuverPreviewController.cameraTarget(for: preview, geometry: fixture.geometry)
        XCTAssertEqual(target.maneuverID, preview.id)
        XCTAssertEqual(target.focusPoint, preview.location)
        XCTAssertGreaterThanOrEqual(target.framingPoints.count, 2)
        XCTAssertNotNil(target.approachBearing)
    }

    func testIndexTargetCacheStaysBounded() throws {
        let fixture = try makeFixture(stepCount: 18)
        guard fixture.geometry.legs.first?.maneuvers.count ?? 0 > 12 else {
            XCTFail("Fixture must expose more than 12 maneuvers")
            return
        }
        let index = ManeuverPreviewIndex()
        index.update(routeID: fixture.routeID, geometry: fixture.geometry,
                     legIndex: 0, currentOffset: 0, currentManeuverID: nil,
                     topologyStamp: 0, roadEnabled: true, present: { $0 })
        for maneuver in index.maneuvers {
            _ = index.target(for: maneuver.id)
        }
        XCTAssertLessThanOrEqual(index.metrics.cachedTargets, 12)
    }

    func testPreviewMarkerUpdatePreservesRouteOverlayIdentity() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let start = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let end = GeoPoint(latitude: 49.6010, longitude: 17.2700)!
        var content = RouteMapContent(
            paths: [.init(id: UUID(), geometry: [[start, end]], style: .driving)],
            markers: []
        )
        manager.update(on: map, content: content, mapStyle: .standard, provider: .valhalla,
                       trafficState: .disabled, trafficSource: .none)
        let overlayIdentities = map.overlays.map { ObjectIdentifier($0 as AnyObject) }
        XCTAssertFalse(overlayIdentities.isEmpty)

        content.markers = [
            RouteMapMarker(point: start, title: "Preview",
                           kind: .maneuverPreview(kind: .left, exitNumber: nil))
        ]
        manager.update(on: map, content: content, mapStyle: .standard, provider: .valhalla,
                       trafficState: .disabled, trafficSource: .none)
        XCTAssertEqual(map.overlays.map { ObjectIdentifier($0 as AnyObject) }, overlayIdentities,
                       "A preview selection must not recreate the active route overlays")
        XCTAssertEqual(map.annotations.compactMap { $0 as? RouteMarkerAnnotation }.count, 1)
    }

    // MARK: - Helpers

    private func baseFrame(point: GeoPoint) -> NavigationCameraFrame {
        NavigationCameraFrame(point: point, heading: 0, speed: 10, maneuverDistance: 200,
                              walking: false, follows: false, pitch: false, autoZoom: true,
                              fresh: true, renderMotion: true)
    }

    private func makeManeuver(index: Int, routeID: UUID) -> NavigationManeuver {
        let point = GeoPoint(latitude: 49.59 + Double(index) * 0.001,
                             longitude: 17.25 + Double(index) * 0.001)!
        let step = RouteManeuver(instruction: "Turn \(index) onto Road \(index)",
                                 notice: nil, distance: 100, geometry: [point, point])
        return NavigationManeuver(routeID: routeID, legIndex: 0, stepIndex: index, step: step,
                                  location: point, offset: Double(index) * 100,
                                  kind: index.isMultiple(of: 2) ? .left : .right,
                                  confidence: .confirmed, exitNumber: nil, roadName: nil,
                                  roadRef: nil, signpost: nil, lanes: nil)
    }

    private func makeFixture(stepCount: Int, legCount: Int = 1) throws -> (routeID: UUID, geometry: RouteGeometryIndex, legBoundary: Double) {
        let routeID = UUID()
        var legs: [RouteLeg] = []
        var globalPointIndex = 0
        for legIndex in 0..<legCount {
            let points = (0...stepCount).map { index -> GeoPoint in
                let east = Double(globalPointIndex + index) * 120
                return GeoPoint(latitude: 49.59 + (index.isMultiple(of: 2) ? 80 : 0) / 111_195,
                                longitude: 17.25 + east / (111_195 * cos(49.59 * .pi / 180)))!
            }
            let steps = (1...stepCount).map { stepIndex -> RouteManeuver in
                let instruction = "Turn left onto Leg \(legIndex) Road \(stepIndex)"
                var step = RouteManeuver(instruction: instruction, notice: nil,
                                         distance: 120, geometry: [points[stepIndex - 1], points[stepIndex]],
                                         source: .fixture)
                step.structuredKind = .left
                step.maneuverPoint = points[stepIndex]
                return step
            }
            let distance = zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
            let option = LegOption(name: "", distance: distance, duration: distance / 12,
                                   geometry: points, steps: steps, notices: [],
                                   tolls: .unavailable, highways: .unavailable)
            let start = Date(timeIntervalSince1970: 1_700_000_000 + Double(legIndex) * 600)
            legs.append(RouteLeg(index: legIndex, option: option, departure: start,
                                 arrival: start.addingTimeInterval(option.duration)))
            globalPointIndex += stepCount
        }
        let geometry = try XCTUnwrap(RouteGeometryIndex(RouteAlternative(legs: legs)))
        let boundary = geometry.legs.first?.to ?? 0
        return (routeID, geometry, boundary)
    }
}
