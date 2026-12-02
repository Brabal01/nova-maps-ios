import Foundation
import XCTest
@testable import NovaMaps

final class SpeedCameraTests: XCTestCase {
    func testCountryGateSuppressesUnsupportedAndUncertainLocations() {
        XCTAssertTrue(JurisdictionPolicy.permitsMappedEnforcement(in: "CZ"))
        XCTAssertTrue(JurisdictionPolicy.permitsMappedEnforcement(in: "PL"))
        for country in ["DE", "FR", "CH", "SK", "IT", "HU", "AT", "GB"] {
            XCTAssertFalse(JurisdictionPolicy.permitsMappedEnforcement(in: country))
        }
        XCTAssertFalse(JurisdictionPolicy.permitsMappedEnforcement(in: nil))
        let regions = RoadRegionIndex()
        XCTAssertEqual(regions.country(at: GeoPoint(latitude: 49.591, longitude: 17.247)!), "CZ")
        XCTAssertEqual(regions.country(at: GeoPoint(latitude: 52.22, longitude: 21.02)!), "PL")
        XCTAssertNil(regions.country(at: GeoPoint(latitude: 49.752, longitude: 18.633)!))
        XCTAssertFalse(JurisdictionPolicy.permitsMappedEnforcement(in: regions.country(at: GeoPoint(latitude: 52.52, longitude: 13.405)!)))
    }

    func testQueryIncludesEnforcementOnlyForExplicitlyAllowedTile() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let normal = try XCTUnwrap(RoadTile(at: point))
        let cameras = try XCTUnwrap(RoadTile(at: point, includesEnforcement: true))
        XCTAssertNotEqual(normal.key, cameras.key)
        XCTAssertFalse(OverpassClient.query(normal).contains("type=enforcement"))
        XCTAssertTrue(OverpassClient.query(cameras).contains("type=enforcement"))
    }

    func testMeasurementRequiresEntryAndIncludesTimeStopped() throws {
        let section = try makeSection()
        let start = ContinuousClock.now
        var tracker = AverageSpeedZoneTracker()
        func at(_ seconds: Int) -> ContinuousClock.Instant { start.advanced(by: .seconds(seconds)) }
        XCTAssertNil(tracker.update(section: section, offset: 94, time: at(0)))
        XCTAssertNil(tracker.update(section: section, offset: 106, time: at(1)))
        XCTAssertNil(tracker.update(section: section, offset: 130, time: at(3)))
        let beforeStop = try XCTUnwrap(tracker.update(section: section, offset: 130, time: at(4)))
        let stopped = try XCTUnwrap(tracker.update(section: section, offset: 130, time: at(7)))
        XCTAssertEqual(beforeStop.meanSpeed, 30 / 3.5, accuracy: 0.01)
        XCTAssertEqual(stopped.meanSpeed, 30 / 6.5, accuracy: 0.01)
        XCTAssertEqual(stopped.remaining, 170, accuracy: 0.01)
        XCTAssertNil(tracker.update(section: section, offset: 150, time: at(13)))
        XCTAssertNil(tracker.update(section: section, offset: 165, time: at(14)))
    }

    func testStartingInsideZoneOrLeavingItDoesNotProduceAverage() throws {
        let section = try makeSection()
        let start = ContinuousClock.now
        var tracker = AverageSpeedZoneTracker()
        XCTAssertNil(tracker.update(section: section, offset: 140, time: start))
        XCTAssertNil(tracker.update(section: section, offset: 180, time: start.advanced(by: .seconds(3))))
        XCTAssertNil(tracker.update(section: nil, offset: nil, time: start.advanced(by: .seconds(4))))
        XCTAssertNil(tracker.update(section: section, offset: 200, time: start.advanced(by: .seconds(5))))
    }

    func testProviderRequiresDeviceAndBothDirectionalAnchorsOnSameWay() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let tile = try XCTUnwrap(RoadTile(at: point, includesEnforcement: true))
        let now = Date()
        let date = ISO8601DateFormatter().string(from: now)
        let fixture = """
        {"osm3s":{"timestamp_osm_base":"\(date)"},"elements":[
          {"type":"way","id":1,"nodes":[1,2,3],"tags":{"highway":"primary"},
           "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.591,"lon":17.248},{"lat":49.591,"lon":17.249}]},
          {"type":"way","id":2,"nodes":[4,5],"tags":{"highway":"service"},
           "geometry":[{"lat":49.5911,"lon":17.247},{"lat":49.5911,"lon":17.249}]},
          {"type":"relation","id":42,"tags":{"type":"enforcement","enforcement":"maxspeed"},
           "members":[{"type":"node","ref":3,"role":"from"},{"type":"node","ref":1,"role":"device"}]},
          {"type":"relation","id":43,"tags":{"type":"enforcement","enforcement":"traffic_signals"},
           "members":[{"type":"node","ref":2,"role":"from"},{"type":"node","ref":99,"role":"device"}]}
        ]}
        """
        let graph = try RoadGraph(data: Data(fixture.utf8), tile: tile, fetchedAt: now)
        let main = SpeedCameraProvider(graph: graph, way: try XCTUnwrap(graph.ways[1]))
        XCTAssertEqual(main.sections.map(\.id), [42])
        XCTAssertEqual(main.sections.first?.direction, .backward)
        let other = SpeedCameraProvider(graph: graph, way: try XCTUnwrap(graph.ways[2]))
        XCTAssertTrue(other.sections.isEmpty)
    }

    private func makeSection() throws -> SpeedCameraProvider.Section {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        return .init(id: 1, kind: .averageSpeed, wayID: 1, direction: .forward, start: 100, end: 300,
                     marker: point, limit: .kilometers(50), entryPoint: point)
    }
}
