import XCTest
@testable import NovaMaps

@MainActor
final class V69LifecycleRecoveryTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testArrivedAndStayingLifecycleRoundTripsWithStableIdentities() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }
        let arrived = RouteWaypoint.coordinate(point(49.01, 17.01), title: "Arrived")
        let next = RouteWaypoint.coordinate(point(49.02, 17.02), title: "Next")

        let result = store.store([next], arrived: arrived, completed: [arrived], skipped: [],
                                 mode: .driving, preferences: .init(), lifecycle: .stayingAtStop,
                                 tripStartedAt: now, observedDistance: 500, now: now)
        XCTAssertEqual(result, .saved(isReviewOnly: false))
        let record = try XCTUnwrap(store.read(now: now))
        XCTAssertEqual(record.lifecycle, .stayingAtStop)
        XCTAssertEqual(record.arrivedWaypoint?.id, arrived.id)
        XCTAssertEqual(record.waypoints.first?.id, next.id)
        XCTAssertEqual(record.stayedAtWaypoint, true)
        XCTAssertEqual(record.completedWaypoints?.first?.id, arrived.id)
    }

    func testLegacyStoppedRecordMigratesToArrivedAtStopWithoutSkippingNext() throws {
        let suite = "v69-legacy.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = NavigationSessionStore(defaults: defaults)
        let arrived = RouteWaypoint.coordinate(point(49.01, 17.01), title: "Arrived")
        let next = RouteWaypoint.coordinate(point(49.02, 17.02), title: "Next")
        let legacy = LegacyRecovery(
            waypoints: [try itinerary(next)],
            completedWaypoints: [try itinerary(arrived)],
            skippedWaypoints: [],
            mode: .driving,
            preferences: .init(),
            updatedAt: now,
            stoppedAtWaypoint: true,
            stayedAtWaypoint: false,
            tripStartedAt: now,
            observedDistance: 100
        )
        defaults.set(try JSONEncoder().encode(legacy), forKey: "navigation.recovery.v1")

        let record = try XCTUnwrap(store.read(now: now))
        XCTAssertEqual(record.lifecycle, .arrivedAtStop)
        XCTAssertEqual(record.arrivedWaypoint?.publicTitle, "Arrived")
        XCTAssertEqual(record.waypoints.count, 1)
        XCTAssertEqual(record.waypoints.first?.publicTitle, "Next")
        XCTAssertEqual(store.lastReadOutcome, .recoveredPrevious)
    }

    func testCorruptNewestRecordFallsBackToPreviousValidRecord() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }
        store.store([.coordinate(point(49.01, 17.01), title: "First")], mode: .driving,
                    preferences: .init(), stoppedAtWaypoint: false, now: now)
        store.store([.coordinate(point(49.02, 17.02), title: "Second")], mode: .driving,
                    preferences: .init(), stoppedAtWaypoint: false, now: now)
        store.defaults.set(Data("corrupt".utf8), forKey: "navigation.recovery.v2")

        let record = try XCTUnwrap(store.read(now: now))
        XCTAssertEqual(record.waypoints.first?.publicTitle, "First")
        XCTAssertEqual(store.lastReadOutcome, .recoveredPrevious)
    }

    func testFutureNavigationRecoveryEnvelopeIsPreservedOnRead() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }

        let waypoint = NavigationRecoveryWaypoint(
            waypoint: .coordinate(point(49.01, 17.01), title: "Future trip")
        )
        let record = NavigationRecovery(
            waypoints: [waypoint],
            arrivedWaypoint: nil,
            originalDestination: nil,
            completedWaypoints: nil,
            skippedWaypoints: nil,
            mode: .driving,
            preferences: .init(),
            updatedAt: now,
            lifecycle: .navigating,
            tripStartedAt: now,
            observedDistance: 100
        )
        let recordObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(record))
        let futureEnvelope = try JSONSerialization.data(withJSONObject: [
            "version": NavigationRecovery.currentSchemaVersion + 1,
            "digest": "future-digest",
            "record": recordObject
        ], options: [.sortedKeys])
        let key = "navigation.recovery.v2"
        store.defaults.set(futureEnvelope, forKey: key)

        // A downgraded build cannot decode the newer record, but it must not delete it either.
        XCTAssertNil(store.read(now: now))
        XCTAssertEqual(store.lastReadOutcome, .unsupported)
        XCTAssertEqual(store.defaults.data(forKey: key), futureEnvelope)
    }

    func testFutureNavigationRecoveryWithUnreadablePayloadIsPreservedOnRead() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }

        let futureRecord: [String: Any] = ["futureRequiredField": ["nested": true]]
        let futureEnvelope = try makeFutureEnvelope(record: futureRecord)
        let previous = Data("future-backup-untouched".utf8)
        store.defaults.set(futureEnvelope, forKey: "navigation.recovery.v2")
        store.defaults.set(previous, forKey: "navigation.recovery.v2.previous")

        XCTAssertNil(store.read(now: now))
        XCTAssertEqual(store.lastReadOutcome, .unsupported)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2"), futureEnvelope)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2.previous"), previous)
    }

    func testFuturePrimaryIsNotOverwrittenByWriteOrCleanup() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }

        let futureEnvelope = try makeFutureEnvelope(record: ["futureRequiredField": "keep-me"])
        let previous = Data("previous-slot-untouched".utf8)
        store.defaults.set(futureEnvelope, forKey: "navigation.recovery.v2")
        store.defaults.set(previous, forKey: "navigation.recovery.v2.previous")

        let result = store.store(
            [.coordinate(point(49.02, 17.02), title: "Current trip")],
            mode: .driving, preferences: .init(), stoppedAtWaypoint: false, now: now
        )
        XCTAssertEqual(result, .futureSchemaProtected)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2"), futureEnvelope)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2.previous"), previous)

        store.clear()
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2"), futureEnvelope)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2.previous"), previous)
    }

    func testFutureBackupIsPreservedWhileCurrentPrimaryLoadsAndRefreshes() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }

        let primaryKey = "navigation.recovery.v2"
        let previousKey = "navigation.recovery.v2.previous"
        store.store([.coordinate(point(49.01, 17.01), title: "First")], mode: .driving,
                    preferences: .init(), stoppedAtWaypoint: false, now: now)
        let firstPrimary = try XCTUnwrap(store.defaults.data(forKey: primaryKey))
        let futureEnvelope = try makeFutureEnvelope(record: ["futureRequiredField": "keep-me"])
        store.defaults.set(futureEnvelope, forKey: previousKey)

        let loaded = try XCTUnwrap(store.read(now: now))
        XCTAssertEqual(loaded.waypoints.first?.publicTitle, "First")
        XCTAssertEqual(store.lastReadOutcome, .loaded)
        XCTAssertEqual(store.defaults.data(forKey: previousKey), futureEnvelope)

        let result = store.store(
            [.coordinate(point(49.02, 17.02), title: "Second")],
            mode: .driving, preferences: .init(), stoppedAtWaypoint: false,
            now: now.addingTimeInterval(1)
        )
        XCTAssertEqual(result, .saved(isReviewOnly: false))
        XCTAssertNotEqual(store.defaults.data(forKey: primaryKey), firstPrimary)
        XCTAssertEqual(store.defaults.data(forKey: previousKey), futureEnvelope)
        XCTAssertEqual(store.read(now: now.addingTimeInterval(1))?.waypoints.first?.publicTitle, "Second")

        store.clear()
        XCTAssertNil(store.defaults.data(forKey: primaryKey))
        XCTAssertEqual(store.defaults.data(forKey: previousKey), futureEnvelope)
        XCTAssertNil(store.read(now: now.addingTimeInterval(2)))
        XCTAssertEqual(store.lastReadOutcome, .unsupported)
    }

    func testUnusablePrimaryPreservesFutureBackup() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }

        let corruptPrimary = Data("corrupt-primary".utf8)
        let futureEnvelope = try makeFutureEnvelope(record: ["futureRequiredField": "keep-me"])
        store.defaults.set(corruptPrimary, forKey: "navigation.recovery.v2")
        store.defaults.set(futureEnvelope, forKey: "navigation.recovery.v2.previous")

        XCTAssertNil(store.read(now: now))
        XCTAssertEqual(store.lastReadOutcome, .unsupported)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2"), corruptPrimary)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2.previous"), futureEnvelope)

        let result = store.store(
            [.coordinate(point(49.02, 17.02), title: "Current trip")],
            mode: .driving, preferences: .init(), stoppedAtWaypoint: false, now: now
        )
        XCTAssertEqual(result, .futureSchemaProtected)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2"), corruptPrimary)
        XCTAssertEqual(store.defaults.data(forKey: "navigation.recovery.v2.previous"), futureEnvelope)
    }

    func testUnresolvedNewerRevisionNeverOverwritesValidRecord() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }
        store.store([.coordinate(point(49.01, 17.01), title: "Valid")], mode: .driving,
                    preferences: .init(), stoppedAtWaypoint: false, now: now)
        let unresolved = RouteWaypoint(reference: nil, point: nil, title: "Unresolved",
                                       customName: nil)
        let result = store.store([unresolved], mode: .driving, preferences: .init(),
                                 stoppedAtWaypoint: false, now: now.addingTimeInterval(10))
        XCTAssertEqual(result, .preservedPrevious(missingTitles: ["Unresolved"]))
        let record = try XCTUnwrap(store.read(now: now.addingTimeInterval(10)))
        XCTAssertEqual(record.waypoints.first?.publicTitle, "Valid")
        XCTAssertEqual(store.note(now: now.addingTimeInterval(10))?.titles ?? [], ["Unresolved"])
    }

    func testReviewOnlyRecordIsWrittenWhenNoPreviousValidRecordExists() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }
        let unresolved = RouteWaypoint(reference: nil, point: nil, title: "Unknown place",
                                       customName: nil)
        let result = store.store([unresolved], mode: .walking, preferences: .init(),
                                 stoppedAtWaypoint: false, now: now)
        XCTAssertEqual(result, .saved(isReviewOnly: true))
        let record = try XCTUnwrap(store.read(now: now))
        XCTAssertTrue(record.hasUnresolvedStops)
        XCTAssertEqual(record.waypoints.first?.publicTitle, "Unknown place")
    }

    func testRetentionAndUnsupportedModes() throws {
        let (store, suite) = try makeStore()
        defer { store.defaults.removePersistentDomain(forName: suite) }
        store.store([.coordinate(point(49.01, 17.01), title: "Drive")], mode: .driving,
                    preferences: .init(), stoppedAtWaypoint: false, now: now)
        XCTAssertNotNil(store.read(now: now.addingTimeInterval(23 * 3_600)))
        XCTAssertNil(store.read(now: now.addingTimeInterval(25 * 3_600)))

        store.store([.coordinate(point(49.01, 17.01), title: "Walk")], mode: .walking,
                    preferences: .init(), stoppedAtWaypoint: false, now: now)
        XCTAssertNil(store.read(now: now.addingTimeInterval(13 * 3_600)))

        let cycling = store.store([.coordinate(point(49.01, 17.01), title: "Cycle")],
                                  mode: .cycling, preferences: .init(),
                                  stoppedAtWaypoint: false, now: now)
        XCTAssertEqual(cycling, .unsupportedMode)
    }

    func testMatrixInsertionRejectsEveryHardConflict() throws {
        let candidate = RouteWaypoint.coordinate(point(49.005, 17.005), title: "Candidate")
        let stop = RouteWaypoint.coordinate(point(49.01, 17.01), title: "Stop")
        var destination = RouteWaypoint.coordinate(point(49.02, 17.02), title: "Destination")
        destination.timeWindow = .before(now.addingTimeInterval(60), hard: true)
        let matrix = makeMatrix(candidate: candidate, stop: stop, destination: destination)

        let assessment = try XCTUnwrap(NavigationInsertionPlanner.assessMatrixInsertion(
            candidate: candidate, remaining: [stop, destination], matrix: matrix,
            departure: now
        ))
        XCTAssertNil(assessment.recommendation)
        XCTAssertFalse(assessment.bestConflicts.isEmpty)
        XCTAssertEqual(assessment.bestConflicts.first?.waypointID, destination.id)
    }

    func testMatrixInsertionStillReturnsFeasibleCandidate() throws {
        let candidate = RouteWaypoint.coordinate(point(49.005, 17.005), title: "Candidate")
        let stop = RouteWaypoint.coordinate(point(49.01, 17.01), title: "Stop")
        var destination = RouteWaypoint.coordinate(point(49.02, 17.02), title: "Destination")
        destination.timeWindow = .before(now.addingTimeInterval(3_600), hard: true)
        let matrix = makeMatrix(candidate: candidate, stop: stop, destination: destination)

        let assessment = try XCTUnwrap(NavigationInsertionPlanner.assessMatrixInsertion(
            candidate: candidate, remaining: [stop, destination], matrix: matrix,
            departure: now
        ))
        XCTAssertEqual(assessment.recommendation?.index, 0)
        XCTAssertTrue(assessment.conflictsByPosition.isEmpty)
    }

    func testParkingClearanceUsesOnlyVehicleHeightTags() {
        XCTAssertNil(ParkingDetails(tags: ["height": "3.2"]).maximumHeight)
        XCTAssertEqual(ParkingDetails(tags: ["maxheight": "2.1"]).maximumHeight, "2.1")
        XCTAssertEqual(ParkingDetails(tags: ["parking:maxheight": "1.9"]).maximumHeight, "1.9")
    }

    private struct LegacyRecovery: Encodable {
        let waypoints: [RouteItinerary.Waypoint]
        let completedWaypoints: [RouteItinerary.Waypoint]?
        let skippedWaypoints: [RouteItinerary.Waypoint]?
        let mode: RouteMode
        let preferences: RoutePreferences
        let updatedAt: Date
        let stoppedAtWaypoint: Bool
        let stayedAtWaypoint: Bool?
        let tripStartedAt: Date?
        let observedDistance: Double?
    }

    private func itinerary(_ waypoint: RouteWaypoint) throws -> RouteItinerary.Waypoint {
        RouteItinerary.Waypoint(
            reference: try XCTUnwrap(waypoint.reference),
            customName: waypoint.customName,
            publicTitle: waypoint.title
        )
    }

    private func makeMatrix(candidate: RouteWaypoint, stop: RouteWaypoint,
                            destination: RouteWaypoint) -> TravelTimeMatrix {
        let points = [point(49.0, 17.0), stop.point!, destination.point!, candidate.point!]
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
        return TravelTimeMatrix(points: points, durations: durations, distances: distances,
                                provider: .valhalla, isStaticEstimate: true, generatedAt: now)
    }

    private func makeStore() throws -> (NavigationSessionStore, String) {
        let suite = "v69-recovery.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        return (NavigationSessionStore(defaults: defaults), suite)
    }

    private func makeFutureEnvelope(record: Any = ["futureRequiredField": "keep-me"]) throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "version": NavigationRecovery.currentSchemaVersion + 1,
            "digest": "future-digest",
            "record": record
        ], options: [.sortedKeys])
    }

    private func point(_ latitude: Double, _ longitude: Double) -> GeoPoint {
        GeoPoint(latitude: latitude, longitude: longitude)!
    }
}
