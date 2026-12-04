import XCTest
@testable import NovaMaps

final class V66RoadIntelligenceTests: XCTestCase {
    func testTypedRoadAttributesAndRestrictions() {
        let road = way(tags: [
            "highway": "motorway",
            "surface": "asphalt",
            "toll": "yes",
            "maxheight": "3.8",
            "maxwidth": "2.5 m",
            "maxweight": "7.5 t",
            "maxlength": "12",
            "layer": "2",
            "lanes": "2",
            "lanes:forward": "3",
            "bridge": "yes",
            "maxspeed": "130",
            "maxspeed:advisory": "100"
        ])
        let attributes = RoadAttributes.parse(road, direction: .forward)
        XCTAssertEqual(attributes.roadClass, "motorway")
        XCTAssertEqual(attributes.surface, .asphalt)
        XCTAssertEqual(attributes.toll, .yes)
        XCTAssertEqual(attributes.advisoryLimit, .kilometers(100))
        XCTAssertEqual(attributes.layer, 2)
        XCTAssertEqual(attributes.lanes, 3)
        XCTAssertTrue(attributes.isBridge)
        XCTAssertFalse(attributes.isTunnel)
        XCTAssertEqual(attributes.restrictions.count, 4)
        XCTAssertEqual(attributes.restrictions.first(where: { $0.kind == .height })?.numericMeters, 3.8)
        XCTAssertEqual(attributes.restrictions.first(where: { $0.kind == .width })?.numericMeters, 2.5)
        XCTAssertEqual(attributes.restrictions.first(where: { $0.kind == .weight })?.numericTonnes, 7.5)
        XCTAssertEqual(attributes.restrictions.first(where: { $0.kind == .length })?.numericMeters, 12)
    }

    func testConditionalAndUnsupportedValuesAreOmitted() {
        let conditional = way(tags: [
            "highway": "primary",
            "maxheight": "3.8",
            "maxheight:conditional": "3.2 @ (22:00-06:00)",
            "maxweight": "999",
            "maxwidth": "-1",
            "toll": "yes",
            "toll:conditional": "no @ (22:00-06:00)"
        ])
        let attributes = RoadAttributes.parse(conditional, direction: .forward)
        XCTAssertEqual(attributes.toll, .unknown, "A conditional toll value must not be claimed as active")
        XCTAssertTrue(attributes.restrictions.filter { $0.kind == .height }.isEmpty)
        XCTAssertTrue(attributes.restrictions.filter { $0.kind == .weight }.isEmpty)
        XCTAssertTrue(attributes.restrictions.filter { $0.kind == .width }.isEmpty)
    }

    func testDirectionalAccessAndPrivateRestriction() {
        let privateWay = way(tags: [
            "highway": "service",
            "access": "private"
        ])
        let attributes = RoadAttributes.parse(privateWay, direction: .forward)
        XCTAssertEqual(attributes.access, .privateAccess)
        XCTAssertEqual(attributes.restrictions.first?.kind, .access)
        XCTAssertEqual(attributes.mostImportantRestriction?.kind, .access)

        let directional = way(tags: [
            "highway": "primary",
            "access": "no",
            "motorcar:forward": "yes"
        ])
        XCTAssertEqual(RoadAttributes.parse(directional, direction: .forward).access, .open)
        XCTAssertEqual(RoadAttributes.parse(directional, direction: .backward).access, .restricted)
    }

    func testImperialLengthAndWeightConversion() {
        XCTAssertEqual(RoadAttributes.lengthMeters("12'6\"", maximum: 20) ?? 0,
                       3.810, accuracy: 0.01)
        XCTAssertEqual(RoadAttributes.lengthMeters("6 ft", maximum: 20) ?? 0,
                       1.8288, accuracy: 0.01)
        XCTAssertEqual(RoadAttributes.weightTonnes("16500 lb") ?? 0,
                       7.484, accuracy: 0.02)
        XCTAssertEqual(RoadAttributes.weightTonnes("7500 kg") ?? 0,
                       7.5, accuracy: 0.001)
    }

    func testRoadSignModelUsesOnlyTypedRestrictions() {
        let restriction = RoadRestriction(kind: .height, value: .meters(3.8), raw: "3.8")
        XCTAssertEqual(RoadSign.restriction(restriction).title, String(localized: "Height limit"))
        XCTAssertEqual(RoadSign.stop.title, String(localized: "Stop sign"))
        XCTAssertEqual(RoadSign.giveWay.title, String(localized: "Give way"))
        XCTAssertEqual(RoadSign.restriction(restriction).id, "restriction-height-3.8")
    }

    func testRoadFeeCatalogContainsVerifiedOfficialLinksOnly() {
        XCTAssertEqual(RoadFeeCatalog.countryGroups.count, 6)
        let codes = Set(RoadFeeCatalog.countryGroups.map(\.countryCode))
        XCTAssertEqual(codes, ["CZ", "SK", "AT", "DE", "PL", "HU"])
        for entry in RoadFeeCatalog.entries {
            XCTAssertFalse(entry.summary.isEmpty)
            XCTAssertFalse(entry.vehicleCategory.isEmpty)
            XCTAssertEqual(entry.lastVerified, "2026-12-04")
            let url = entry.officialURL
            XCTAssertNotNil(url)
            XCTAssertEqual(url?.scheme, "https")
            XCTAssertTrue(url?.host?.contains(".") == true)
            XCTAssertFalse(entry.summary.contains("€"))
            XCTAssertFalse(entry.summary.contains("CZK"))
            XCTAssertFalse(entry.summary.contains("HUF"))
        }
        XCTAssertTrue(RoadFeeCatalog.hasVerifiedRequirement(for: "CZ"))
        XCTAssertFalse(RoadFeeCatalog.hasVerifiedRequirement(for: "FR"),
                       "A missing country must remain explicitly unknown, not toll-free")
    }

    private func way(tags: [String: String]) -> RoadWay {
        let first = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let second = GeoPoint(latitude: 49.5940, longitude: 17.2512)!
        return RoadWay(id: 1, nodes: [1, 2], positions: [first, second], tags: tags)
    }
}
