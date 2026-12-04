import Foundation
import XCTest
@testable import NovaMaps

final class V7RadarEngineTests: XCTestCase {
    func testRadarQueryRetrievesStandaloneNodesAndEnforcementRelations() throws {
        let bounds = try XCTUnwrap(RadarBounds(south: 49.55, west: 17.20, north: 49.64, east: 17.32))
        let query = RadarOverpassQuery.query(bounds)
        XCTAssertTrue(query.contains("node[\"highway\"=\"speed_camera\"]"))
        XCTAssertTrue(query.contains("relation[\"type\"=\"enforcement\"]"))
        XCTAssertTrue(query.contains("average_speed"))
        XCTAssertTrue(query.contains("out geom"))
        XCTAssertFalse(query.contains("speed_display"))
    }

    func testParserRetainsRealOlomoucStandaloneCameras() throws {
        let now = Date()
        let bounds = try XCTUnwrap(RadarBounds(south: 49.55, west: 17.20, north: 49.64, east: 17.32))
        let result = try RadarOverpassParser.parse(Data(Self.olomoucReply(now: now).utf8), bounds: bounds, now: now)
        XCTAssertEqual(result.markers.count, 4)
        XCTAssertEqual(result.parsedCandidates, 4)
        XCTAssertEqual(result.receivedElements, 4)
        let directed = try XCTUnwrap(result.markers.first { $0.osmID == 13734831936 })
        XCTAssertEqual(directed.kind, .fixedSpeed)
        XCTAssertEqual(directed.directionDegrees ?? 0, 260, accuracy: 0.01)
        XCTAssertEqual(directed.limit?.numeric?.value, 50)
        XCTAssertEqual(directed.evidence, .mappedNode)
        let both = try XCTUnwrap(result.markers.first { $0.osmID == 9550076237 })
        XCTAssertEqual(both.directionRaw, "both")
        XCTAssertNil(both.directionDegrees)
        let anonymous = try XCTUnwrap(result.markers.first { $0.osmID == 33335745 })
        XCTAssertNil(anonymous.directionDegrees)
        XCTAssertNil(anonymous.limit)
    }

    func testParserMergesNodeAndRelationDeviceWithoutMergingIndependentDevices() throws {
        let now = Date()
        let bounds = try XCTUnwrap(RadarBounds(south: 49.58, west: 17.24, north: 49.60, east: 17.27))
        let result = try RadarOverpassParser.parse(Data(Self.relationReply(now: now).utf8), bounds: bounds, now: now)
        let merged = try XCTUnwrap(result.markers.first { $0.id == "node-10" })
        XCTAssertEqual(merged.kind, .fixedSpeed)
        XCTAssertEqual(merged.relationID, 900)
        XCTAssertEqual(merged.evidence, .coincidentNodeAndRelation)
        XCTAssertEqual(merged.limit?.numeric?.value, 50)
        let offRoad = try XCTUnwrap(result.markers.first { $0.id == "node-11" })
        XCTAssertEqual(offRoad.relationID, 900)
        XCTAssertEqual(offRoad.point.latitude, 49.5905, accuracy: 0.00001)
        let independent = try XCTUnwrap(result.markers.first { $0.id == "node-12" })
        XCTAssertNil(independent.relationID)
        XCTAssertEqual(result.markers.filter { $0.kind == .fixedSpeed }.count, 3)
    }

    func testAverageRelationProducesStartAndEndBoundariesWithMappedLength() throws {
        let now = Date()
        let bounds = try XCTUnwrap(RadarBounds(south: 49.58, west: 17.24, north: 49.60, east: 17.27))
        let result = try RadarOverpassParser.parse(Data(Self.averageReply(now: now).utf8), bounds: bounds, now: now)
        let start = try XCTUnwrap(result.markers.first { $0.id == "rel-901-start" })
        let end = try XCTUnwrap(result.markers.first { $0.id == "rel-901-end" })
        XCTAssertEqual(start.kind, .averageSpeed)
        XCTAssertEqual(start.role, .sectionStart)
        XCTAssertEqual(end.role, .sectionEnd)
        XCTAssertEqual(start.relationID, 901)
        XCTAssertNotNil(start.sectionLength)
        XCTAssertGreaterThan(start.sectionLength ?? 0, 100)
    }

    @MainActor
    @MainActor
    func testRadarLayerShowsMarkersWithoutNavigationAndRequiresConsent() async throws {
        let provider = FakeRadarProvider(result: Self.fetchResult(point: try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))))
        let store = RadarLayerStore(provider: provider)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        options.fixedCameras = true
        store.configure(options: options, hasConsent: false)
        XCTAssertEqual(store.state, .consentRequired)

        store.configure(options: options, hasConsent: true)
        store.update(RadarViewport(center: GeoPoint(latitude: 49.591, longitude: 17.247)!, latitudeSpan: 0.03, longitudeSpan: 0.04))
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(store.state, .available)
        XCTAssertEqual(store.visibleMarkers.count, 1)
        XCTAssertEqual(store.visibleMarkers.first?.kind, .fixedSpeed)
        XCTAssertTrue(store.diagnostics.phase == "available")
    }

    @MainActor
    func testRadarLayerFiltersCategoriesAndHonoursRegionalPolicy() async throws {
        let provider = FakeRadarProvider(result: Self.fetchResult(point: try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))))
        let store = RadarLayerStore(provider: provider)
        var options = NavigationSettings.RoadValues()
        options.radarMapEnabled = true
        options.fixedCameras = false
        store.configure(options: options, hasConsent: true)
        store.update(RadarViewport(center: GeoPoint(latitude: 49.591, longitude: 17.247)!, latitudeSpan: 0.03, longitudeSpan: 0.04))
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(store.state, .empty)
        XCTAssertTrue(store.visibleMarkers.isEmpty)

        let restricted = RadarLayerStore(provider: provider)
        options.fixedCameras = true
        restricted.configure(options: options, hasConsent: true)
        restricted.update(RadarViewport(center: GeoPoint(latitude: 50.0, longitude: 8.0)!, latitudeSpan: 0.03, longitudeSpan: 0.04))
        XCTAssertTrue([.regionRestricted, .regionUnknown].contains(restricted.state))
    }
    func testStandaloneCameraApproachRequiresDirectionAndRejectsOppositeCarriageway() throws {
        let graph = try Self.roadGraph(nodes: """
        {"type":"node","id":2,"lat":49.591,"lon":17.248,"tags":{"highway":"speed_camera","direction":"90","maxspeed":"50"}}
        """, oneWay: false)
        let provider = SpeedCameraProvider(graph: graph)
        let edge = try XCTUnwrap(graph.edges(at: 1).first { $0.wayID == 1 && $0.index == 0 })
        let forward = RoadMatch(edge: edge, direction: .forward, fraction: 0.1, distance: 0)
        let encounter = provider.approach(for: forward, speed: 14, graph: graph, lead: { _ in 250 })
        XCTAssertEqual(encounter?.kind, .fixedSpeed)
        XCTAssertEqual(encounter?.limit?.numeric?.value, 50)
        XCTAssertEqual(encounter?.encounterID, "node-2")

        let backward = RoadMatch(edge: edge, direction: .backward, fraction: 0.1, distance: 0)
        XCTAssertNil(provider.approach(for: backward, speed: 14, graph: graph, lead: { _ in 250 }))
    }

    func testUnknownDirectionIsVisibleButNeverActionable() throws {
        let graph = try Self.roadGraph(nodes: """
        {"type":"node","id":2,"lat":49.591,"lon":17.248,"tags":{"highway":"speed_camera"}}
        """, oneWay: false)
        let provider = SpeedCameraProvider(graph: graph)
        let edge = try XCTUnwrap(graph.edges(at: 1).first { $0.wayID == 1 && $0.index == 0 })
        let match = RoadMatch(edge: edge, direction: .forward, fraction: 0.1, distance: 0)
        XCTAssertNil(provider.approach(for: match, speed: 14, graph: graph, lead: { _ in 250 }))
        XCTAssertEqual(provider.markers(for: match).first?.kind, .fixedSpeed)
    }

    func testOneWayEvidenceAllowsAlertWithoutDirectionTag() throws {
        let graph = try Self.roadGraph(nodes: """
        {"type":"node","id":2,"lat":49.591,"lon":17.248,"tags":{"highway":"speed_camera"}}
        """, oneWay: true)
        let provider = SpeedCameraProvider(graph: graph)
        let edge = try XCTUnwrap(graph.edges(at: 1).first { $0.wayID == 1 && $0.index == 0 })
        let match = RoadMatch(edge: edge, direction: .forward, fraction: 0.1, distance: 0)
        XCTAssertEqual(provider.approach(for: match, speed: 14, graph: graph, lead: { _ in 250 })?.kind, .fixedSpeed)
    }

    func testCameraOnNextUnambiguousWayIsDetectedOnApproach() throws {
        let graph = try Self.twoWayGraph()
        let provider = SpeedCameraProvider(graph: graph)
        let first = try XCTUnwrap(graph.edges(at: 1).first { $0.wayID == 1 && $0.index == 0 })
        let match = RoadMatch(edge: first, direction: .forward, fraction: 0.2, distance: 0)
        let encounter = provider.approach(for: match, speed: 14, graph: graph, lead: { _ in 500 })
        XCTAssertEqual(encounter?.encounterID, "node-3")
        XCTAssertGreaterThan(encounter?.distance ?? 0, 0)
    }

    func testReversedWayDigitizationBuildsDirectedSection() throws {
        let graph = try Self.reversedAverageGraph()
        let provider = SpeedCameraProvider(graph: graph)
        let section = try XCTUnwrap(provider.sections.first)
        XCTAssertEqual(section.id, 950)
        XCTAssertEqual(section.direction, .backward)
        XCTAssertEqual(section.kind, .averageSpeed)
        XCTAssertGreaterThan(section.length, 60)
    }

    func testAverageTrackerSurvivesEquivalentGraphReplacement() throws {
        let first = try Self.reversedAverageGraph()
        let firstSection = try XCTUnwrap(SpeedCameraProvider(graph: first).sections.first)
        var tracker = AverageSpeedZoneTracker()
        let start = ContinuousClock.now
        XCTAssertNil(tracker.update(section: firstSection, offset: -20, time: start))
        XCTAssertTrue(tracker.update(section: firstSection, offset: 10, time: start.advanced(by: .seconds(2)))?.entered == true)

        let replacement = try Self.reversedAverageGraph(fetchedAt: Date().addingTimeInterval(60))
        let replacementSection = try XCTUnwrap(SpeedCameraProvider(graph: replacement).sections.first)
        let reading = try XCTUnwrap(tracker.update(section: replacementSection, offset: 80,
                                                   time: start.advanced(by: .seconds(8))))
        XCTAssertEqual(reading.relationID, 950)
        XCTAssertFalse(reading.isPartial)
        XCTAssertGreaterThan(reading.observedDistance, 50)
    }

    func testProductionMapComposerAddsRadarMarkersWithoutAroute() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let marker = RadarEnforcementMarker(
            id: "node-33335745", kind: .fixedSpeed, role: .device, point: point,
            limit: nil, directionDegrees: nil, directionRaw: nil, osmType: "node",
            osmID: 33335745, relationID: nil, sourceUpdatedAt: Date(),
            evidence: .mappedNode, sectionLength: nil
        )
        let content = RadarMapComposer.appending([marker], to: RouteMapContent())
        XCTAssertTrue(content.paths.isEmpty)
        XCTAssertEqual(content.markers.count, 1)
        XCTAssertEqual(content.markers.first?.point, point)
        guard case let .radar(composed)? = content.markers.first?.kind else {
            return XCTFail("Expected radar marker")
        }
        XCTAssertEqual(composed.id, marker.id)
    }

    private static func roadGraph(nodes overrides: String, oneWay: Bool) throws -> RoadGraph {
        let now = Date()
        let timestamp = ISO8601DateFormatter().string(from: now)
        let oneway = oneWay ? ",\"oneway\":\"yes\"" : ""
        let json = """
        {"osm3s":{"timestamp_osm_base":"\(timestamp)"},"elements":[
          {"type":"way","id":1,"nodes":[1,2,3],"tags":{"highway":"primary","maxspeed":"50"\(oneway)},
           "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.591,"lon":17.248},{"lat":49.591,"lon":17.249}]},
          \(overrides)
        ]}
        """
        return try RoadGraph(data: Data(json.utf8), tile: try XCTUnwrap(RoadTile(at: GeoPoint(latitude: 49.591, longitude: 17.247)!,
                                                                                includesEnforcement: true)),
                             fetchedAt: now)
    }

    private static func twoWayGraph() throws -> RoadGraph {
        let now = Date()
        let timestamp = ISO8601DateFormatter().string(from: now)
        let json = """
        {"osm3s":{"timestamp_osm_base":"\(timestamp)"},"elements":[
          {"type":"way","id":1,"nodes":[1,2],"tags":{"highway":"primary","maxspeed":"50"},
           "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.591,"lon":17.248}]},
          {"type":"way","id":2,"nodes":[2,3],"tags":{"highway":"primary","maxspeed":"50"},
           "geometry":[{"lat":49.591,"lon":17.248},{"lat":49.591,"lon":17.249}]},
          {"type":"node","id":3,"lat":49.591,"lon":17.249,"tags":{"highway":"speed_camera","direction":"90"}}
        ]}
        """
        return try RoadGraph(data: Data(json.utf8), tile: try XCTUnwrap(RoadTile(at: GeoPoint(latitude: 49.591, longitude: 17.247)!,
                                                                                includesEnforcement: true)),
                             fetchedAt: now)
    }

    private static func reversedAverageGraph(fetchedAt: Date = Date()) throws -> RoadGraph {
        let timestamp = ISO8601DateFormatter().string(from: fetchedAt)
        let json = """
        {"osm3s":{"timestamp_osm_base":"\(timestamp)"},"elements":[
          {"type":"way","id":1,"nodes":[3,2,1],"tags":{"highway":"primary","maxspeed":"80"},
           "geometry":[{"lat":49.591,"lon":17.249},{"lat":49.591,"lon":17.248},{"lat":49.591,"lon":17.247}]},
          {"type":"way","id":2,"nodes":[5,4,3],"tags":{"highway":"primary","maxspeed":"80"},
           "geometry":[{"lat":49.591,"lon":17.251},{"lat":49.591,"lon":17.250},{"lat":49.591,"lon":17.249}]},
          {"type":"relation","id":950,"tags":{"type":"enforcement","enforcement":"average_speed","maxspeed":"80"},
           "members":[
             {"type":"node","ref":1,"role":"from"},
             {"type":"node","ref":5,"role":"to"},
             {"type":"node","ref":1,"role":"device"},
             {"type":"node","ref":5,"role":"device"},
             {"type":"way","ref":1,"role":"section"},
             {"type":"way","ref":2,"role":"section"}
           ]}
        ]}
        """
        return try RoadGraph(data: Data(json.utf8),
                             tile: try XCTUnwrap(RoadTile(at: GeoPoint(latitude: 49.591, longitude: 17.247)!,
                                                          includesEnforcement: true)),
                             fetchedAt: fetchedAt)
    }

    private static func fetchResult(point: GeoPoint) -> RadarFetchResult {
        let marker = RadarEnforcementMarker(
            id: "node-2", kind: .fixedSpeed, role: .device, point: point,
            limit: .kilometers(50), directionDegrees: 90, directionRaw: nil,
            osmType: "node", osmID: 2, relationID: nil, sourceUpdatedAt: Date(),
            evidence: .mappedNode, sectionLength: nil
        )
        return RadarFetchResult(markers: [marker], osmBase: Date(), fetchedAt: Date(),
                                receivedElements: 1, parsedCandidates: 1, deduplicatedCount: 0,
                                rejectedCount: 0, source: "OpenStreetMap Overpass")
    }

    private static func olomoucReply(now: Date) -> String {
        let timestamp = ISO8601DateFormatter().string(from: now)
        return """
        {"osm3s":{"timestamp_osm_base":"\(timestamp)"},"elements":[
          {"type":"node","id":33335745,"lat":49.6135161,"lon":17.2919688,"tags":{"highway":"speed_camera"}},
          {"type":"node","id":9550076237,"lat":49.5830320,"lon":17.2928135,"tags":{"direction":"both","highway":"speed_camera","maxspeed":"50"}},
          {"type":"node","id":13734831936,"lat":49.5688668,"lon":17.2388760,"tags":{"direction":"260","highway":"speed_camera","maxspeed":"50"}},
          {"type":"node","id":13191100328,"lat":49.6228380,"lon":17.2959668,"tags":{"highway":"speed_camera","maxspeed":"50"}}
        ]}
        """
    }

    private static func relationReply(now: Date) -> String {
        let timestamp = ISO8601DateFormatter().string(from: now)
        return """
        {"osm3s":{"timestamp_osm_base":"\(timestamp)"},"elements":[
          {"type":"node","id":10,"lat":49.5900,"lon":17.2500,"tags":{"highway":"speed_camera","maxspeed":"50"}},
          {"type":"node","id":11,"lat":49.5905,"lon":17.2510},
          {"type":"node","id":12,"lat":49.5902,"lon":17.2530,"tags":{"highway":"speed_camera"}},
          {"type":"node","id":20,"lat":49.5890,"lon":17.2490},
          {"type":"node","id":21,"lat":49.5910,"lon":17.2520},
          {"type":"relation","id":900,"tags":{"type":"enforcement","enforcement":"maxspeed","maxspeed":"50"},
           "members":[
             {"type":"node","ref":20,"role":"from"},
             {"type":"node","ref":21,"role":"to"},
             {"type":"node","ref":10,"role":"device"},
             {"type":"node","ref":11,"role":"device"}
           ]}
        ]}
        """
    }

    private static func averageReply(now: Date) -> String {
        let timestamp = ISO8601DateFormatter().string(from: now)
        return """
        {"osm3s":{"timestamp_osm_base":"\(timestamp)"},"elements":[
          {"type":"node","id":30,"lat":49.5900,"lon":17.2500},
          {"type":"node","id":31,"lat":49.5900,"lon":17.2520},
          {"type":"way","id":40,"nodes":[30,31],"tags":{"highway":"primary"},
           "geometry":[{"lat":49.5900,"lon":17.2500},{"lat":49.5900,"lon":17.2520}]},
          {"type":"relation","id":901,"tags":{"type":"enforcement","enforcement":"average_speed","maxspeed":"80"},
           "members":[
             {"type":"node","ref":30,"role":"from"},
             {"type":"node","ref":31,"role":"to"},
             {"type":"node","ref":30,"role":"device"},
             {"type":"node","ref":31,"role":"device"},
             {"type":"way","ref":40,"role":"section"}
           ]}
        ]}
        """
    }
}

private final class FakeRadarProvider: RadarDataProviding, @unchecked Sendable {
    let result: RadarFetchResult
    let error: RadarDataError?

    init(result: RadarFetchResult, error: RadarDataError? = nil) {
        self.result = result
        self.error = error
    }

    func load(_ request: RadarRequest) async throws -> RadarFetchResult {
        if let error { throw error }
        return result
    }

    func cachedBytes() async -> Int { 0 }
    func clear() async {}
}


