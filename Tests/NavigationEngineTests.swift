import XCTest
@testable import NovaMaps

final class NavigationEngineTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 10_000)

    func testProjectionAndDateLineGeometry() throws {
        let start = point(0, 179.999)
        let end = point(0, -179.999)
        let middle = point(0.0001, 180)
        let projected = NavigationMath.project(middle, from: start, to: end)
        XCTAssertEqual(projected.fraction, 0.5, accuracy: 0.001)
        XCTAssertEqual(projected.distance, 11.12, accuracy: 0.2)
        let index = try XCTUnwrap(RouteGeometryIndex(route([[start, end]])))
        XCTAssertEqual(index.length, 222.6, accuracy: 3)
        XCTAssertEqual(abs(try XCTUnwrap(index.position(at: index.length / 2)).longitude), 180, accuracy: 0.0001)
    }

    func testMatchingFavorsHeadingAndContinuityAtCrossing() throws {
        let a = point(49, 17)
        let cross = point(49, 17.002)
        let b = point(49, 17.004)
        let north = point(49.003, 17.004)
        let crossNorth = point(49.003, 17.002)
        let crossSouth = point(48.999, 17.002)
        let index = try XCTUnwrap(RouteGeometryIndex(route([[a, cross, b, north, crossNorth, cross, crossSouth]])))
        let profile = NavigationProfile(mode: .driving)
        let before = fix(point(49, 17.0016), speed: 9, course: 90)
        let first = try XCTUnwrap(index.match(filtered(before), leg: 0, previous: nil, elapsed: 0, profile: profile))
        let second = try XCTUnwrap(index.match(filtered(fix(cross, speed: 9, course: 90)),
                                              leg: 0, previous: first, elapsed: 3, profile: profile))
        XCTAssertTrue(second.reliable)
        XCTAssertLessThan(second.offset, 190)
        XCTAssertEqual(second.bearing, 90, accuracy: 2)
    }

    func testParallelGeometryDoesNotJumpToLaterPass() throws {
        let a = point(49, 17)
        let b = point(49, 17.007)
        let c = point(49.00012, 17.007)
        let d = point(49.00012, 17)
        let index = try XCTUnwrap(RouteGeometryIndex(route([[a, b, c, d]])))
        let previous = try XCTUnwrap(index.match(filtered(fix(point(49, 17.002), speed: 8, course: 90)),
                                                 leg: 0, previous: nil, elapsed: 0, profile: .init(mode: .driving)))
        let next = try XCTUnwrap(index.match(filtered(fix(point(49.000101, 17.00215), speed: 8, course: 90)),
                                             leg: 0, previous: previous, elapsed: 2, profile: .init(mode: .driving)))
        XCTAssertLessThan(next.offset, 250)
    }

    func testFilterRejectsStaleInaccurateJumpsAndForeignSources() throws {
        let first = point(49, 17)
        let distant = point(50, 18)
        let profile = NavigationProfile(mode: .driving)
        var filter = NavigationLocationFilter()
        XCTAssertNil(filter.accept(fix(first, offset: -30), now: now, profile: profile, simulation: false))
        XCTAssertNil(filter.accept(fix(first, accuracy: 120), now: now, profile: profile, simulation: false))
        XCTAssertNil(filter.accept(fix(first, simulated: true), now: now, profile: profile, simulation: false))
        let usable = try XCTUnwrap(filter.accept(fix(first, speed: -1), now: now, profile: profile, simulation: false))
        XCTAssertNil(usable.speed)
        XCTAssertNil(filter.accept(fix(distant, offset: 2, speed: 8), now: now.addingTimeInterval(2),
                                   profile: profile, simulation: false))
        XCTAssertFalse(filter.isStale(at: now.addingTimeInterval(4), profile: profile))
        XCTAssertTrue(filter.isStale(at: now.addingTimeInterval(20), profile: profile))
    }

    func testHeadingRemainsStableWhileStoppedAndWrapsNorth() {
        let profile = NavigationProfile(mode: .driving)
        var heading = NavigationHeading()
        let position = point(49, 17)
        XCTAssertEqual(heading.resolve(filtered(fix(position, speed: 8, course: 359)), matchedBearing: nil,
                                       profile: profile), 359)
        let turn = heading.resolve(filtered(fix(position, speed: 8, course: 1)), matchedBearing: nil,
                                   profile: profile)
        XCTAssertLessThan(abs(NavigationMath.delta(turn, 0)), 1.5)
        for compass in [43.0, 170, 270] {
            var stationary = fix(position, speed: 0, course: 180)
            stationary.compass = compass
            XCTAssertEqual(heading.resolve(filtered(stationary), matchedBearing: 120, profile: profile), turn)
        }
    }

    func testDeviationRequiresSustainedMovementAndAccuracy() {
        let profile = NavigationProfile(mode: .driving)
        let near = point(49, 17)
        var detector = DeviationDetector()
        for seconds in 0...8 {
            let frame = filtered(fix(near, offset: Double(seconds), accuracy: 40, speed: 12, course: 90))
            XCTAssertNil(detector.update(frame, match: nil, profile: profile))
        }
        for seconds in 9...14 {
            let frame = filtered(fix(near, offset: Double(seconds), speed: 0, course: 90))
            XCTAssertNil(detector.update(frame, match: nil, profile: profile))
        }
        for seconds in 15...19 {
            let frame = filtered(fix(near, offset: Double(seconds), speed: 10, course: 90))
            XCTAssertEqual(detector.update(frame, match: nil, profile: profile), seconds == 19 ? .offRoute : nil)
        }
    }

    func testOppositeRouteDirectionRequiresDecreasingProgress() {
        let position = point(49, 17)
        let profile = NavigationProfile(mode: .driving)
        var detector = DeviationDetector()
        for seconds in 0...5 {
            let frame = filtered(fix(position, offset: Double(seconds), speed: 8, course: 270))
            let match = NavigationMatch(point: position, offset: 300 - Double(seconds) * 8, distance: 5,
                                        bearing: 90, segment: 0, reliable: true)
            XCTAssertEqual(detector.update(frame, match: match, profile: profile),
                           seconds == 5 ? .oppositeDirection : nil)
        }
    }

    func testProgressManeuverAndETAUseProviderDistancesAndDuration() throws {
        let start = point(49, 17)
        let next = point(49, 17.002)
        let end = point(49, 17.003)
        let step = RouteManeuver(instruction: "Continue north", notice: nil, distance: 80, geometry: [next, end])
        let leg = option([start, next, end], duration: 180, distance: 300, steps: [step])
        let route = RouteAlternative(legs: [.init(index: 0, option: leg, departure: now, arrival: now)])
        let geometry = try XCTUnwrap(RouteGeometryIndex(route))
        var tracker = NavigationTracker(mode: .walking, index: geometry, targets: [.coordinate(end)])
        let halfway = try XCTUnwrap(geometry.position(at: geometry.length / 2))
        let update = try XCTUnwrap(tracker.receive(fix(halfway, speed: 1.8), now: now))
        let progress = try XCTUnwrap(update.progress)
        XCTAssertTrue(progress.reliable)
        XCTAssertEqual(progress.remainingDistance, 150, accuracy: 2)
        XCTAssertEqual(progress.remainingTime, 90, accuracy: 2)
        XCTAssertEqual(progress.eta.timeIntervalSince(now), 90, accuracy: 2)
        XCTAssertEqual(progress.current?.instruction, "Continue north")
    }

    func testConfirmedWaypointAndDestinationEachFireOnce() throws {
        let start = point(49, 17)
        let stop = point(49, 17.001)
        let end = point(49, 17.002)
        let index = try XCTUnwrap(RouteGeometryIndex(route([[start, stop], [stop, end]])))
        var tracker = NavigationTracker(mode: .walking, index: index, targets: [.coordinate(stop), .coordinate(end)])
        XCTAssertNil(tracker.receive(fix(stop, accuracy: 35, speed: 0), now: now)?.arrival)
        XCTAssertNil(tracker.receive(fix(stop, offset: 2, speed: 0), now: now.addingTimeInterval(2))?.arrival)
        XCTAssertEqual(tracker.receive(fix(stop, offset: 4, speed: 0), now: now.addingTimeInterval(4))?.arrival, .stop(0))
        XCTAssertNil(tracker.receive(fix(stop, offset: 6, speed: 0), now: now.addingTimeInterval(6))?.arrival)
        XCTAssertTrue(tracker.advance())
        XCTAssertFalse(tracker.advance())
        XCTAssertNil(tracker.receive(fix(end, offset: 30, speed: 0), now: now.addingTimeInterval(30))?.arrival)
        XCTAssertEqual(tracker.receive(fix(end, offset: 32, speed: 0), now: now.addingTimeInterval(32))?.arrival,
                       .destination)
    }

    func testFreeDriveAndSimulationUseIndependentRealInputs() {
        let location = point(49, 17)
        var free = NavigationTracker(mode: .driving)
        XCTAssertNil(free.receive(fix(location, simulated: true), now: now))
        let update = free.receive(fix(location, speed: 13), now: now)
        XCTAssertEqual(update?.speed, 13)
        XCTAssertNil(update?.progress)
        XCTAssertNil(update?.deviation)
        var simulation = NavigationTracker(mode: .walking, simulated: true)
        XCTAssertNil(simulation.receive(fix(location), now: now))
        XCTAssertNotNil(simulation.receive(fix(location, simulated: true), now: now))
    }

    func testVoiceDeduplicationAndRequestBackoff() {
        let position = point(49, 17)
        let step = RouteManeuver(instruction: "Turn right", notice: nil, distance: 0, geometry: [position])
        let route = UUID()
        let cue = ManeuverResolver.resolve(step, routeID: route, legIndex: 0, stepIndex: 0, location: position,
                                          offset: 30, shape: .init(angle: 90, circle: false), endsLeg: false, finalLeg: true)
        let progress = NavigationProgress(legIndex: 0, offset: 0, previousDistance: 0, remainingDistance: 500,
                                          remainingTime: 80, waypointTime: 80, eta: now, current: cue,
                                          following: nil, maneuverDistance: 30, waypoint: .coordinate(position),
                                          remainingStops: 0, reliable: true)
        var speech = NavigationCuePolicy()
        XCTAssertEqual(speech.cue(route: route, progress: progress, speed: 10, walking: false, mode: .full), "Turn right")
        XCTAssertNil(speech.cue(route: route, progress: progress, speed: 10, walking: false, mode: .full))
        XCTAssertNil(speech.cue(route: UUID(), progress: progress, speed: 10, walking: false, mode: .muted))
        var gate = NavigationRequestGate()
        XCTAssertTrue(gate.begin(at: now))
        XCTAssertFalse(gate.begin(at: now.addingTimeInterval(4)))
        gate.completed(at: now, failure: true, throttled: true)
        XCTAssertFalse(gate.begin(at: now.addingTimeInterval(89)))
        XCTAssertTrue(gate.begin(at: now.addingTimeInterval(90)))
    }

    func testFasterOfferRequiresFreshComparableBaseline() throws {
        let a = point(49, 17)
        let b = point(49, 17.009)
        let bend = point(49.002, 17.004)
        let base = route([[a, b]], duration: 600)
        let fast = route([[a, bend, b]], duration: 330)
        let index = try XCTUnwrap(RouteGeometryIndex(base))
        let targets = [RouteWaypoint.coordinate(b)]
        let offer = try XCTUnwrap(NavigationAlternativeComparator.offer(
            [base, fast], activeGeometry: index, offset: 0, targets: targets, origin: a, at: now, minimumSeconds: 240
        ))
        XCTAssertEqual(offer.route.id, fast.id)
        XCTAssertEqual(offer.secondsSaved, 270)
        XCTAssertTrue(offer.isFresh(at: now.addingTimeInterval(20), current: a))
        XCTAssertFalse(offer.isFresh(at: now.addingTimeInterval(60), current: a))
        XCTAssertNil(NavigationAlternativeComparator.offer([fast], activeGeometry: index, offset: 0,
                                                           targets: targets, origin: a, at: now, minimumSeconds: 240))
    }

    @MainActor
    func testRecoveryIsOptInAndExpiresAndClears() async throws {
        let suite = "navigation-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = NavigationSessionStore(defaults: defaults)
        let point = point(49, 17)
        var live = RoutePlanningSession.currentWaypoint()
        live.point = point
        store.store([live], mode: .driving, preferences: .init(), stoppedAtWaypoint: false, now: now)
        XCTAssertNil(store.read(now: now))
        store.store([.coordinate(point)], mode: .walking, preferences: .init(), stoppedAtWaypoint: true, now: now)
        XCTAssertEqual(store.read(now: now)?.mode, .walking)
        XCTAssertEqual(store.read(now: now)?.waypoints.count, 1)
        XCTAssertNil(store.read(now: now.addingTimeInterval(45_000)))
        store.store([.coordinate(point)], mode: .driving, preferences: .init(), stoppedAtWaypoint: false, now: now)
        store.clear()
        XCTAssertNil(store.read(now: now))
    }

    @MainActor
    func testSessionStartsFromGPSAndReplansInTheOriginalStopOrder() async throws {
        let provider = SessionRoutingDouble()
        let location = SessionLocationDouble()
        let (session, suite) = makeSession(provider: provider, location: location)
        defer { session.end(); session.store.defaults.removePersistentDomain(forName: suite) }
        let start = point(49, 17)
        let actual = point(49, 16.996)
        let stop = point(49, 17.004)
        let end = point(49, 17.006)
        let plan = plan([[start, stop], [stop, end]])
        session.begin(plan)
        XCTAssertEqual(session.state, .preparing)
        XCTAssertNil(session.frame)
        XCTAssertTrue(location.running)
        session.receive(liveFix(actual, accuracy: 40, time: Date().addingTimeInterval(-1)))
        XCTAssertEqual(session.state, .preparing)
        session.receive(liveFix(actual))
        XCTAssertEqual(session.state, .startMismatch)
        XCTAssertEqual(session.frame?.raw, actual)
        XCTAssertTrue(provider.requests.isEmpty)

        session.replanFromHere()
        try await waitUntil { session.state != .recalculating }
        XCTAssertEqual(session.state, .navigating)
        XCTAssertEqual(provider.requests.map(\.start), [actual, stop])
        XCTAssertEqual(provider.requests.map(\.end), [stop, end])
        XCTAssertEqual(provider.requests.map(\.mode), [.driving, .driving])
        XCTAssertEqual(session.remainingTargets.map(\.point), [stop, end])
        XCTAssertNotNil(session.store.read())
    }

    @MainActor
    func testEditingKeepsStopOrderAndFailedSkipKeepsCurrentRoute() async throws {
        let start = point(49, 17)
        let stop = point(49, 17.004)
        let end = point(49, 17.008)
        let inserted = point(49, 17.002)
        let itinerary = plan([[start, stop], [stop, end]])
        let provider = SessionRoutingDouble()
        let (session, suite) = makeSession(provider: provider)
        defer { session.end(); session.store.defaults.removePersistentDomain(forName: suite) }
        session.begin(itinerary)
        session.receive(liveFix(start))
        XCTAssertEqual(session.state, .navigating)
        provider.waitForResponse = true
        session.addStop(.coordinate(inserted), before: 0)
        try await waitUntil { provider.hasResponse }
        XCTAssertTrue(session.routeEditPending)
        XCTAssertEqual(session.state, .navigating)
        XCTAssertEqual(session.remainingTargets.map(\.point), [stop, end])
        provider.waitForResponse = false
        provider.release()
        try await waitUntil { !session.routeEditPending }
        XCTAssertEqual(session.remainingTargets.map(\.point), [inserted, stop, end])
        XCTAssertEqual(provider.requests.map(\.end), [inserted, stop, end])

        let failing = SessionRoutingDouble()
        failing.issue = .offline
        let (other, otherSuite) = makeSession(provider: failing)
        defer { other.end(); other.store.defaults.removePersistentDomain(forName: otherSuite) }
        other.begin(itinerary)
        other.receive(liveFix(start))
        let oldRoute = other.routeID
        other.skipWaypoint()
        try await waitUntil { !other.routeEditPending }
        XCTAssertEqual(failing.requests.map(\.end), [end])
        XCTAssertEqual(other.message, .offline)
        XCTAssertEqual(other.state, .navigating)
        XCTAssertEqual(other.routeID, oldRoute)
        XCTAssertEqual(other.remainingTargets.map(\.point), [stop, end])
        XCTAssertTrue(other.skippedTargets.isEmpty)
        XCTAssertTrue(other.completedTargets.isEmpty)
        XCTAssertTrue(other.store.read()?.skippedWaypoints?.isEmpty ?? true)
        XCTAssertFalse(other.needsRefresh)
    }

    @MainActor
    func testCancelPendingEditKeepsAcceptedRouteAndIgnoresLateResponse() async throws {
        let start = point(49, 17)
        let stop = point(49, 17.004)
        let end = point(49, 17.008)
        let inserted = point(49, 17.002)
        let itinerary = plan([[start, stop], [stop, end]])
        let provider = SessionRoutingDouble()
        let (session, suite) = makeSession(provider: provider)
        defer {
            provider.release()
            session.end()
            session.store.defaults.removePersistentDomain(forName: suite)
        }
        session.begin(itinerary)
        session.receive(liveFix(start))
        XCTAssertEqual(session.state, .navigating)
        let acceptedRouteID = session.routeID
        let acceptedTargets = session.remainingTargets.map(\.point)

        provider.waitForResponse = true
        session.addStop(.coordinate(inserted), before: 0)
        try await waitUntil { provider.hasResponse }
        XCTAssertTrue(session.routeEditPending)
        XCTAssertEqual(session.state, .navigating)
        XCTAssertEqual(session.remainingTargets.map(\.point), acceptedTargets)

        session.cancelPendingRouteRequest()
        XCTAssertFalse(session.routeEditPending)
        XCTAssertEqual(session.state, .navigating)
        XCTAssertEqual(session.routeID, acceptedRouteID)
        XCTAssertEqual(session.remainingTargets.map(\.point), acceptedTargets)

        provider.waitForResponse = false
        provider.release()
        try await waitUntil { provider.didReturn }
        try await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(session.routeID, acceptedRouteID)
        XCTAssertEqual(session.remainingTargets.map(\.point), acceptedTargets)
        XCTAssertFalse(session.routeEditPending)
    }

    @MainActor
    func testCancelledReplacementCannotReopenAnEndedSession() async throws {
        let provider = SessionRoutingDouble()
        provider.waitForResponse = true
        let location = SessionLocationDouble()
        let (session, suite) = makeSession(provider: provider, location: location)
        defer {
            provider.release()
            session.end()
            session.store.defaults.removePersistentDomain(forName: suite)
        }
        let start = point(49, 17)
        let end = point(49, 17.008)
        session.begin(plan([[start, end]]))
        session.receive(liveFix(start))
        session.replanFromHere()
        try await waitUntil { provider.hasResponse }
        session.end()
        provider.release()
        try await waitUntil { provider.didReturn }
        XCTAssertEqual(session.state, .ended)
        XCTAssertNil(session.geometry)
        XCTAssertNil(session.store.read())
        XCTAssertFalse(location.running)
    }

    @MainActor
    func testRecoveryAndFreeDriveUseFreshLocationInSeparateSessions() async throws {
        let provider = SessionRoutingDouble()
        let location = SessionLocationDouble()
        let suite = "navigation-session.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let start = point(49, 17)
        let end = point(49, 17.008)
        NavigationSessionStore(defaults: defaults).store([.coordinate(end)], mode: .walking,
                                                        preferences: .init(), stoppedAtWaypoint: false)
        let session = NavigationSession(provider: provider, location: location, defaults: defaults)
        session.settings.value.voice = .muted
        defer { session.end() }
        XCTAssertNotNil(session.recovery)
        XCTAssertFalse(location.running)
        session.restore()
        XCTAssertTrue(location.running)
        XCTAssertTrue(provider.requests.isEmpty)
        session.receive(liveFix(start))
        try await waitUntil { session.state == .navigating }
        XCTAssertEqual(provider.requests.map(\.start), [start])
        XCTAssertEqual(provider.requests.map(\.end), [end])
        XCTAssertEqual(provider.requests.map(\.mode), [.walking])

        session.end()
        session.beginFreeDrive()
        session.receive(liveFix(start, speed: 14))
        XCTAssertEqual(session.state, .freeDrive)
        XCTAssertEqual(session.frame?.speed, 14)
        XCTAssertFalse(location.background)
        XCTAssertNil(session.progress)
        XCTAssertEqual(provider.requests.count, 1)
        session.tick(now: Date().addingTimeInterval(30))
        XCTAssertEqual(session.state, .gpsUnavailable)
    }

    @MainActor
    func testSimulationStopRequiresConfirmationOnlyWhenConfigured() {
        let start = point(49, 17)
        let stop = point(49, 17.004)
        let end = point(49, 17.008)
        let provider = SessionRoutingDouble()
        let (session, suite) = makeSession(provider: provider)
        defer { session.end(); session.store.defaults.removePersistentDomain(forName: suite) }

        for automatic in [false, true] {
            session.settings.value.continueAtStops = automatic
            session.beginSimulation(plan([[start, stop], [stop, end]]))
            session.receive(fix(stop, speed: 0), now: now)
            XCTAssertNil(session.frame)
            for seconds in [0.0, 2.0] {
                session.receive(fix(stop, offset: seconds, speed: 0, simulated: true),
                                now: now.addingTimeInterval(seconds))
            }
            XCTAssertEqual(session.remainingTargets.map(\.point), [end])
            XCTAssertNotNil(session.waypointReached)
            // Arrival never advances instantly, even when continueAtStops is enabled.
            XCTAssertEqual(session.state, .stoppedAtWaypoint)
            // Stationary drift alone is not departure evidence.
            session.receive(fix(stop, offset: 3, speed: 0, simulated: true),
                            now: now.addingTimeInterval(3))
            XCTAssertEqual(session.state, .stoppedAtWaypoint)

            let departing = (1...6).map { step in
                point(49, 17.004 + 0.0006 * Double(step))
            }
            for (step, position) in departing.enumerated() {
                let seconds = 10 + Double(step) * 2
                session.receive(fix(position, offset: seconds, accuracy: 5, speed: 8,
                                    simulated: true),
                                now: now.addingTimeInterval(seconds))
            }
            if automatic {
                // Six distinct reliable fixes over ten seconds outside the stop radius.
                XCTAssertEqual(session.state, .simulation)
            } else {
                XCTAssertEqual(session.state, .stoppedAtWaypoint)
                session.continueFromWaypoint()
                XCTAssertEqual(session.state, .simulation)
            }
            XCTAssertNil(session.store.read())
        }
        XCTAssertTrue(provider.requests.isEmpty)
    }

    @MainActor
    func testExplicitStayOverridesAutomaticContinuation() {
        let start = point(49, 17)
        let stop = point(49, 17.004)
        let end = point(49, 17.008)
        let (session, suite) = makeSession(provider: SessionRoutingDouble())
        defer { session.end(); session.store.defaults.removePersistentDomain(forName: suite) }
        session.settings.value.continueAtStops = true
        session.beginSimulation(plan([[start, stop], [stop, end]]))
        for seconds in [0.0, 2.0] {
            session.receive(fix(stop, offset: seconds, speed: 0, simulated: true),
                            now: now.addingTimeInterval(seconds))
        }
        XCTAssertEqual(session.state, .stoppedAtWaypoint)
        session.stayAtWaypoint()
        XCTAssertEqual(session.state, .paused)
        XCTAssertTrue(session.stayedAtWaypoint)
        for (step, position) in (1...6).map({ point(49, 17.004 + 0.0006 * Double($0)) }).enumerated() {
            let seconds = 10 + Double(step) * 2
            session.receive(fix(position, offset: seconds, accuracy: 5, speed: 8, simulated: true),
                            now: now.addingTimeInterval(seconds))
        }
        XCTAssertEqual(session.state, .paused)
        session.continueAfterStay()
        XCTAssertEqual(session.state, .simulation)
    }

    @MainActor
    func testEndingFreeDriveOrSimulationKeepsAnUnfinishedGuidedTrip() {
        let suite = "navigation-session.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let destination = point(49, 17.008)
        NavigationSessionStore(defaults: defaults).store([.coordinate(destination)], mode: .walking,
                                                        preferences: .init(), stoppedAtWaypoint: false)
        let session = NavigationSession(provider: SessionRoutingDouble(), location: SessionLocationDouble(),
                                        defaults: defaults)
        session.beginFreeDrive()
        session.end()
        XCTAssertEqual(session.store.read()?.mode, .walking)
        session.beginSimulation(plan([[point(49, 17), destination]]))
        session.end()
        XCTAssertEqual(session.recovery?.mode, .walking)
    }

    private func point(_ lat: Double, _ lon: Double) -> GeoPoint {
        GeoPoint(latitude: lat, longitude: lon)!
    }

    private func fix(_ point: GeoPoint, offset: Double = 0, accuracy: Double = 5, speed: Double = 8,
                     course: Double = 90, simulated: Bool = false) -> NavigationFix {
        NavigationFix(point: point, time: now.addingTimeInterval(offset), accuracy: accuracy, speed: speed,
                      speedAccuracy: 1, course: course, courseAccuracy: 5, compass: 100, simulated: simulated)
    }

    private func filtered(_ input: NavigationFix) -> FilteredNavigationFix {
        FilteredNavigationFix(raw: input, point: input.point, speed: input.speed, course: input.course)
    }

    private func option(_ points: [GeoPoint], duration: Double, distance: Double,
                        steps: [RouteManeuver] = []) -> LegOption {
        LegOption(name: "", distance: distance, duration: duration, geometry: points, steps: steps,
                  notices: [], tolls: .unavailable, highways: .unavailable)
    }

    private func route(_ paths: [[GeoPoint]], duration: Double = 100) -> RouteAlternative {
        let legs = paths.enumerated().map { index, points in
            let length = zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
            return RouteLeg(index: index, option: option(points, duration: duration, distance: length),
                            departure: now, arrival: now.addingTimeInterval(duration))
        }
        return RouteAlternative(legs: legs)
    }

    private func plan(_ paths: [[GeoPoint]]) -> NavigationRoute {
        let waypoints = [paths[0][0]] + paths.compactMap(\.last)
        return NavigationRoute(alternative: route(paths), waypoints: waypoints.map { .coordinate($0) },
                               mode: .driving, preferences: .init(), calculatedAt: Date(), schedule: .now)
    }

    private func liveFix(_ point: GeoPoint, accuracy: Double = 5, speed: Double = 0,
                         time: Date = Date()) -> NavigationFix {
        NavigationFix(point: point, time: time, accuracy: accuracy, speed: speed, speedAccuracy: 1,
                      course: 90, courseAccuracy: 5, compass: 90, simulated: false)
    }

    @MainActor
    private func makeSession(provider: SessionRoutingDouble, location: SessionLocationDouble? = nil)
        -> (NavigationSession, String) {
        let suite = "navigation-session.\(UUID().uuidString)"
        let session = NavigationSession(provider: provider, location: location ?? SessionLocationDouble(),
                                        defaults: UserDefaults(suiteName: suite)!)
        session.settings.value.voice = .muted
        return (session, suite)
    }

    @MainActor
    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("The navigation session did not finish its expected transition")
    }
}

@MainActor
private final class SessionRoutingDouble: RoutingProvider {
    private(set) var requests: [LegRequest] = []
    private var response: CheckedContinuation<Void, Never>?
    private(set) var didReturn = false
    var issue: RoutingIssue?
    var waitForResponse = false
    var hasResponse: Bool { response != nil }

    func options(for request: LegRequest) async throws -> [LegOption] {
        requests.append(request)
        if waitForResponse { await withCheckedContinuation { response = $0 } }
        didReturn = true
        if let issue { throw issue }
        return [LegOption(name: "", distance: request.start.distance(to: request.end), duration: 120,
                          geometry: [request.start, request.end], steps: [], notices: [],
                          tolls: .unavailable, highways: .unavailable)]
    }

    func release() {
        response?.resume()
        response = nil
    }
}

@MainActor
private final class SessionLocationDouble: NavigationLocationSource {
    var onFix: ((NavigationFix) -> Void)?
    var onAccessChanged: (() -> Void)?
    var denied = false
    var approximate = false
    private(set) var running = false
    private(set) var background = false

    func start(mode: RouteMode, background: Bool) {
        running = true
        self.background = background
    }

    func setForeground(_ active: Bool) {}
    func updateBackground(_ background: Bool) { self.background = background }
    func stop() { running = false }
}
