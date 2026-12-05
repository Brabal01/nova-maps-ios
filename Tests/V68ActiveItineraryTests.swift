import XCTest
@testable import NovaMaps

@MainActor
final class V68ActiveItineraryTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testActiveScheduleIncludesVisitWaitingAndHardConflicts() throws {
        let start = now
        var stop = RouteWaypoint.coordinate(point(49.1, 17.1), title: "Stop")
        stop.plannedVisitSeconds = 15 * 60
        stop.timeWindow = .after(start.addingTimeInterval(20 * 60))
        var destination = RouteWaypoint.coordinate(point(49.2, 17.2), title: "Destination")
        destination.timeWindow = .before(start.addingTimeInterval(5 * 60), hard: true)

        let schedule = try XCTUnwrap(ActiveItineraryScheduleProjector.project(
            remaining: [stop, destination],
            legDurations: [10 * 60, 15 * 60],
            departure: start
        ))
        XCTAssertEqual(schedule.stops.count, 2)
        XCTAssertEqual(schedule.stops[0].arrival, start.addingTimeInterval(10 * 60))
        XCTAssertEqual(schedule.stops[0].waiting, 10 * 60)
        XCTAssertEqual(schedule.stops[0].plannedVisit, 15 * 60)
        XCTAssertEqual(schedule.finalArrival, start.addingTimeInterval(50 * 60))
        XCTAssertTrue(schedule.hasHardConflicts)
        XCTAssertEqual(schedule.hardConflicts.first?.waypointID, destination.id)
    }

    func testMatrixInsertionChoosesDirectedBestPosition() throws {
        let origin = point(49.0, 17.0)
        let stop = RouteWaypoint.coordinate(point(49.01, 17.01), title: "Stop")
        let destination = RouteWaypoint.coordinate(point(49.02, 17.02), title: "Destination")
        let candidate = RouteWaypoint.coordinate(point(49.005, 17.005), title: "Candidate")
        let points = [origin, try XCTUnwrap(stop.point), try XCTUnwrap(destination.point),
                      try XCTUnwrap(candidate.point)]
        let durations: [[TimeInterval?]] = [
            [0, 100, 200, 70],
            [100, 0, 100, 60],
            [200, 100, 0, 400],
            [70, 60, 400, 0]
        ]
        let distances: [[Double?]] = [
            [0, 1_000, 2_000, 700],
            [1_000, 0, 1_000, 600],
            [2_000, 1_000, 0, 4_000],
            [700, 600, 4_000, 0]
        ]
        let matrix = TravelTimeMatrix(points: points, durations: durations, distances: distances,
                                      provider: .valhalla, isStaticEstimate: true,
                                      generatedAt: now)
        let recommendation = try XCTUnwrap(NavigationInsertionPlanner.bestMatrixInsertion(
            candidate: candidate, remaining: [stop, destination], matrix: matrix,
            departure: now
        ))
        XCTAssertEqual(recommendation.index, 0)
        XCTAssertEqual(recommendation.additionalDrivingTime, 30)
        XCTAssertEqual(recommendation.additionalDistance, 300)
        XCTAssertEqual(recommendation.method, .matrix)
        XCTAssertTrue(recommendation.isTimeOptimal)
        XCTAssertEqual(recommendation.finalArrival, now.addingTimeInterval(230))
    }

    func testRecoveryPreservesCompletedAndSkippedIdentities() throws {
        let suite = "v68-recovery.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = NavigationSessionStore(defaults: defaults)
        let remaining = RouteWaypoint.coordinate(point(49.3, 17.3), title: "Remaining")
        var completed = RouteWaypoint.coordinate(point(49.1, 17.1), title: "Completed")
        completed.plannedVisitSeconds = 600
        let skipped = RouteWaypoint.coordinate(point(49.2, 17.2), title: "Skipped")

        store.store([remaining], arrived: completed, completed: [completed], skipped: [skipped], mode: .driving,
                    preferences: .init(), lifecycle: .stayingAtStop,
                    tripStartedAt: now, observedDistance: 1_200, now: now)
        let record = try XCTUnwrap(store.read(now: now))
        XCTAssertEqual(record.waypoints.count, 1)
        XCTAssertEqual(record.completedWaypoints?.first?.publicTitle, "Completed")
        XCTAssertEqual(record.completedWaypoints?.first?.plannedVisitSeconds, 600)
        XCTAssertEqual(record.skippedWaypoints?.first?.publicTitle, "Skipped")
        XCTAssertEqual(record.stayedAtWaypoint, true)
        XCTAssertEqual(record.tripStartedAt, now)
        XCTAssertEqual(record.observedDistance, 1_200)
    }

    func testParkingDetailsOnlyUseMappedValues() {
        let details = ParkingDetails(tags: [
            "fee": "yes",
            "charge": "2 EUR/h",
            "maxheight": "2.1",
            "capacity": "120",
            "access": "customers",
            "parking": "underground",
            "opening_hours": "24/7"
        ])
        XCTAssertEqual(details.fee, "yes")
        XCTAssertEqual(details.charge, "2 EUR/h")
        XCTAssertEqual(details.maximumHeight, "2.1")
        XCTAssertEqual(details.capacity, "120")
        XCTAssertEqual(details.access, "customers")
        XCTAssertEqual(details.parkingTypeTitle, "Underground parking")
        XCTAssertNotNil(details.openingHours)
        XCTAssertTrue(details.hasVerifiedDetails)

        let unknown = ParkingDetails(tags: [:])
        XCTAssertFalse(unknown.hasVerifiedDetails)
        XCTAssertNil(unknown.parkingTypeTitle)
        XCTAssertNil(unknown.openingHours)
    }

    func testTripHistoryIsOptInAndDeletable() throws {
        let suite = "v68-history.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = TripHistoryStore(defaults: defaults)
        let summary = makeSummary()
        XCTAssertFalse(store.historyEnabled)
        store.record(summary)
        XCTAssertTrue(store.records.isEmpty)

        store.historyEnabled = true
        store.record(summary)
        XCTAssertEqual(store.records.count, 1)
        store.remove(summary.id)
        XCTAssertTrue(store.records.isEmpty)
        store.record(summary)
        store.clear()
        XCTAssertTrue(store.records.isEmpty)
    }

    func testParkedCarPersistsLocallyAndCanBeRemoved() throws {
        let suite = "v68-parked.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = ParkedCarStore(defaults: defaults)
        let location = point(49.4, 17.4)
        store.save(point: location, title: "Garage", notes: "Level 2", floor: "2")
        XCTAssertEqual(store.location?.point, location)
        XCTAssertEqual(store.location?.floor, "2")

        let reloaded = ParkedCarStore(defaults: defaults)
        XCTAssertEqual(reloaded.location?.title, "Garage")
        XCTAssertEqual(reloaded.location?.notes, "Level 2")
        reloaded.update(notes: "Near lift", floor: "3")
        XCTAssertEqual(reloaded.location?.notes, "Near lift")
        reloaded.remove()
        XCTAssertNil(reloaded.location)
    }

    func testPresentationModeDefaultsToStandardAndPreservesToggles() throws {
        let suite = "v68-settings.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = NavigationSettings(defaults: defaults)
        XCTAssertEqual(settings.value.resolvedPresentationMode, .standard)
        settings.value.presentationMode = .advanced
        settings.value.automaticZoom = false

        let reloaded = NavigationSettings(defaults: defaults)
        XCTAssertEqual(reloaded.value.resolvedPresentationMode, .advanced)
        XCTAssertFalse(reloaded.value.automaticZoom)
    }

    func testUnfinishedDraftSnapshotRoundTripsRolesAndMetadata() throws {
        var stop = RouteWaypoint.coordinate(point(49.1, 17.1), title: "Stop")
        stop.plannedVisitSeconds = 900
        stop.isLocked = true
        let draft = RouteDraft(
            start: .coordinate(point(49.0, 17.0), title: "Start"),
            destination: .coordinate(point(49.2, 17.2), title: "Destination"),
            stops: [stop],
            mode: .driving,
            preferences: .init(avoidTolls: true),
            schedule: .depart(now),
            fixOrigin: false,
            fixDestination: true
        )
        let snapshot = try XCTUnwrap(RouteDraftSnapshot(draft))
        let restored = snapshot.draft
        XCTAssertEqual(restored.ordered.map(\.title), ["Start", "Stop", "Destination"])
        XCTAssertEqual(restored.stops.first?.plannedVisitSeconds, 900)
        XCTAssertEqual(restored.stops.first?.isLocked, true)
        XCTAssertFalse(restored.fixOrigin)
        XCTAssertTrue(restored.preferences.avoidTolls)

        let suite = "v68-draft.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = RouteDraftRecoveryStore(defaults: defaults)
        store.store(snapshot)
        XCTAssertEqual(store.read()?.ordered.map(\.title), ["Start", "Stop", "Destination"])
        store.clear()
        XCTAssertNil(store.read())
    }

    func testCompletedStopSurvivesRouteReplacement() async throws {
        let suite = "v68-completed.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let provider = ActiveItineraryRoutingDouble()
        let location = ActiveItineraryLocationDouble()
        let session = NavigationSession(provider: provider, location: location, defaults: defaults)
        session.settings.value.voice = .muted
        defer { session.end() }

        let liveNow = Date().addingTimeInterval(-12)
        let start = point(49.0, 17.0)
        let approach = NavigationMath.offset(start, bearingDegrees: 90, meters: 69)
        let stop = NavigationMath.offset(start, bearingDegrees: 90, meters: 80)
        let inserted = NavigationMath.offset(start, bearingDegrees: 90, meters: 125)
        let destination = NavigationMath.offset(start, bearingDegrees: 90, meters: 200)
        let route = NavigationRoute(
            alternative: alternative([[start, stop], [stop, destination]]),
            waypoints: [
                .coordinate(start, title: "Start"),
                .coordinate(stop, title: "Pushed"),
                .coordinate(destination, title: "Destination")
            ],
            mode: .driving, preferences: .init(), calculatedAt: liveNow, schedule: .now
        )
        session.begin(route)
        session.receive(fix(start, time: liveNow), now: liveNow)
        try await waitUntil { session.state == .navigating }

        let approaching = liveNow.addingTimeInterval(5)
        session.receive(fix(approach, time: approaching, speed: 12), now: approaching)
        let firstArrivalFix = liveNow.addingTimeInterval(10)
        let secondArrivalFix = liveNow.addingTimeInterval(12)
        session.receive(fix(stop, time: firstArrivalFix), now: firstArrivalFix)
        session.receive(fix(stop, time: secondArrivalFix), now: secondArrivalFix)
        try await waitUntil { session.state == .stoppedAtWaypoint }
        XCTAssertEqual(session.completedTargets.map(\.title), ["Pushed"])
        XCTAssertEqual(session.arrivedTarget?.title, "Pushed")

        session.continueFromWaypoint()
        XCTAssertEqual(session.state, .navigating)
        session.addStop(.coordinate(inserted, title: "Inserted"), before: 0)
        try await waitUntil { !session.routeEditPending }
        XCTAssertEqual(session.remainingTargets.map(\.title), ["Inserted", "Destination"])
        XCTAssertEqual(session.completedTargets.map(\.title), ["Pushed"])
    }

    private func makeSummary() -> TripSummary {
        TripSummary(
            id: UUID(),
            startedAt: now,
            finishedAt: now.addingTimeInterval(3_600),
            plannedArrival: now.addingTimeInterval(3_300),
            plannedDistance: 10_000,
            observedDistance: 9_800,
            plannedVisitSeconds: 600,
            completedStops: ["Stop"],
            skippedStops: [],
            averageSpeedMetersPerSecond: 5,
            modeTitle: "Driving",
            destinationTitle: "Destination"
        )
    }

    private func alternative(_ paths: [[GeoPoint]]) -> RouteAlternative {
        let legs = paths.enumerated().map { index, points in
            let distance = zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
            return RouteLeg(
                index: index,
                option: LegOption(name: "", distance: distance, duration: 120,
                                  geometry: points, steps: [], notices: [],
                                  tolls: .unavailable, highways: .unavailable),
                departure: now,
                arrival: now.addingTimeInterval(120)
            )
        }
        return RouteAlternative(legs: legs)
    }

    private func fix(_ point: GeoPoint, time: Date? = nil, speed: Double = 0) -> NavigationFix {
        NavigationFix(point: point, time: time ?? now, accuracy: 5, speed: speed,
                      speedAccuracy: 1, course: 90, courseAccuracy: 5, compass: 90,
                      simulated: false)
    }

    private func point(_ latitude: Double, _ longitude: Double) -> GeoPoint {
        GeoPoint(latitude: latitude, longitude: longitude)!
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<300 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("The navigation session did not finish its expected transition")
    }
}

@MainActor
private final class ActiveItineraryRoutingDouble: RoutingProvider {
    func options(for request: LegRequest) async throws -> [LegOption] {
        [LegOption(name: "", distance: request.start.distance(to: request.end), duration: 120,
                   geometry: [request.start, request.end], steps: [], notices: [],
                   tolls: .unavailable, highways: .unavailable)]
    }
}

@MainActor
private final class ActiveItineraryLocationDouble: NavigationLocationSource {
    var onFix: ((NavigationFix) -> Void)?
    var onAccessChanged: (() -> Void)?
    var denied = false
    var approximate = false

    func start(mode: RouteMode, background: Bool) {}
    func setForeground(_ active: Bool) {}
    func updateBackground(_ background: Bool) {}
    func stop() {}
}
