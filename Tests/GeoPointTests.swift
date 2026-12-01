import XCTest
@testable import NovaMaps

final class GeoPointTests: XCTestCase {
    func testParsesCommonEnglishAndCzechFormats() throws {
        let expected = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        XCTAssertEqual(GeoPoint.parse("49.5938, 17.2509"), expected)
        XCTAssertEqual(GeoPoint.parse("49,5938; 17,2509"), expected)
        XCTAssertEqual(GeoPoint.parse("49,5938 17,2509"), expected)
        XCTAssertEqual(GeoPoint.parse("  49.5938  17.2509  "), expected)
        XCTAssertEqual(GeoPoint.parse(expected.copyText), expected)
        XCTAssertNotNil(GeoPoint.parse("51.5, −0.12"))
    }

    func testGuardsBoundariesAndRejectsPlaceNames() {
        XCTAssertNotNil(GeoPoint.parse("-90; 180"))
        XCTAssertNil(GeoPoint.parse("90.1, 0"))
        XCTAssertNil(GeoPoint.parse("0, -180.1"))
        XCTAssertNil(GeoPoint.parse("nan; 0"))
        XCTAssertNil(GeoPoint.parse("Olomouc, Czechia"))
        XCTAssertNil(GeoPoint.parse("49.0, 17.0, 1"))
        let invalid = Data(#"{"latitude":91,"longitude":17}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(GeoPoint.self, from: invalid))
    }

    func testStraightLineDistanceAcrossDateLine() throws {
        let start = try XCTUnwrap(GeoPoint(latitude: 0, longitude: 179.5))
        let end = try XCTUnwrap(GeoPoint(latitude: 0, longitude: -179.5))
        XCTAssertEqual(start.distance(to: start), 0, accuracy: 0.01)
        XCTAssertEqual(start.distance(to: end), 111_319, accuracy: 250)
    }
}
