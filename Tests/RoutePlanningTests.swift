import MapKit
import XCTest
@testable import NovaMaps

final class RoutePlanningTests: XCTestCase {
    @MainActor
    func testDepartureTimesTotalsAndBoundedAlternative() async throws {
        let start = point(49.0, 17)
        let middle = point(49.1, 17)
        let end = point(49.6, 17)
        let now = Date(timeIntervalSince1970: 1_000)
        let departure = now.addingTimeInterval(1_800)
        let provider = RecordingRouter { request in
            var routes = [Self.option(request, duration: 600, distance: 500)]
            if request.wantsAlternatives {
                routes.append(Self.option(request, duration: 900, distance: 800, detour: true))
            }
            return routes
        }
        let engine = RoutePlanningEngine(provider: provider)

        var plan = try await engine.calculate(draft(start, [middle], end, schedule: .depart(departure)), now: now)
        let primary = try XCTUnwrap(plan.selected)
        XCTAssertEqual(primary.distance, 1_000)
        XCTAssertEqual(primary.duration, 1_200)
        XCTAssertEqual(primary.departure, departure)
        XCTAssertEqual(primary.arrival, departure.addingTimeInterval(1_200))
        XCTAssertEqual(provider.requests.map(\.schedule), [.depart(departure), .depart(departure.addingTimeInterval(600))])
        XCTAssertEqual(provider.requests.filter(\.wantsAlternatives).count, 1)
        XCTAssertEqual(plan.alternatives.count, 2)
        plan.select(plan.alternatives[1].id)
        XCTAssertEqual(plan.selected?.arrival, departure.addingTimeInterval(1_500))
        let selected = plan.selectedID
        plan.select(UUID())
        XCTAssertEqual(plan.selectedID, selected)
    }

    @MainActor
    func testArrivalSchedulesWorkBackwardsAcrossDays() async throws {
        let start = point(49.0, 17)
        let middle = point(49.1, 17)
        let end = point(49.6, 17)
        let now = Date(timeIntervalSince1970: 1_000)
        let arrival = now.addingTimeInterval(90_000)
        let provider = RecordingRouter { [Self.option($0, duration: 48_000)] }
        let result = try await RoutePlanningEngine(provider: provider)
            .calculate(draft(start, [middle], end, schedule: .arrive(arrival)), now: now)
        XCTAssertEqual(provider.requests.map(\.start), [middle, start])
        XCTAssertEqual(provider.requests.map(\.schedule), [.arrive(arrival), .arrive(arrival.addingTimeInterval(-48_000))])
        XCTAssertEqual(result.selected?.legs.map(\.index), [0, 1])
        XCTAssertEqual(result.selected?.departure, arrival.addingTimeInterval(-96_000))
        XCTAssertEqual(result.selected?.arrival, arrival)
    }

    @MainActor
    func testAlternativeRecomputesLaterLegAtItsOwnTime() async throws {
        let start = point(49.0, 17)
        let middle = point(49.6, 17)
        let end = point(49.7, 17)
        let instant = Date(timeIntervalSince1970: 800)
        let provider = RecordingRouter { request in
            var result = [Self.option(request, duration: 600)]
            if request.wantsAlternatives { result.append(Self.option(request, duration: 900, detour: true)) }
            return result
        }
        let plan = try await RoutePlanningEngine(provider: provider).calculate(draft(start, [middle], end), now: instant)
        XCTAssertEqual(provider.requests.map(\.schedule), [
            .depart(instant), .depart(instant.addingTimeInterval(600)), .depart(instant.addingTimeInterval(900))
        ])
        XCTAssertEqual(plan.alternatives.count, 2)
    }

    @MainActor
    func testTransitKeepsDifferentDeparturesOnTheSameGeometry() async throws {
        let start = point(49.0, 17)
        let end = point(49.1, 17)
        let now = Date(timeIntervalSince1970: 1_000)
        let requested = now.addingTimeInterval(1_800)
        let provider = RecordingRouter { request in
            [0.0, 900.0].map { offset in
                let departure = requested.addingTimeInterval(offset)
                let arrival = departure.addingTimeInterval(600)
                let boarding = TransitStop(id: "start", name: "Start", point: start,
                                          scheduledArrival: nil, arrival: nil, scheduledDeparture: departure,
                                          departure: departure, platform: nil)
                let alighting = TransitStop(id: "end", name: "End", point: end,
                                           scheduledArrival: arrival, arrival: arrival, scheduledDeparture: nil,
                                           departure: nil, platform: nil)
                var option = Self.option(request, duration: 600)
                option.transitLegs = [TransitLegDetails(
                    kind: .tram, lineName: nil, shortName: "4", headsign: nil, agencyName: nil,
                    colorHex: nil, textColorHex: nil, boardingStop: boarding, alightStop: alighting,
                    intermediateStops: [], scheduledStart: departure, start: departure,
                    scheduledEnd: arrival, end: arrival, distance: option.distance,
                    duration: option.duration, isRealTime: false, geometry: option.geometry
                )]
                return option
            }
        }
        var trip = draft(start, [], end, schedule: .depart(requested))
        trip.mode = .transit

        let result = try await RoutePlanningEngine(provider: provider).calculate(trip, now: now)

        XCTAssertEqual(provider.requests.map(\.schedule), [.depart(requested)])
        XCTAssertEqual(result.alternatives.compactMap { $0.transitLegs.first?.start },
                       [requested, requested.addingTimeInterval(900)])
    }

    @MainActor
    func testFailedLegKeepsOnlyCompletedSections() async throws {
        let start = point(49.0, 17)
        let middle = point(49.3, 17)
        let end = point(49.6, 17)
        let provider = RecordingRouter { request in
            if request.end == end { throw RoutingIssue.noRoute }
            return [Self.option(request, duration: 30)]
        }
        do {
            _ = try await RoutePlanningEngine(provider: provider).calculate(draft(start, [middle], end))
            XCTFail("An incomplete itinerary must fail")
        } catch let failure as RouteFailure {
            XCTAssertEqual(failure.legIndex, 1)
            XCTAssertEqual(failure.issue, .noRoute)
            XCTAssertEqual(failure.completedLegs.map(\.index), [0])
        }
    }

    @MainActor
    func testOfflineAndStaleCalculationCannotReplaceNewDraft() async throws {
        let suite = "route-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let start = point(49, 17)
        let oldEnd = point(49.1, 17)
        let newEnd = point(49.2, 17)
        let provider = DelayedRouter()
        let session = RoutePlanningSession(engine: RoutePlanningEngine(provider: provider),
                                          library: RouteLibrary(defaults: defaults))
        session.isOffline = { true }
        session.replaceDraft(draft(start, [], oldEnd))
        try await waitFor { session.state == .failed(.offline) }
        XCTAssertEqual(provider.pending.count, 0)
        session.isOffline = { false }
        session.replaceDraft(draft(start, [], oldEnd))
        try await waitFor { provider.pending[oldEnd] != nil }
        session.replaceDraft(draft(start, [], newEnd))
        try await waitFor { provider.pending[newEnd] != nil }

        let new = try XCTUnwrap(provider.pending.removeValue(forKey: newEnd))
        new.1.resume(returning: [Self.option(new.0, duration: 200)])
        try await waitFor { session.selected != nil }
        let old = try XCTUnwrap(provider.pending.removeValue(forKey: oldEnd))
        old.1.resume(returning: [Self.option(old.0, duration: 100)])
        await Task.yield()
        XCTAssertEqual(session.selected?.duration, 200)
        XCTAssertEqual(session.library.recent.count, 1)
    }

    @MainActor
    func testMapKitRequestUsesModePreferencesAndOnlyOneDate() {
        let start = point(49, 17)
        let end = point(49.2, 17)
        let date = Date()
        let drive = AppleRoutingProvider.makeRequest(LegRequest(
            start: start, end: end, mode: .driving, preferences: .init(avoidHighways: true, avoidTolls: true),
            schedule: .arrive(date), wantsAlternatives: true
        ))
        XCTAssertEqual(drive.transportType, .automobile)
        XCTAssertEqual(drive.highwayPreference, .avoid)
        XCTAssertEqual(drive.tollPreference, .avoid)
        XCTAssertTrue(drive.requestsAlternateRoutes)
        XCTAssertNil(drive.departureDate)
        XCTAssertEqual(drive.arrivalDate, date)
        let walk = AppleRoutingProvider.makeRequest(LegRequest(
            start: start, end: end, mode: .walking, preferences: .init(avoidHighways: true, avoidTolls: true),
            schedule: .depart(date), wantsAlternatives: false
        ))
        XCTAssertEqual(walk.transportType, .walking)
        XCTAssertEqual(walk.tollPreference, .any)
        XCTAssertEqual(walk.departureDate, date)
        XCTAssertNil(walk.arrivalDate)
    }

    func testWaypointOrderAndTollAvailability() {
        let a = point(49, 17)
        let b = point(49.1, 17)
        let c = point(49.2, 17)
        let d = point(49.3, 17)
        var route = draft(a, [b], d)
        route.insert(.coordinate(c), beforeStop: 0)
        XCTAssertEqual(route.ordered.compactMap(\.point), [a, c, b, d])
        route.moveStop(from: 1, to: 0)
        XCTAssertEqual(route.ordered.compactMap(\.point), [a, b, c, d])
        route.stops.removeAll { $0.point == b }
        XCTAssertEqual(route.ordered.compactMap(\.point), [a, c, d])
        XCTAssertEqual(RouteFact.combine([.unavailable, .absent]), .unavailable)
        XCTAssertEqual(RouteFact.combine([.unavailable, .present]), .present)
        XCTAssertEqual(RouteFact.combine([.absent, .absent]), .absent)
    }

    @MainActor
    private func waitFor(_ condition: () -> Bool) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Asynchronous test fixture did not complete as expected")
        throw RoutingIssue.unavailable
    }

    @MainActor
    func testSwitchingModeClearsPreviousModeRouteImmediately() async throws {
        let suite = "RoutePlanningTests.modeSwitch.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let router = RecordingRouter { request in
            [Self.option(request, duration: 300, distance: 1200)]
        }
        let session = RoutePlanningSession(
            engine: RoutePlanningEngine(provider: router),
            library: RouteLibrary(defaults: defaults),
            defaults: defaults
        )
        let start = point(49.591, 17.247)
        let end = point(49.598, 17.259)
        session.open(destination: .coordinate(end))
        session.setWaypoint(.coordinate(start), target: .start)
        session.start()
        try await waitFor { session.selected != nil }
        XCTAssertEqual(session.draft.mode, .driving)
        XCTAssertNotNil(session.selected)
        XCTAssertNotNil(session.lastAcceptedPlan)

        session.setMode(.cycling)
        XCTAssertEqual(session.draft.mode, .cycling)
        XCTAssertNil(session.selected, "Switching mode must immediately clear the previous mode's Start-eligible route")
        XCTAssertNil(session.lastAcceptedPlan, "Switching mode must not display a stale driving plan for cycling")
    }

    private func draft(_ start: GeoPoint, _ stops: [GeoPoint], _ end: GeoPoint,
                       schedule: RouteSchedule = .now) -> RouteDraft {
        RouteDraft(start: .coordinate(start), destination: .coordinate(end),
                   stops: stops.map { .coordinate($0) }, schedule: schedule)
    }

    private func point(_ latitude: Double, _ longitude: Double) -> GeoPoint {
        GeoPoint(latitude: latitude, longitude: longitude)!
    }

    fileprivate static func option(_ request: LegRequest, duration: TimeInterval, distance: Double = 200,
                                   detour: Bool = false) -> LegOption {
        var line = [request.start]
        if detour {
            let midpoint = GeoPoint(latitude: (request.start.latitude + request.end.latitude) / 2,
                                    longitude: request.start.longitude + 0.02)!
            line.append(midpoint)
        }
        line.append(request.end)
        return LegOption(name: "", distance: distance, duration: duration, geometry: line, steps: [],
                         notices: [], tolls: .unavailable, highways: .unavailable)
    }
}

@MainActor
private final class RecordingRouter: RoutingProvider {
    var requests: [LegRequest] = []
    let response: (LegRequest) throws -> [LegOption]

    init(_ response: @escaping (LegRequest) throws -> [LegOption]) {
        self.response = response
    }

    func options(for request: LegRequest) async throws -> [LegOption] {
        requests.append(request)
        return try response(request)
    }
}

@MainActor
private final class DelayedRouter: RoutingProvider {
    var pending: [GeoPoint: (LegRequest, CheckedContinuation<[LegOption], any Error>)] = [:]

    func options(for request: LegRequest) async throws -> [LegOption] {
        try await withCheckedThrowingContinuation { pending[request.end] = (request, $0) }
    }
}
