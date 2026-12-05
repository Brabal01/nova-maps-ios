import XCTest
@testable import NovaMaps

@MainActor
final class V68TripPlannerTests: XCTestCase {
    // MARK: - Canonical itinerary

    func testAnyWaypointCanMoveIncludingOriginAndDestination() {
        var draft = makeDraft(count: 4)
        let ids = draft.ordered.map(\.id)

        XCTAssertTrue(draft.moveWaypoint(id: ids[3], to: 0))
        XCTAssertEqual(draft.start?.id, ids[3])
        XCTAssertEqual(draft.destination?.id, ids[2])
        XCTAssertEqual(draft.stops.map(\.id), [ids[0], ids[1]])

        XCTAssertTrue(draft.moveWaypoint(id: ids[3], to: 3))
        XCTAssertEqual(draft.ordered.map(\.id), ids)

        XCTAssertTrue(draft.moveWaypoint(id: ids[0], to: 1))
        XCTAssertEqual(draft.start?.id, ids[1])
        XCTAssertEqual(draft.destination?.id, ids[3])
        XCTAssertEqual(draft.stops.map(\.id), [ids[0], ids[2]])
    }

    func testLockedStopRejectsMovesThatCrossIt() {
        var draft = makeDraft(count: 4)
        let ids = draft.ordered.map(\.id)
        guard let lockedIndex = draft.stops.firstIndex(where: { $0.id == ids[1] }) else {
            return XCTFail("Fixture must have an intermediate stop")
        }
        draft.stops[lockedIndex].isLocked = true

        XCTAssertFalse(draft.moveWaypoint(id: ids[3], to: 0))
        XCTAssertFalse(draft.moveWaypoint(id: ids[0], to: 2))
        XCTAssertEqual(draft.ordered.map(\.id), ids)
        XCTAssertTrue(draft.moveWaypoint(id: ids[3], to: 2))
    }

    func testReverseItinerarySwapsEndpointsAndRoles() {
        var draft = makeDraft(count: 4)
        let ids = draft.ordered.map(\.id)
        draft.reverseItinerary()
        XCTAssertEqual(draft.ordered.map(\.id), ids.reversed())
        XCTAssertEqual(draft.start?.id, ids[3])
        XCTAssertEqual(draft.destination?.id, ids[0])
        XCTAssertEqual(draft.stops.map(\.id), [ids[2], ids[1]])
    }

    func testMaximumTenPositionsAndInsertionCap() {
        var draft = makeDraft(count: 2)
        for _ in 0..<8 {
            draft.insert(RouteWaypoint.coordinate(point(0, Double(draft.stops.count + 1))),
                         beforeStop: draft.stops.count)
        }
        XCTAssertEqual(draft.ordered.count, 10)
        draft.insert(RouteWaypoint.coordinate(point(0, 99)), beforeStop: draft.stops.count)
        XCTAssertEqual(draft.ordered.count, 10)
    }

    func testSetAsOriginAndDestinationUsesStableIdentities() {
        var draft = makeDraft(count: 4)
        let ids = draft.ordered.map(\.id)
        XCTAssertTrue(draft.setAsDestination(ids[1]))
        XCTAssertEqual(draft.destination?.id, ids[1])
        XCTAssertTrue(draft.setAsOrigin(ids[2]))
        XCTAssertEqual(draft.start?.id, ids[2])
        XCTAssertEqual(Set(draft.ordered.map(\.id)), Set(ids))
    }

    // MARK: - Scheduling

    func testVisitDurationAndWindowWaitingAreIncluded() throws {
        let start = date(hour: 10)
        var draft = makeDraft(count: 3, schedule: .depart(start))
        let ids = draft.ordered.map(\.id)
        draft.stops[0].plannedVisitSeconds = 15 * 60
        draft.stops[0].timeWindow = .after(start.addingTimeInterval(15 * 60))
        let legs = makeLegs([600, 1_200], start: start)

        let schedule = try XCTUnwrap(ItineraryScheduler.schedule(draft: draft, legs: legs, now: start))
        XCTAssertEqual(schedule.stops[0].waypointID, ids[0])
        XCTAssertEqual(schedule.stops[1].arrival.timeIntervalSince(start), 600, accuracy: 0.1)
        XCTAssertEqual(schedule.stops[1].waiting, 300, accuracy: 0.1)
        XCTAssertEqual(schedule.stops[1].departure.timeIntervalSince(start), 600 + 300 + 900, accuracy: 0.1)
        XCTAssertEqual(schedule.stops[2].arrival.timeIntervalSince(start), 600 + 300 + 900 + 1_200, accuracy: 0.1)
        XCTAssertEqual(schedule.totalDriving, 1_800, accuracy: 0.1)
        XCTAssertEqual(schedule.totalVisit, 900, accuracy: 0.1)
        XCTAssertEqual(schedule.totalWaiting, 300, accuracy: 0.1)
    }

    func testSoftAndHardTimeWindowConflicts() {
        var draft = makeDraft(count: 2)
        let deadline = date(hour: 10)
        draft.destination?.timeWindow = .before(deadline, hard: false)
        var soft = ItineraryScheduler.evaluate(waypoint: draft.destination!,
                                               index: 1, arrival: deadline.addingTimeInterval(600))
        XCTAssertEqual(soft.conflicts.count, 1)
        XCTAssertFalse(soft.conflicts[0].isHard)
        XCTAssertEqual(soft.conflicts[0].kind, .timeWindow)

        draft.destination?.timeWindow = .before(deadline, hard: true)
        soft = ItineraryScheduler.evaluate(waypoint: draft.destination!,
                                            index: 1, arrival: deadline.addingTimeInterval(600))
        XCTAssertTrue(soft.conflicts[0].isHard)
    }

    func testOpeningHoursOvernightWholeVisitAndUnknown() {
        let arrival = date(hour: 23, day: 2)
        let calendar = Calendar(identifier: .gregorian)
        let weekday = calendar.component(.weekday, from: arrival)
        let hours = WaypointOpeningHours(intervals: [
            .init(weekday: weekday, startMinute: 22 * 60, endMinute: 2 * 60)
        ], timeZoneIdentifier: "Europe/Prague")

        var waypoint = RouteWaypoint.coordinate(point(0, 1), title: "Late")
        waypoint.openingHoursRequirement = .requireOpen
        waypoint.verifiedOpeningHours = hours
        waypoint.plannedVisitSeconds = 2 * 60 * 60
        let open = ItineraryScheduler.evaluate(waypoint: waypoint, index: 1, arrival: arrival)
        XCTAssertTrue(open.conflicts.isEmpty)

        waypoint.plannedVisitSeconds = 4 * 60 * 60
        let tooLong = ItineraryScheduler.evaluate(waypoint: waypoint, index: 1, arrival: arrival)
        XCTAssertEqual(tooLong.conflicts.count, 1)
        XCTAssertTrue(tooLong.conflicts[0].isHard)

        waypoint.openingHoursRequirement = .requireOpen
        waypoint.verifiedOpeningHours = nil
        let unknown = ItineraryScheduler.evaluate(waypoint: waypoint, index: 1, arrival: arrival)
        XCTAssertEqual(unknown.conflicts.first?.kind, .openingHoursUnknown)
        XCTAssertTrue(unknown.conflicts.first?.isHard == true)

        waypoint.openingHoursRequirement = .preferOpen
        let unknownSoft = ItineraryScheduler.evaluate(waypoint: waypoint, index: 1, arrival: arrival)
        XCTAssertTrue(unknownSoft.conflicts.isEmpty)
    }

    func testArriveByBackwardSchedule() throws {
        let deadline = date(hour: 12)
        var draft = makeDraft(count: 3, schedule: .arrive(deadline))
        draft.stops[0].plannedVisitSeconds = 15 * 60
        let legs = makeLegs([600, 1_200], start: deadline.addingTimeInterval(-86_400))

        let schedule = try XCTUnwrap(ItineraryScheduler.schedule(draft: draft, legs: legs,
                                                                 now: deadline.addingTimeInterval(-86_400)))
        XCTAssertTrue(schedule.usesArriveBy)
        XCTAssertEqual(schedule.finalArrival.timeIntervalSince(deadline), 0, accuracy: 1)
        XCTAssertEqual(schedule.departure.timeIntervalSince(deadline), -(600 + 900 + 1_200), accuracy: 1)
    }

    func testDSTTransitionUsesAbsoluteElapsedTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 29,
                                                                     hour: 1, minute: 30)))
        var draft = makeDraft(count: 2, schedule: .depart(start))
        draft.preferences = RoutePreferences()
        let legs = makeLegs([3_600], start: start)
        let schedule = try XCTUnwrap(ItineraryScheduler.schedule(draft: draft, legs: legs, now: start))
        XCTAssertEqual(schedule.finalArrival.timeIntervalSince(start), 3_600, accuracy: 0.1)
        let components = calendar.dateComponents([.hour, .minute], from: schedule.finalArrival)
        XCTAssertEqual(components.hour, 3, "01:30 + 1 h crosses the spring DST boundary")
        XCTAssertEqual(components.minute, 30)
    }

    // MARK: - Optimization

    func testOptimizerUsesDirectedAsymmetryWithoutStraightLineAssumptions() throws {
        var draft = makeDraft(count: 4)
        let ids = draft.ordered.map(\.id)
        let matrix = makeMatrix([
            [0, 100, 100, 100],
            [100, 0, 1_000, 100],
            [100, 10, 0, 100],
            [100, 100, 100, 0]
        ])
        let result = try ItineraryOptimizer.optimize(draft: draft, matrix: matrix,
                                                     now: date(hour: 8))
        XCTAssertEqual(result.method, .exact)
        XCTAssertTrue(result.isMeaningful)
        XCTAssertGreaterThan(result.estimatedSavings, 900)
        XCTAssertEqual(result.order, [ids[0], ids[2], ids[1], ids[3]])
        XCTAssertTrue(result.hardConstraintsSatisfied)
        draft.fixOrigin = true
    }

    func testOptimizerKeepsLockedStopAtItsPosition() throws {
        var draft = makeDraft(count: 5)
        let ids = draft.ordered.map(\.id)
        draft.stops[0].isLocked = true // position 1
        let matrix = makeMatrix([
            [0, 100, 100, 100, 100],
            [100, 0, 100, 100, 100],
            [100, 100, 0, 1_000, 100],
            [100, 100, 10, 0, 100],
            [100, 100, 100, 100, 0]
        ])
        let result = try ItineraryOptimizer.optimize(draft: draft, matrix: matrix,
                                                     now: date(hour: 8))
        XCTAssertEqual(result.order[1], ids[1], "The locked stop keeps its absolute position")
        XCTAssertEqual(result.order, [ids[0], ids[1], ids[3], ids[2], ids[4]])
    }

    func testOptimizerReportsNoMeaningfulImprovement() throws {
        let draft = makeDraft(count: 4)
        let matrix = makeMatrix([
            [0, 100, 100, 100],
            [100, 0, 100, 100],
            [100, 100, 0, 100],
            [100, 100, 100, 0]
        ])
        let result = try ItineraryOptimizer.optimize(draft: draft, matrix: matrix,
                                                     now: date(hour: 8))
        XCTAssertFalse(result.isMeaningful)
        XCTAssertEqual(result.estimatedSavings, 0)
        XCTAssertEqual(result.order, draft.ordered.map(\.id))
    }

    func testOptimizerRejectsMissingMatrixEntry() {
        let draft = makeDraft(count: 4)
        let matrix = makeMatrix([
            [0, nil, nil, 100],
            [nil, 0, 100, 100],
            [nil, 100, 0, 100],
            [100, 100, 100, 0]
        ])
        XCTAssertThrowsError(try ItineraryOptimizer.optimize(draft: draft, matrix: matrix,
                                                              now: date(hour: 8))) { error in
            XCTAssertEqual(error as? ItineraryOptimizationError, .missingMatrixEntry)
        }
    }

    func testOptimizerHonorsHardWindowByKeepingFeasibleOrder() throws {
        var draft = makeDraft(count: 4, schedule: .depart(date(hour: 10)))
        let ids = draft.ordered.map(\.id)
        let original = date(hour: 10)
        draft.stops[0].timeWindow = .before(original.addingTimeInterval(10 * 60), hard: true)
        let matrix = makeMatrix([
            [0, 100, 10, 100],
            [100, 0, 1_000, 100],
            [100, 700, 0, 10],
            [100, 100, 100, 0]
        ])
        let result = try ItineraryOptimizer.optimize(draft: draft, matrix: matrix, now: original)
        // The cheaper order visits P1 after the hard deadline; the feasible original order wins.
        XCTAssertEqual(result.order, ids)
        XCTAssertFalse(result.isMeaningful)
    }

    func testOptimizerUnlockedEndpointsUseBoundedHeuristic() throws {
        var draft = makeDraft(count: 4)
        draft.fixOrigin = false
        draft.fixDestination = false
        let ids = Set(draft.ordered.map(\.id))
        let matrix = makeMatrix([
            [0, 100, 900, 900],
            [100, 0, 100, 900],
            [900, 100, 0, 100],
            [900, 900, 100, 0]
        ])
        let result = try ItineraryOptimizer.optimize(draft: draft, matrix: matrix,
                                                     now: date(hour: 8))
        XCTAssertEqual(result.method, .heuristic)
        XCTAssertEqual(Set(result.order), ids)
        XCTAssertEqual(result.order.count, 4)
    }

    func testOptimizationConsentIsOptionalAndRevocable() {
        let suite = "cz.novamaps.tests.v68.consent.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(OptimizationSettings.crossProviderConsent(defaults: defaults))
        OptimizationSettings.setCrossProviderConsent(true, defaults: defaults)
        XCTAssertTrue(OptimizationSettings.crossProviderConsent(defaults: defaults))
        OptimizationSettings.setCrossProviderConsent(false, defaults: defaults)
        XCTAssertFalse(OptimizationSettings.crossProviderConsent(defaults: defaults))
    }

    // MARK: - Provider request shapes

    func testValhallaMatrixBodyHonorsAvoidPreferencesAndStaysBounded() throws {
        let points = (0..<4).map { point($0, 0) }
        let data = try ValhallaMatrixProvider.makeRequestBody(
            points: points, costing: "auto",
            preferences: RoutePreferences(avoidHighways: true, avoidTolls: true, avoidFerries: true)
        )
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual((object["sources"] as? [Any])?.count, 4)
        XCTAssertEqual((object["targets"] as? [Any])?.count, 4)
        let options = try XCTUnwrap((object["costing_options"] as? [String: Any])?["auto"] as? [String: Any])
        XCTAssertEqual(options["use_highways"] as? Double, 0)
        XCTAssertEqual(options["use_tolls"] as? Double, 0)
        XCTAssertEqual(options["use_ferries"] as? Double, 0)
    }

    func testValhallaMatrixDecodingPreservesDirectedTimesAndDistances() throws {
        let points = (0..<3).map { point($0, 0) }
        let json = """
        {"sources_to_targets":[
          [{"from_index":0,"to_index":0,"time":0,"distance":0.0},
           {"from_index":0,"to_index":1,"time":500,"distance":2.5},
           {"from_index":0,"to_index":2,"time":700,"distance":4.0}],
          [{"from_index":1,"to_index":0,"time":250,"distance":0.7},
           {"from_index":1,"to_index":1,"time":0,"distance":0.0},
           {"from_index":1,"to_index":2,"time":300,"distance":1.2}],
          [{"from_index":2,"to_index":0,"time":800,"distance":4.1},
           {"from_index":2,"to_index":1,"time":320,"distance":1.3},
           {"from_index":2,"to_index":2,"time":0,"distance":0.0}]
        ]}
        """
        let matrix = try ValhallaMatrixProvider.decode(Data(json.utf8), points: points, provider: .valhalla)
        XCTAssertEqual(matrix.duration(from: 0, to: 1), 500)
        XCTAssertEqual(matrix.duration(from: 1, to: 0), 250)
        XCTAssertEqual(matrix.distance(from: 0, to: 1), 2_500)
        XCTAssertTrue(matrix.isUsable)
        XCTAssertTrue(matrix.isStaticEstimate)
    }

    func testOSRMMatrixURLAndDecoding() throws {
        let points = (0..<2).map { point($0, 0) }
        let url = try XCTUnwrap(OSRMMatrixProvider.makeURL(
            baseURL: URL(string: "https://router.project-osrm.org/table/v1")!,
            profile: "driving", points: points
        ))
        XCTAssertTrue(url.absoluteString.contains("/driving/"))
        XCTAssertTrue(url.query?.contains("duration") == true)
        XCTAssertTrue(url.query?.contains("distance") == true)

        let json = """
        {"code":"Ok","durations":[[0,319],[155,0]],"distances":[[0,2400],[900,0]]}
        """
        let matrix = try OSRMMatrixProvider.decode(Data(json.utf8), points: points, provider: .osrm)
        XCTAssertEqual(matrix.duration(from: 0, to: 1), 319)
        XCTAssertEqual(matrix.duration(from: 1, to: 0), 155)
        XCTAssertEqual(matrix.distance(from: 1, to: 0), 900)
    }

    // MARK: - Persistence

    func testItineraryMetadataRoundTripsAndLegacyPayloadStillDecodes() throws {
        var draft = makeDraft(count: 3)
        draft.stops[0].plannedVisitSeconds = 900
        draft.stops[0].timeWindow = .after(date(hour: 11), hard: true)
        draft.stops[0].isLocked = true
        draft.stops[0].notes = "Private note"
        draft.stops[0].openingHoursRequirement = .requireOpen
        draft.stops[0].verifiedOpeningHours = WaypointOpeningHours(
            intervals: [.init(weekday: 2, startMinute: 480, endMinute: 1_080)],
            timeZoneIdentifier: "Europe/Prague"
        )
        let itinerary = try XCTUnwrap(RouteItinerary(draft: draft))
        let encoded = try JSONEncoder().encode(itinerary)
        let decoded = try JSONDecoder().decode(RouteItinerary.self, from: encoded)
        XCTAssertEqual(decoded.waypoints[1].plannedVisitSeconds, 900)
        XCTAssertEqual(decoded.waypoints[1].isLocked, true)
        XCTAssertEqual(decoded.waypoints[1].notes, "Private note")
        XCTAssertEqual(decoded.waypoints[1].openingHoursRequirement, .requireOpen)
        XCTAssertEqual(decoded.waypoints[1].verifiedOpeningHours?.timeZoneIdentifier, "Europe/Prague")

        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        var waypoints = try XCTUnwrap(object["waypoints"] as? [[String: Any]])
        for index in waypoints.indices {
            waypoints[index].removeValue(forKey: "plannedVisitSeconds")
            waypoints[index].removeValue(forKey: "timeWindow")
            waypoints[index].removeValue(forKey: "isLocked")
            waypoints[index].removeValue(forKey: "notes")
            waypoints[index].removeValue(forKey: "openingHoursRequirement")
            waypoints[index].removeValue(forKey: "verifiedOpeningHours")
        }
        object["waypoints"] = waypoints
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let legacyDecoded = try JSONDecoder().decode(RouteItinerary.self, from: legacy)
        XCTAssertNil(legacyDecoded.waypoints[1].plannedVisitSeconds)
        XCTAssertFalse(legacyDecoded.waypoints[1].locked)
    }

    func testRouteLibraryFavoriteNotesAndDuplicateIdentity() throws {
        let suite = "cz.novamaps.tests.v68.library.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = RouteLibrary(defaults: defaults)
        let itinerary = try XCTUnwrap(RouteItinerary(draft: makeDraft(count: 3)))
        let id = try XCTUnwrap(library.save(itinerary, name: "Weekend"))
        library.setFavorite(id, true)
        library.updateNotes(id, notes: "  Garage code 1234  ")
        XCTAssertEqual(library.saved.first?.favorite, true)
        XCTAssertEqual(library.saved.first?.notes, "Garage code 1234")

        let duplicate = try XCTUnwrap(library.duplicate(id))
        XCTAssertNotEqual(duplicate, id)
        XCTAssertEqual(library.saved.count, 2)
        XCTAssertNotEqual(library.saved[0].name, library.saved[1].name)
        XCTAssertFalse(library.saved[0].favorite)
    }

    func testPlanningEngineAppliesVisitDurationsToLegDates() async throws {
        let start = date(hour: 10)
        var draft = makeDraft(count: 3, schedule: .depart(start))
        draft.stops[0].plannedVisitSeconds = 900
        let provider = FixedDurationProvider(duration: 600)
        let engine = RoutePlanningEngine(provider: provider)
        let plan = try await engine.calculate(draft, now: start.addingTimeInterval(-60))
        let legs = try XCTUnwrap(plan.selected?.legs)
        XCTAssertEqual(legs.count, 2)
        XCTAssertEqual(legs[0].departure, start)
        XCTAssertEqual(legs[0].arrival.timeIntervalSince(start), 600, accuracy: 0.1)
        XCTAssertEqual(legs[1].departure.timeIntervalSince(start), 1_500, accuracy: 0.1)
        XCTAssertEqual(legs[1].arrival.timeIntervalSince(start), 2_100, accuracy: 0.1)
        XCTAssertEqual(plan.itinerarySchedule?.totalVisit, 900)
        XCTAssertEqual(provider.requests.count, 2)
    }

    // MARK: - Helpers

    private func makeDraft(count: Int, schedule: RouteSchedule = .now) -> RouteDraft {
        let waypoints = (0..<count).map { index in
            RouteWaypoint.coordinate(point(0, Double(index)), title: "P\(index)")
        }
        var draft = RouteDraft(start: waypoints.first,
                               destination: waypoints.last,
                               stops: Array(waypoints.dropFirst().dropLast()))
        draft.schedule = schedule
        return draft
    }

    private func makeLegs(_ durations: [TimeInterval], start: Date) -> [RouteLeg] {
        durations.enumerated().map { index, duration in
            let from = point(0, Double(index))
            let to = point(0, Double(index + 1))
            let option = LegOption(name: "", distance: from.distance(to: to),
                                   duration: duration, geometry: [from, to], steps: [],
                                   notices: [], tolls: .unavailable, highways: .unavailable)
            return RouteLeg(index: index, option: option,
                            departure: start, arrival: start.addingTimeInterval(duration))
        }
    }

    private func makeMatrix(_ values: [[TimeInterval?]]) -> TravelTimeMatrix {
        let points = (0..<values.count).map { point(0, Double($0)) }
        let distances = values.map { row in row.map { value in value.map { $0 * 10 } } }
        return TravelTimeMatrix(points: points, durations: values, distances: distances,
                                provider: .valhalla, isStaticEstimate: true,
                                generatedAt: Date(timeIntervalSince1970: 0))
    }

    private func point(_ east: Int, _ north: Double) -> GeoPoint {
        GeoPoint(latitude: 49.59 + north * 0.001,
                 longitude: 17.25 + Double(east) * 0.001)!
    }

    private func date(hour: Int, minute: Int = 0, day: Int = 1) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        return calendar.date(from: DateComponents(year: 2026, month: 6, day: day,
                                                  hour: hour, minute: minute))!
    }
}

@MainActor
private final class FixedDurationProvider: RoutingProvider {
    let duration: TimeInterval
    private(set) var requests: [LegRequest] = []

    init(duration: TimeInterval) { self.duration = duration }

    func options(for request: LegRequest) async throws -> [LegOption] {
        requests.append(request)
        let option = LegOption(name: "", distance: request.start.distance(to: request.end),
                               duration: duration, geometry: [request.start, request.end],
                               steps: [], notices: [], tolls: .unavailable, highways: .unavailable)
        return [option]
    }
}
