import Foundation
import MapKit
import XCTest
@testable import NovaMaps

final class RoadIntelligenceTests: XCTestCase {
    private static let time = Date(timeIntervalSince1970: 1_767_614_400) // Monday, 2026-01-05 12:00 UTC.

    func testRoadGeometryOrientationAndRestrictions() throws {
        let graph = try graph([
            way(1, [1, 2], [point(0), point(100)], ["oneway": "-1", "maxspeed:backward": "50"]),
            way(2, [1, 3], [point(0), point(-100)], [:]),
            way(3, [4, 5], [point(0, north: 8), point(100, north: 8)], ["motorcar": "private"]),
            ["type": "relation", "id": 80, "tags": ["type": "restriction", "restriction": "no_straight_on"],
             "members": [["role": "from", "ref": 1, "type": "way"], ["role": "via", "ref": 1, "type": "node"],
                         ["role": "to", "ref": 2, "type": "way"]]]
        ])
        let road = try XCTUnwrap(graph.ways[1])
        XCTAssertEqual(road.oneWay, .backward)
        XCTAssertFalse(road.allowsDriving(.forward))
        XCTAssertTrue(road.allowsDriving(.backward))
        XCTAssertEqual(graph.ways[3]?.allowsDriving(.backward), false)
        let edges = graph.candidates(at: point(0), radius: 25)
        let a = try XCTUnwrap(edges.first { $0.wayID == 1 })
        let b = try XCTUnwrap(edges.first { $0.wayID == 2 })
        XCTAssertFalse(graph.connected(RoadMatch(edge: a, direction: .backward, fraction: 0.1, distance: 0),
                                       RoadMatch(edge: b, direction: .forward, fraction: 0, distance: 0)))
    }

    func testRefusesPartialGeometryAndPartialResponses() throws {
        var incomplete = way(1, [1, 2], [point(0), point(100)], [:])
        incomplete["geometry"] = []
        XCTAssertThrowsError(try graph([incomplete]))
        XCTAssertThrowsError(try graph([], remark: "runtime error: overpass timed out"))
    }

    func testParallelRoadsAndSingleGPSJump() throws {
        let graph = try graph([
            way(1, [1, 2], [point(0), point(200)], ["highway": "motorway", "maxspeed": "130"]),
            way(2, [3, 4], [point(0, north: 21), point(200, north: 21)], ["highway": "service", "maxspeed": "30"])
        ])
        var matcher = RoadNetworkMatcher()
        XCTAssertNil(match(&matcher, graph, east: 20, at: 0))
        XCTAssertEqual(match(&matcher, graph, east: 32, at: 1)?.edge.wayID, 1)
        XCTAssertNil(match(&matcher, graph, east: 44, north: 21, at: 2))
        XCTAssertNil(match(&matcher, graph, east: 56, north: 10, at: 3))
        XCTAssertEqual(match(&matcher, graph, east: 68, at: 4)?.edge.wayID, 1)
    }

    func testOppositeCarriagewayAndStaleFix() throws {
        let graph = try graph([
            way(1, [1, 2], [point(0), point(200)], ["highway": "motorway"]),
            way(2, [3, 4], [point(200, north: 24), point(0, north: 24)], ["highway": "motorway"])
        ])
        var matcher = RoadNetworkMatcher()
        XCTAssertNil(match(&matcher, graph, east: 180, north: 24, course: 270, at: 0))
        XCTAssertEqual(match(&matcher, graph, east: 169, north: 24, course: 270, at: 1)?.edge.wayID, 2)
        XCTAssertNil(match(&matcher, graph, east: 145, north: 24, course: 270, at: 10))
        XCTAssertNil(match(&matcher, graph, east: 130, north: 24, accuracy: 80, course: 270, at: 11))
    }

    @MainActor
    func testRoadSetupPersistsSkipAndPreservesExistingObjectPreferences() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let settings = NavigationSettings(defaults: defaults)
        XCTAssertTrue(settings.needsRoadSetup)
        XCTAssertFalse(settings.road.enabled)
        settings.completeRoadSetup(enable: false)
        XCTAssertFalse(NavigationSettings(defaults: defaults).needsRoadSetup)

        settings.road.showStopSigns = false
        settings.road.enabled = true
        let reopened = NavigationSettings(defaults: defaults)
        XCTAssertFalse(reopened.needsRoadSetup)
        XCTAssertTrue(reopened.road.enabled)
        XCTAssertTrue(reopened.road.showTrafficSignals)
        XCTAssertFalse(reopened.road.showStopSigns)
        XCTAssertTrue(reopened.road.showRailwayCrossings)
    }

    func testRoadObjectsContinueAlongBackwardTravelBearing() throws {
        let graph = try graph([
            way(1, [1, 2], [point(0), point(100)], ["name": "Main"]),
            way(2, [1, 3], [point(0), point(-30)], ["name": "Main"]),
            way(3, [1, 4], [point(0), point(0, north: 30)], ["name": "Side street"]),
            ["type": "node", "id": 3, "lat": point(-30).latitude, "lon": point(-30).longitude,
             "tags": ["highway": "traffic_signals"]],
            ["type": "node", "id": 4, "lat": point(0, north: 30).latitude, "lon": point(0, north: 30).longitude,
             "tags": ["highway": "stop"]]
        ])
        let edge = try XCTUnwrap(graph.candidates(at: point(25), radius: 5).first { $0.wayID == 1 })
        let match = RoadMatch(edge: edge, direction: .backward, fraction: 0.25, distance: 0)
        let objects = RoadObjectsEngine.extractAhead(in: graph, match: match,
                                                    includeSignals: true, includeStops: true, includeCrossings: true)
        XCTAssertEqual(objects.map(\.nodeID), [3])
    }

    func testIndependentRouteFindsSignalAfterTurn() throws {
        let junction = point(30)
        let signal = point(30, north: 35)
        let graph = try graph([
            way(1, [1, 2], [point(0), junction], ["name": "Main"]),
            way(2, [2, 3], [junction, point(65)], ["name": "Main"]),
            way(3, [2, 4], [junction, signal], ["name": "Side street"]),
            ["type": "node", "id": 4, "lat": signal.latitude, "lon": signal.longitude,
             "tags": ["highway": "traffic_signals"]]
        ])
        let edge = try XCTUnwrap(graph.candidates(at: point(10), radius: 5).first { $0.wayID == 1 })
        let match = RoadMatch(edge: edge, direction: .forward, fraction: 1.0 / 3, distance: 0)
        let objects = RoadObjectsEngine.extractAhead(in: graph, match: match,
                                                    includeSignals: true, includeStops: true, includeCrossings: true) { distance in
            distance <= 20 ? self.point(10 + distance) : self.point(30, north: distance - 20)
        }
        XCTAssertEqual(objects.map(\.nodeID), [4])
    }

    @MainActor
    func testAddingLaterRoadObjectKeepsExistingMapAnnotation() throws {
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let manager = RouteOverlayManager()
        var content = RouteMapContent()
        content.markers.append(.init(point: point(25), title: "Signal", kind: .roadObject(.trafficSignal, passed: false)))
        manager.update(on: map, content: content)
        let first = try XCTUnwrap(map.annotations.first)
        content.markers.append(.init(point: point(50), title: "STOP", kind: .roadObject(.stopSign, passed: false)))
        manager.update(on: map, content: content)
        XCTAssertTrue(map.annotations.contains { ($0 as AnyObject) === (first as AnyObject) })
        XCTAssertEqual(manager.diagnostics.roadObjectAnnotationCount, 2)
    }

    func testCrossingDoesNotConnectBridgeAndUnderlyingRoad() throws {
        let graph = try graph([
            way(5, [1, 2], [point(0), point(120)], ["bridge": "yes", "layer": "1"]),
            way(6, [3, 4], [point(60, north: -70), point(60, north: 70)], ["tunnel": "yes", "layer": "-1"])
        ])
        var matcher = RoadNetworkMatcher()
        XCTAssertNil(match(&matcher, graph, east: 44, at: 0))
        XCTAssertEqual(match(&matcher, graph, east: 58, at: 1)?.edge.wayID, 5)
        XCTAssertNil(match(&matcher, graph, east: 60, north: 28, course: 0, at: 2))
        XCTAssertEqual(graph.ways[5]?.structure(), .bridge)
        XCTAssertEqual(graph.ways[6]?.structure(), .tunnel)
    }

    func testRampAndMainRoadRemainUncertainUntilSeparated() throws {
        let graph = try graph([
            way(1, [1, 2], [point(0), point(130)], ["highway": "motorway"]),
            way(2, [1, 3], [point(0), point(130, north: 38)], ["highway": "motorway_link", "oneway": "yes"])
        ])
        var matcher = RoadNetworkMatcher()
        XCTAssertNil(match(&matcher, graph, east: 7, north: 2, accuracy: 12, course: 78, at: 0))
        XCTAssertNil(match(&matcher, graph, east: 68, north: 20, course: 74, at: 1))
        XCTAssertEqual(match(&matcher, graph, east: 81, north: 24, course: 74, at: 2)?.edge.wayID, 2)
    }

    func testSpeedUnitsSymbolsAndConflictingLaneLimits() throws {
        XCTAssertEqual(RoadSpeedLimit("35 mph"), .miles(35))
        XCTAssertEqual(RoadSpeedLimit("80 km/h"), .kilometers(80))
        XCTAssertEqual(RoadSpeedLimit("none"), .unlimited)
        XCTAssertEqual(RoadSpeedLimit("signals"), .electronic)
        XCTAssertEqual(RoadSpeedLimit("variable"), .variable)
        XCTAssertEqual(RoadSpeedLimit("walk"), .walking)
        XCTAssertEqual(RoadSpeedLimit("CZ:urban"), .unsupported)
        XCTAssertNil(RoadSpeedLimit("signals").numeric)
        var road = try road(["maxspeed": "50", "maxspeed:backward": "40"])
        XCTAssertEqual(SpeedLimitResolver.resolve(road, direction: .backward, at: Self.time, zone: nil), .kilometers(40))
        road = try self.road(["maxspeed": "50", "oneway": "yes", "lanes": "2", "maxspeed:lanes": "50|30"])
        XCTAssertNil(SpeedLimitResolver.resolve(road, direction: .forward, at: Self.time, zone: nil))
    }

    func testConditionalLimitsUseRoadTimeZoneAndSuppressUnknownConditions() throws {
        let time = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-01-05T07:15:00Z"))
        let prague = TimeZone(identifier: "Europe/Prague")
        let london = TimeZone(identifier: "Europe/London")
        let expression = "30 @ (Mo-Fr 08:00-17:00)"
        XCTAssertEqual(ConditionalSpeedLimitResolver.evaluate(expression, at: time, zone: prague), .active(.kilometers(30)))
        XCTAssertEqual(ConditionalSpeedLimitResolver.evaluate(expression, at: time, zone: london), .inactive)
        XCTAssertNil(ConditionalSpeedLimitResolver.evaluate(expression, at: time, zone: nil))
        let road = try road(["maxspeed": "90", "maxspeed:conditional": "70 @ wet"])
        XCTAssertNil(SpeedLimitResolver.resolve(road, direction: .forward, at: time, zone: prague))
        let night = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-07-07T01:15:00Z"))
        XCTAssertEqual(ConditionalSpeedLimitResolver.evaluate("40 @ (Mo 22:00-05:00)", at: night, zone: prague),
                       .active(.kilometers(40)))
    }

    func testOverspeedToleranceHysteresisAndCooldown() {
        var alerts = RoadAlertCoordinator()
        func update(_ speed: Double?, at seconds: Double) -> Bool {
            alerts.update(speed: speed, limit: .kilometers(30), tolerance: 3.6, now: Self.time.addingTimeInterval(seconds))
        }
        XCTAssertFalse(update(9.2, at: 0))
        XCTAssertFalse(update(10.0, at: 1))
        XCTAssertTrue(update(10.1, at: 3))
        XCTAssertTrue(alerts.overspeed)
        XCTAssertFalse(update(9, at: 4))
        XCTAssertTrue(alerts.overspeed)
        XCTAssertFalse(update(8.4, at: 5))
        XCTAssertFalse(alerts.overspeed)
        XCTAssertFalse(update(10, at: 6))
        XCTAssertFalse(update(10, at: 8))
        XCTAssertTrue(alerts.overspeed)
        XCTAssertFalse(update(nil, at: 9))
        XCTAssertFalse(alerts.overspeed)
    }

    func testLiveQueryIsBoundedAndIncludesTopology() {
        let query = OverpassClient.query(RoadTile(at: point(0))!)
        XCTAssertTrue(query.contains("[timeout:20][maxsize:33554432]"))
        XCTAssertTrue(query.contains(".roads out body geom"))
        XCTAssertTrue(query.contains("rel(bw.roads)[type=restriction]"))
        XCTAssertLessThan(query.utf8.count, 1_000)
    }

    func testCacheHitAndClear() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let time = Date()
        let json = try data([way(1, [1, 2], [point(0), point(100)], [:])], at: time)
        let calls = Calls()
        let provider = OSMRoadDataProvider(directory: folder, transport: { _ in
            await calls.record()
            return (json, HTTPURLResponse(url: OverpassClient.endpoint, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }, clock: { time })
        let tile = try XCTUnwrap(RoadTile(at: point(0)))
        _ = try await provider.load(tile)
        _ = try await provider.load(tile)
        let count = await calls.count
        let before = await provider.cachedBytes()
        XCTAssertEqual(count, 1)
        XCTAssertGreaterThan(before, 0)
        await provider.clear()
        let after = await provider.cachedBytes()
        XCTAssertEqual(after, 0)
    }

    func test429RetryAfterPreventsAdditionalRequests() async throws {
        let now = Date()
        let calls = Calls()
        let clock = Clock(now)
        let provider = OSMRoadDataProvider(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString),
                                           transport: { _ in
            await calls.record()
            return (Data(), HTTPURLResponse(url: OverpassClient.endpoint, statusCode: 429, httpVersion: nil,
                                           headerFields: ["Retry-After": "120"])!)
        }, clock: { clock.time })
        let tile = try XCTUnwrap(RoadTile(at: point(0)))
        do { _ = try await provider.load(tile); XCTFail("Expected rate limit") }
        catch { XCTAssertEqual(error as? RoadDataError, .http(429)) }
        clock.advance(35)
        do { _ = try await provider.load(tile); XCTFail("Expected server cooldown") }
        catch { XCTAssertEqual(error as? RoadDataError, .deferred) }
        let count = await calls.count
        XCTAssertEqual(count, 1)
    }

    private actor Calls {
        private(set) var count = 0
        func record() { count += 1 }
    }

    private final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Date
        init(_ value: Date) { self.value = value }
        var time: Date { lock.withLock { value } }
        func advance(_ seconds: TimeInterval) { lock.withLock { value = value.addingTimeInterval(seconds) } }
    }

    private func point(_ east: Double, north: Double = 0) -> GeoPoint {
        GeoPoint(latitude: 49.591 + north / 111_195, longitude: 17.247 + east / 72_000)!
    }

    private func way(_ id: Int64, _ ids: [Int64], _ points: [GeoPoint], _ tags: [String: String]) -> [String: Any] {
        ["id": id, "type": "way", "nodes": ids, "geometry": points.map { ["lat": $0.latitude, "lon": $0.longitude] },
         "tags": tags.merging(["highway": "residential"]) { value, _ in value }]
    }

    private func data(_ elements: [[String: Any]], at time: Date, remark: String? = nil) throws -> Data {
        var payload: [String: Any] = ["osm3s": ["timestamp_osm_base": ISO8601DateFormatter().string(from: time)], "elements": elements]
        if let remark { payload["remark"] = remark }
        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func road(_ tags: [String: String]) throws -> RoadWay {
        try XCTUnwrap(graph([way(1, [1, 2], [point(0), point(100)], tags)]).ways[1])
    }

    private func graph(_ elements: [[String: Any]], remark: String? = nil) throws -> RoadGraph {
        try RoadGraph(data: data(elements, at: Self.time, remark: remark), tile: XCTUnwrap(RoadTile(at: point(0))), fetchedAt: Self.time)
    }

    private func match(_ matcher: inout RoadNetworkMatcher, _ graph: RoadGraph, east: Double, north: Double = 0,
                       accuracy: Double = 6, course: Double = 90, at offset: Double) -> RoadMatch? {
        let time = Self.time.addingTimeInterval(offset)
        return matcher.receive(NavigationFix(point: point(east, north: north), time: time, accuracy: accuracy,
                                             speed: 11, speedAccuracy: 1, course: course, courseAccuracy: 5,
                                             compass: nil, simulated: true), graph: graph, now: time)
    }
}
