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
            let path = request.url?.path ?? ""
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
                   "agencyName":"DPMO","tripId":"trip-1","cancelled":false,"tripCancelled":false},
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
