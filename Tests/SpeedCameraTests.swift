import Foundation
import XCTest
@testable import NovaMaps

final class SpeedCameraTests: XCTestCase {
    func testCountryGateAndPolicyExplanation() {
        XCTAssertTrue(JurisdictionPolicy.permitsMappedEnforcement(in: "CZ"))
        XCTAssertTrue(JurisdictionPolicy.permitsMappedEnforcement(in: "PL"))
        XCTAssertEqual(JurisdictionPolicy.decision(in: "CZ"), .allowed)
        XCTAssertEqual(JurisdictionPolicy.decision(in: "DE"), .disabled)
        XCTAssertEqual(JurisdictionPolicy.decision(in: nil), .unknown)
        for country in ["DE", "FR", "CH", "SK", "IT", "HU", "AT", "GB"] {
            XCTAssertFalse(JurisdictionPolicy.permitsMappedEnforcement(in: country))
        }
        let regions = RoadRegionIndex()
        XCTAssertEqual(regions.country(at: GeoPoint(latitude: 49.591, longitude: 17.247)!), "CZ")
        XCTAssertEqual(regions.country(at: GeoPoint(latitude: 52.22, longitude: 21.02)!), "PL")
        XCTAssertNil(regions.country(at: GeoPoint(latitude: 49.752, longitude: 18.633)!))
    }

    func testQueryIncludesEnforcementOnlyForExplicitlyAllowedTile() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let normal = try XCTUnwrap(RoadTile(at: point))
        let cameras = try XCTUnwrap(RoadTile(at: point, includesEnforcement: true))
        XCTAssertNotEqual(normal.key, cameras.key)
        XCTAssertFalse(OverpassClient.query(normal).contains("type=enforcement"))
        XCTAssertTrue(OverpassClient.query(cameras).contains("type=enforcement"))
    }

    @MainActor
    func testAdaptiveWarningDistanceIsSpeedAwareAndBounded() {
        var road = NavigationSettings.RoadValues()
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: 13.89, kind: .fixedSpeed), 150, accuracy: 0.5)
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: 25, kind: .fixedSpeed), 250, accuracy: 0.5)
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: 36.11, kind: .fixedSpeed), 361.1, accuracy: 0.5)
        road.cameraWarningPreference = .long
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: 36.11, kind: .fixedSpeed), 469.4, accuracy: 0.6)
        road.cameraWarningPreference = .normal
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: 25, kind: .averageSpeed), 300, accuracy: 0.5)
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: nil, kind: .averageSpeed), 180, accuracy: 0.5)
        road.cameraWarningMode = .fixed
        road.cameraDistance = 220
        XCTAssertEqual(road.cameraLeadDistance(speedMetersPerSecond: 36.11, kind: .fixedSpeed), 220, accuracy: 0.01)
    }

    func testMultiWayAverageSectionKeepsStableIdentityAndMonotonicOffset() throws {
        let graph = try fixtureGraph()
        let provider = SpeedCameraProvider(graph: graph)
        let section = try XCTUnwrap(provider.sections.first)
        XCTAssertEqual(section.id, 100)
        XCTAssertEqual(section.kind, .averageSpeed)
        XCTAssertEqual(section.direction, .forward)
        XCTAssertEqual(section.length, 288, accuracy: 25)
        XCTAssertEqual(section.markerOffset, section.length, accuracy: 0.01)
        XCTAssertEqual(provider.sections(containing: 1).map(\.id), [100])
        XCTAssertEqual(provider.sections(containing: 2).map(\.id), [100])

        let first = try XCTUnwrap(graph.edges(at: 1).first { $0.wayID == 1 && $0.index == 0 })
        let second = try XCTUnwrap(graph.edges(at: 3).first { $0.wayID == 2 && $0.index == 0 })
        let firstOffset = try XCTUnwrap(section.offset(for: RoadMatch(edge: first, direction: .forward,
                                                                      fraction: 0.5, distance: 0)))
        let secondOffset = try XCTUnwrap(section.offset(for: RoadMatch(edge: second, direction: .forward,
                                                                       fraction: 0.5, distance: 0)))
        XCTAssertGreaterThan(firstOffset, 0)
        XCTAssertGreaterThan(secondOffset, firstOffset + 100)
    }

    func testAverageTrackerSurvivesWayTransitionAndUsesObservedDistance() throws {
        let graph = try fixtureGraph()
        let section = try XCTUnwrap(SpeedCameraProvider(graph: graph).sections.first)
        var tracker = AverageSpeedZoneTracker()
        let start = ContinuousClock.now
        XCTAssertNil(tracker.update(section: section, offset: -30, time: start))
        let entry = try XCTUnwrap(tracker.update(section: section, offset: 10,
                                                 time: start.advanced(by: .seconds(2))))
        XCTAssertTrue(entry.entered)
        XCTAssertFalse(entry.isPartial)
        let afterWayChange = try XCTUnwrap(tracker.update(section: section, offset: 200,
                                                          time: start.advanced(by: .seconds(10))))
        XCTAssertFalse(afterWayChange.isPartial)
        XCTAssertEqual(afterWayChange.relationID, section.id)
        XCTAssertGreaterThan(afterWayChange.meanSpeed ?? 0, 0)
        XCTAssertGreaterThan(afterWayChange.observedDistance, 150)
        XCTAssertLessThan(afterWayChange.remaining, section.length)
    }

    func testStartingInsideIsPartialAndNeverClaimsFullSection() throws {
        let graph = try fixtureGraph()
        let section = try XCTUnwrap(SpeedCameraProvider(graph: graph).sections.first)
        var tracker = AverageSpeedZoneTracker()
        let start = ContinuousClock.now
        let first = try XCTUnwrap(tracker.update(section: section, offset: 120, time: start))
        XCTAssertTrue(first.isPartial)
        XCTAssertNil(first.meanSpeed)
        let second = try XCTUnwrap(tracker.update(section: section, offset: 180,
                                                  time: start.advanced(by: .seconds(4))))
        XCTAssertTrue(second.isPartial)
        XCTAssertGreaterThan(second.meanSpeed ?? 0, 0)
        XCTAssertEqual(second.observedDistance, 60, accuracy: 0.01)
    }

    func testReversalAndLongGapInvalidateMeasuredAverage() throws {
        let graph = try fixtureGraph()
        let section = try XCTUnwrap(SpeedCameraProvider(graph: graph).sections.first)
        var tracker = AverageSpeedZoneTracker()
        let start = ContinuousClock.now
        _ = tracker.update(section: section, offset: -20, time: start)
        _ = tracker.update(section: section, offset: 20, time: start.advanced(by: .seconds(2)))
        _ = tracker.update(section: section, offset: 60, time: start.advanced(by: .seconds(5)))
        XCTAssertNil(tracker.update(section: section, offset: 30, time: start.advanced(by: .seconds(6))))

        var gapTracker = AverageSpeedZoneTracker()
        _ = gapTracker.update(section: section, offset: 20, time: start)
        let afterGap = try XCTUnwrap(gapTracker.update(section: section, offset: 120,
                                                       time: start.advanced(by: .seconds(20))))
        XCTAssertTrue(afterGap.isPartial)
        XCTAssertNil(afterGap.meanSpeed)
    }

    func testRoadAlertStoreDeduplicatesWithinSourceAndHonoursExpiry() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let now = Date(timeIntervalSince1970: 30_000)
        let first = RoadAlert(id: "a", category: .hazard, source: .openStreetMap, point: point,
                              geometry: [], directionBearing: 90, roadIdentity: "way-1",
                              severity: .moderate, reportedAt: now, updatedAt: now,
                              expiresAt: now.addingTimeInterval(600), confidence: nil,
                              speedLimit: nil, title: "Hazard", attribution: "OSM", canonicalID: nil)
        let newer = RoadAlert(id: "a", category: .hazard, source: .openStreetMap, point: point,
                              geometry: [], directionBearing: 90, roadIdentity: "way-1",
                              severity: .major, reportedAt: now, updatedAt: now.addingTimeInterval(10),
                              expiresAt: now.addingTimeInterval(600), confidence: nil,
                              speedLimit: nil, title: "Hazard updated", attribution: "OSM", canonicalID: nil)
        var store = RoadAlertStore()
        store.ingest([first], now: now)
        store.ingest([newer], now: now.addingTimeInterval(1))
        XCTAssertEqual(store.alerts.count, 1)
        XCTAssertEqual(store.alerts.values.first?.severity, .major)
        XCTAssertEqual(store.duplicateCount, 1)

        store.expire(now: now.addingTimeInterval(700))
        XCTAssertTrue(store.alerts.isEmpty)
        XCTAssertEqual(store.expiredCount, 1)
    }

    func testRoadAlertStoreKeepsDifferentProvidersSeparateWithoutCanonicalIdentity() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let now = Date(timeIntervalSince1970: 31_000)
        func alert(source: RoadAlertSource, canonical: String?) -> RoadAlert {
            RoadAlert(id: "same", category: .accident, source: source, point: point,
                      geometry: [], directionBearing: 90, roadIdentity: "way-1",
                      severity: .major, reportedAt: now, updatedAt: now,
                      expiresAt: now.addingTimeInterval(600), confidence: nil,
                      speedLimit: nil, title: "Crash", attribution: source.rawValue,
                      canonicalID: canonical)
        }
        var store = RoadAlertStore()
        store.ingest([alert(source: .openStreetMap, canonical: nil)], now: now)
        store.ingest([alert(source: .publicIncidentFeed, canonical: nil)], now: now)
        XCTAssertEqual(store.alerts.count, 2)

        var merged = RoadAlertStore()
        merged.ingest([alert(source: .openStreetMap, canonical: "event-1")], now: now)
        merged.ingest([alert(source: .publicIncidentFeed, canonical: "event-1")], now: now)
        XCTAssertEqual(merged.alerts.count, 1)
    }

    func testOSMEnforcementAdapterExposesStaticVerificationSource() throws {
        let provider = SpeedCameraProvider(graph: try fixtureGraph())
        let alerts = OSMEnforcementAlertAdapter.alerts(from: provider)
        XCTAssertEqual(alerts.count, 1)
        XCTAssertEqual(alerts.first?.category, .averageSpeedSection)
        XCTAssertEqual(alerts.first?.source, .openStreetMap)
        XCTAssertEqual(alerts.first?.speedLimit?.numeric?.value, 80)
        XCTAssertEqual(alerts.first?.attribution, "© OpenStreetMap contributors")
    }

    private func fixtureGraph() throws -> RoadGraph {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.591, longitude: 17.247))
        let tile = try XCTUnwrap(RoadTile(at: point, includesEnforcement: true))
        let now = Date()
        let date = ISO8601DateFormatter().string(from: now)
        let fixture = """
        {"osm3s":{"timestamp_osm_base":"\(date)"},"elements":[
          {"type":"way","id":1,"nodes":[1,2,3],"tags":{"highway":"primary","maxspeed":"50"},
           "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.591,"lon":17.248},{"lat":49.591,"lon":17.249}]},
          {"type":"way","id":2,"nodes":[3,4,5],"tags":{"highway":"primary","maxspeed":"50"},
           "geometry":[{"lat":49.591,"lon":17.249},{"lat":49.591,"lon":17.250},{"lat":49.591,"lon":17.251}]},
          {"type":"relation","id":100,"tags":{"type":"enforcement","enforcement":"average_speed","maxspeed":"80"},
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
        return try RoadGraph(data: Data(fixture.utf8), tile: tile, fetchedAt: now)
    }
}
