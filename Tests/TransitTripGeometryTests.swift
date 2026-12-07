import Foundation
import XCTest
@testable import NovaMaps

/// The concrete trip of one departure must be shown on the map with its exact path, its
/// verified stops and the highlighted boarding stop. A missing path is reported instead of
/// being drawn as a guessed straight line.
@MainActor
final class TransitTripGeometryTests: XCTestCase {
    private func makeCall(
        stopID: String = "stop-1",
        name: String = "Central",
        scheduledDeparture: Date? = Date(timeIntervalSince1970: 1_000),
        point: GeoPoint? = GeoPoint(latitude: 49.5938, longitude: 17.2509)
    ) -> TransitTripCall {
        TransitTripCall(
            stopID: stopID, name: name, timeZone: nil,
            scheduledArrival: nil, scheduledDeparture: scheduledDeparture,
            updatedArrival: nil, updatedDeparture: nil,
            arrivalReason: nil, departureReason: nil, platform: nil,
            cancelled: false, point: point
        )
    }

    func testLegGeometryDecodesTheGeoJSONLineOfTheProvider() throws {
        let payload = """
        {"type":"LineString","coordinates":[[17.2500,49.5938],[17.2520,49.5950]]}
        """
        let decoded = try JSONDecoder().decode(TransitLegGeometry.self, from: Data(payload.utf8))
        XCTAssertEqual(decoded.points.count, 2)
        XCTAssertEqual(decoded.points.first?.latitude ?? 0, 49.5938, accuracy: 0.0001)
        XCTAssertEqual(decoded.points.first?.longitude ?? 0, 17.2500, accuracy: 0.0001)
    }

    func testLegGeometryDecodesABareCoordinateArray() throws {
        let payload = "[[17.2500,49.5938],[17.2520,49.5950]]"
        let decoded = try JSONDecoder().decode(TransitLegGeometry.self, from: Data(payload.utf8))
        XCTAssertEqual(decoded.points.count, 2)
        XCTAssertEqual(decoded.points.last?.longitude ?? 0, 17.2520, accuracy: 0.0001)
    }

    func testAnUnknownGeometryFormatResolvesToNoPath() throws {
        let decoded = try JSONDecoder().decode(TransitLegGeometry.self, from: Data("{\"foo\":1}".utf8))
        XCTAssertTrue(decoded.points.isEmpty,
                      "An unknown format must not become a guessed straight line")
    }

    func testTripDetailsExposeTheRouteAndTheVerifiedStops() {
        let geometry = [
            GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            GeoPoint(latitude: 49.5950, longitude: 17.2520)!
        ]
        let segment = TransitTripSegment(
            tripID: "trip-1", routeID: "route-1", line: "1", headsign: "Terminus",
            mode: .tram, agency: "Operator", cancelled: false, interlineWithPrevious: false,
            calls: [makeCall()], geometry: geometry
        )
        let detail = TransitTripDetails(segments: [segment], fetchedAt: Date(timeIntervalSince1970: 1_000))

        XCTAssertTrue(detail.hasExactGeometry)
        XCTAssertEqual(detail.routeGeometry.count, 2)
        XCTAssertEqual(detail.stopCalls.count, 1)
        XCTAssertEqual(detail.stopCalls.first?.point?.latitude ?? 0, 49.5938, accuracy: 0.0001)
    }

    func testTripWithoutGeometryKeepsTheVerifiedStopsAndReportsTheMissingPath() {
        let segment = TransitTripSegment(
            tripID: "trip-1", routeID: nil, line: "1", headsign: nil,
            mode: .bus, agency: nil, cancelled: false, interlineWithPrevious: false,
            calls: [makeCall()], geometry: nil
        )
        let detail = TransitTripDetails(segments: [segment], fetchedAt: Date())

        XCTAssertFalse(detail.hasExactGeometry)
        XCTAssertTrue(detail.routeGeometry.isEmpty)
        XCTAssertEqual(detail.stopCalls.count, 1,
                       "The verified stops stay available even without the exact path")
    }

    func testTheSegmentsOfOneTripKeepTheirOwnGeometry() {
        let first = TransitTripSegment(
            tripID: "trip-1", routeID: "route-1", line: "1", headsign: nil,
            mode: .tram, agency: nil, cancelled: false, interlineWithPrevious: false,
            calls: [makeCall(stopID: "a")],
            geometry: [GeoPoint(latitude: 49.59, longitude: 17.24)!, GeoPoint(latitude: 49.60, longitude: 17.25)!]
        )
        let second = TransitTripSegment(
            tripID: "trip-2", routeID: "route-2", line: "2", headsign: nil,
            mode: .bus, agency: nil, cancelled: false, interlineWithPrevious: false,
            calls: [makeCall(stopID: "b")],
            geometry: [GeoPoint(latitude: 49.61, longitude: 17.26)!, GeoPoint(latitude: 49.62, longitude: 17.27)!]
        )
        let detail = TransitTripDetails(segments: [first, second], fetchedAt: Date())

        XCTAssertEqual(detail.segments.count, 2)
        XCTAssertEqual(detail.routeGeometry.count, 4)
        XCTAssertEqual(detail.stopCalls.map(\.stopID), ["a", "b"],
                       "The provider segments stay separate and keep their own geometry")
    }
}
