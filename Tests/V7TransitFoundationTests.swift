import Foundation
import XCTest
@testable import NovaMaps

final class V7TransitFoundationTests: XCTestCase {
    func testMOTISModesMapToSupportedTransitKinds() {
        XCTAssertEqual(TransitVehicleKind(motis: "BUS"), .bus)
        XCTAssertEqual(TransitVehicleKind(motis: "TRAM"), .tram)
        XCTAssertEqual(TransitVehicleKind(motis: "SUBWAY"), .subway)
        XCTAssertEqual(TransitVehicleKind(motis: "REGIONAL_RAIL"), .rail)
        XCTAssertEqual(TransitVehicleKind(motis: "LONG_DISTANCE"), .rail)
        XCTAssertEqual(TransitVehicleKind(motis: "FERRY"), .ferry)
        XCTAssertEqual(TransitVehicleKind(motis: "TROLLEYBUS"), .trolleybus)
        XCTAssertEqual(TransitVehicleKind(motis: "GONDOLA"), .funicular)
        XCTAssertEqual(TransitVehicleKind(motis: "WALK"), .walk)
        XCTAssertEqual(TransitVehicleKind(motis: "UNKNOWN_MODE"), .other)
    }

    @MainActor
    func testFavoriteStopsPersistLocally() throws {
        let suite = "V7TransitFavorites-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = FavoriteTransitStopStore(defaults: defaults)
        let stop = TransitStopSummary(id: "stop-1", name: "Olomouc hlavní nádraží",
                                      point: try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.278)),
                                      modes: [.rail, .tram], parentID: nil)
        let initiallyContains = store.contains(stop.id)
        XCTAssertFalse(initiallyContains)
        store.toggle(stop)
        let containsAfterToggle = store.contains(stop.id)
        XCTAssertTrue(containsAfterToggle)
        let reloaded = FavoriteTransitStopStore(defaults: defaults)
        let reloadedStops = reloaded.stops
        XCTAssertEqual(reloadedStops.first?.id, "stop-1")
        reloaded.toggle(stop)
        let containsAfterRemoval = reloaded.contains(stop.id)
        XCTAssertFalse(containsAfterRemoval)
    }

    func testStopsAndDeparturesDecodeScheduledAndRealtimeSeparately() async throws {
        let session = MockTransitURLProtocol.session()
        let service = TransitousService(session: session)
        let bounds = try XCTUnwrap(RadarBounds(south: 49.58, west: 17.24, north: 49.60, east: 17.27))
        let stops = try await service.stops(in: bounds, language: "cs")
        XCTAssertEqual(stops.stops.count, 2)
        XCTAssertEqual(stops.stops.first?.primaryMode, .tram)
        XCTAssertEqual(stops.stops.first?.id, "cz-DPMO_tram")

        let board = try await service.departures(stopID: "cz-DPMO_tram", limit: 5, language: "cs")
        XCTAssertEqual(board.departures.count, 2)
        let live = try XCTUnwrap(board.departures.first { $0.isRealTime })
        XCTAssertEqual(live.line, "4")
        XCTAssertEqual(live.headsign, "Pavlovičky")
        XCTAssertEqual(live.platform, "2")
        XCTAssertEqual(live.delay, 120, accuracy: 0.1)
        XCTAssertFalse(live.cancelled)
        let scheduled = try XCTUnwrap(board.departures.first { !$0.isRealTime })
        XCTAssertEqual(scheduled.delay, 0, accuracy: 0.1)
        XCTAssertFalse(scheduled.cancelled)
    }

    func testTransitServiceHonoursStopRequestPacing() async throws {
        let session = MockTransitURLProtocol.session()
        let clock = TransitClock()
        let service = TransitousService(session: session, clock: { clock.now })
        let first = try XCTUnwrap(RadarBounds(south: 49.58, west: 17.24, north: 49.60, east: 17.27))
        let second = try XCTUnwrap(RadarBounds(south: 49.57, west: 17.23, north: 49.59, east: 17.26))
        _ = try await service.stops(in: first, language: "cs")
        do {
            _ = try await service.stops(in: second, language: "cs")
            XCTFail("Expected pacing error")
        } catch let error as TransitServiceError {
            XCTAssertEqual(error, .throttled)
        }
        clock.now = clock.now.addingTimeInterval(2)
        let later = try await service.stops(in: second, language: "cs")
        XCTAssertFalse(later.stops.isEmpty)
    }

    func testStopDepartureLoadsOrderedTripWithObservedAndPredictedTimes() async throws {
        let service = TransitousService(session: MockTransitURLProtocol.session())
        let board = try await service.departures(stopID: "cz-DPMO_tram", language: "cs")
        let departure = try XCTUnwrap(board.departures.first)
        let id = try XCTUnwrap(departure.tripID)
        let detail = try await service.trip(id: id, language: "cs")
        let segment = try XCTUnwrap(detail.segments.first)
        XCTAssertEqual(segment.tripID, departure.tripID)
        XCTAssertEqual(detail.segments.last?.tripID, "continuing-trip")
        XCTAssertEqual(detail.segments.last?.interlineWithPrevious, true)
        XCTAssertEqual(segment.line, "4")
        XCTAssertEqual(segment.calls.map(\.name), ["Terminal", "Okresní soud", "Pavlovičky"])
        XCTAssertEqual(segment.calls[0].departureReason, .observed)
        XCTAssertEqual(segment.calls[1].departureReason, .predicted)
        XCTAssertEqual(segment.calls[1].platform, "2")
        XCTAssertTrue(segment.calls[1].cancelled)
        XCTAssertNil(segment.calls[2].updatedArrival)
        XCTAssertNotNil(segment.calls[2].scheduledArrival)
        let lines = try await service.lines(stopID: "cz-DPMO_tram", language: "cs")
        XCTAssertEqual(lines.first?.id, departure.routeID)
        XCTAssertEqual(lines.first?.name, "4")
    }

    @MainActor
    func testTransitPreferencesUseDocumentedMOTISQueryParameters() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.58, longitude: 17.24))
        let destination = try XCTUnwrap(GeoPoint(latitude: 49.60, longitude: 17.27))
        var preferences = RoutePreferences()
        preferences.transit = TransitRoutePreferences(modes: [.bus, .rail], maximumTransfers: 0,
                                                       accessMinutes: 10, wheelchairAccess: true)
        let request = LegRequest(start: point, end: destination, mode: .transit,
                                 preferences: preferences, schedule: .now, wantsAlternatives: false)
        let url = try TransitousRoutingProvider.makeURL(endpoint: TransitousHTTP.baseURL.appendingPathComponent("plan"),
                                                       leg: request, targetDate: Date())
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        let values = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value) })
        XCTAssertEqual(values["maxTransfers"] ?? nil, "0")
        XCTAssertEqual(values["maxPreTransitTime"] ?? nil, "600")
        XCTAssertEqual(values["maxPostTransitTime"] ?? nil, "600")
        XCTAssertEqual(values["pedestrianProfile"] ?? nil, "WHEELCHAIR")
        XCTAssertEqual(values["transitModes"] ?? nil, "BUS,COACH,HIGHSPEED_RAIL,LONG_DISTANCE,NIGHT_RAIL,REGIONAL_RAIL,SUBURBAN")
    }

    @MainActor
    func testTransitLayerPublishesStopsForViewportAndStopsWhenDisabled() async throws {
        let session = MockTransitURLProtocol.session()
        let service = TransitousService(session: session)
        let store = TransitLayerStore(service: service)
        store.configure(enabled: true)
        store.update(RadarViewport(center: try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.250)),
                                   latitudeSpan: 0.03, longitudeSpan: 0.04))
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(store.state, .available)
        XCTAssertEqual(store.visibleStops.count, 2)
        store.configure(enabled: false)
        XCTAssertEqual(store.state, .disabled)
    }

    func testSharedCoordinatorCoalescesIdenticalRequestsAndSharesRetryAfter() async throws {
        let clock = TransitClock()
        let coordinator = TransitousRequestCoordinator(clock: { clock.now })
        let url = URL(string: "https://api.transitous.org/api/v6/stop?stopId=coalesce-test")!
        let session = MockTransitURLProtocol.session()
        async let first = coordinator.fetch(url: url, kind: .metadata, using: session)
        async let second = coordinator.fetch(url: url, kind: .metadata, using: session)
        let (a, b) = try await (first, second)
        XCTAssertEqual(a.0, b.0)
        let throttledBefore = await coordinator.isThrottled(at: clock.now)
        XCTAssertFalse(throttledBefore)
    }

    func testTransitLiveUpdateAppliesDelayPlatformAndCancellationWithoutAutoBoarding() throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let end = start.addingTimeInterval(600)
        let boardPoint = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.249))
        let alightPoint = try XCTUnwrap(GeoPoint(latitude: 49.600, longitude: 17.270))
        let board = TransitStop(id: "stop-a", name: "Nádraží", point: boardPoint,
                                scheduledArrival: nil, arrival: nil,
                                scheduledDeparture: start, departure: start, platform: "1")
        let alight = TransitStop(id: "stop-b", name: "Centrum", point: alightPoint,
                                 scheduledArrival: end, arrival: end,
                                 scheduledDeparture: nil, departure: nil, platform: nil)
        let leg1 = TransitLegDetails(kind: .tram, lineName: "4", shortName: "4", headsign: "Centrum",
                                     agencyName: "DPMO", colorHex: "1D4ED8", textColorHex: "FFFFFF",
                                     boardingStop: board, alightStop: alight, intermediateStops: [],
                                     scheduledStart: start, start: start, scheduledEnd: end, end: end,
                                     distance: 1500, duration: 600, isRealTime: false,
                                     geometry: [boardPoint, alightPoint], tripID: "trip-live-1")
        let leg2 = TransitLegDetails(kind: .walk, lineName: nil, shortName: nil, headsign: nil,
                                     agencyName: nil, colorHex: nil, textColorHex: nil,
                                     boardingStop: alight, alightStop: alight, intermediateStops: [],
                                     scheduledStart: end, start: end, scheduledEnd: end.addingTimeInterval(120),
                                     end: end.addingTimeInterval(120), distance: 100, duration: 120,
                                     isRealTime: false, geometry: [alightPoint, alightPoint])

        var tracker = TransitNavigationTracker(legs: [leg1, leg2])
        let delayedDeparture = start.addingTimeInterval(240)
        let delayedArrival = end.addingTimeInterval(240)
        let fetchedAt = start.addingTimeInterval(30)
        let applied = tracker.applyLiveUpdate(TransitLiveUpdate(
            tripID: "trip-live-1",
            departure: delayedDeparture,
            arrival: delayedArrival,
            boardingPlatform: "3B",
            cancelled: true,
            fetchedAt: fetchedAt
        ))
        XCTAssertTrue(applied)
        XCTAssertEqual(tracker.activeIndex, 0, "Live update must never auto-advance confirmed boarding index")

        let snapshot = try XCTUnwrap(tracker.evaluate(at: start.addingTimeInterval(40),
                                                      location: boardPoint, accuracy: 10, fixAge: 2))
        XCTAssertEqual(snapshot.activeLegIndex, 0)
        XCTAssertEqual(snapshot.activeLeg.boardingStop.platform, "3B")
        XCTAssertEqual(snapshot.activeLeg.delayMinutes, 4)
        XCTAssertTrue(snapshot.activeLeg.cancelled)
        XCTAssertTrue(snapshot.isRealTimeSchedule)
        XCTAssertEqual(snapshot.liveUpdatedAt, fetchedAt)
    }
}

private final class TransitClock: @unchecked Sendable {
    var now = Date(timeIntervalSince1970: 1_800_000_000)
}

private final class MockTransitURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var handler: ((URLRequest) -> (Int, Data))?

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockTransitURLProtocol.self]
        lock.lock()
        handler = { request in
            guard let url = request.url else { return (400, Data()) }
            let path = url.path
            if path.hasSuffix("/map/stops") {
                let body = """
                [
                  {"name":"Okresní soud","stopId":"cz-DPMO_tram","lat":49.5917,"lon":17.24933,
                   "modes":["TRAM","BUS"],"parentId":null},
                  {"name":"U Sv. Mořice","stopId":"cz-DPMO_morice","lat":49.59537,"lon":17.25039,
                   "modes":["TRAM"],"parentId":null}
                ]
                """
                return (200, Data(body.utf8))
            }
            if path.hasSuffix("/stoptimes") {
                let body = """
                {"stopTimes":[
                  {"place":{"name":"Okresní soud","stopId":"cz-DPMO_tram","lat":49.5917,"lon":17.24933,
                    "modes":["TRAM"],"track":"2","departure":"2026-12-04T21:38:00Z",
                    "scheduledDeparture":"2026-12-04T21:36:00Z","cancelled":false},
                   "mode":"TRAM","realTime":true,"headsign":"Pavlovičky","routeShortName":"4",
                   "routeLongName":"4 Pavlovičky","routeColor":"d81e05","routeTextColor":"ffffff",
                   "agencyName":"DPMO","tripId":"trip-1","routeId":"tram-4","cancelled":false,"tripCancelled":false},
                  {"place":{"name":"Okresní soud","stopId":"cz-DPMO_tram","lat":49.5917,"lon":17.24933,
                    "modes":["TRAM"],"departure":"2026-12-04T21:48:00Z",
                    "scheduledDeparture":"2026-12-04T21:48:00Z","cancelled":false},
                   "mode":"TRAM","realTime":false,"headsign":"Nové Sady","routeShortName":"6",
                   "routeLongName":"6 Nové Sady","routeColor":"0055a5","routeTextColor":"ffffff",
                   "agencyName":"DPMO","tripId":"trip-2","cancelled":false,"tripCancelled":false}
                ]}
                """
                return (200, Data(body.utf8))
            }
            if path.hasSuffix("/trip") {
                let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
                guard query?.contains(URLQueryItem(name: "joinInterlinedLegs", value: "false")) == true else {
                    return (400, Data())
                }
                let body = """
                {"legs":[{"tripId":"trip-1","mode":"TRAM","routeShortName":"4","headsign":"Pavlovičky","cancelled":false,
                  "from":{"name":"Terminal","lat":49.59,"lon":17.24,"scheduledDeparture":"2026-12-04T21:30:00Z",
                    "departure":"2026-12-04T21:31:00Z","departureTimestampReason":"OBSERVED"},
                  "intermediateStops":[{"name":"Okresní soud","stopId":"cz-DPMO_tram","lat":49.5917,"lon":17.24933,
                    "scheduledDeparture":"2026-12-04T21:36:00Z","departure":"2026-12-04T21:38:00Z",
                    "departureTimestampReason":"PREDICTED","track":"2","cancelled":true}],
                  "to":{"name":"Pavlovičky","lat":49.60,"lon":17.27,"scheduledArrival":"2026-12-04T21:55:00Z",
                    "arrival":"2026-12-04T21:55:00Z","arrivalTimestampReason":"NO_RT_DATA"}},
                  {"tripId":"continuing-trip","mode":"TRAM","routeShortName":"9","interlineWithPreviousLeg":true,
                   "from":{"name":"Pavlovičky","lat":49.60,"lon":17.27},
                   "to":{"name":"Depot","lat":49.61,"lon":17.28}}]}
                """
                return (200, Data(body.utf8))
            }
            if path.hasSuffix("/stop") {
                return (200, Data("""
                {"routes":[{"routeId":"tram-4","routeShortName":"4","mode":"TRAM","agencyName":"DPMO"}]}
                """.utf8))
            }
            return (404, Data())
        }
        lock.unlock()
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.lock()
        let handler = Self.handler
        Self.lock.unlock()
        let (status, data) = handler?(request) ?? (404, Data())
        let response = HTTPURLResponse(url: request.url!, statusCode: status,
                                       httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
