import Foundation
import XCTest
@testable import NovaMaps

/// The parking fee state must stay truthful. Only an explicit source fee may decide whether a
/// place is free, and an ambiguous or missing value never means "free".
@MainActor
final class ParkingFeeTests: XCTestCase {
    func testExplicitFeeTagsProduceTheTypedState() {
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee": "no"]), .free)
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee": "yes"]), .paid)
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee": "1,50 EUR"]), .paid)
        XCTAssertEqual(ParkingFeeParser.state(from: ["charge": "2 EUR"]), .paid)
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee:conditional": "Mo-Fr 18:00-09:00"]), .conditional)
    }

    func testAMissingFeeIsNeverFree() {
        XCTAssertEqual(ParkingFeeParser.state(from: [:]), .unknown)
        XCTAssertEqual(ParkingFeeParser.state(from: ["amenity": "parking"]), .unknown)
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee": ""]), .unknown)
    }

    func testAConditionalFeeOverridesAFreeTag() {
        // A free tag with a night tariff is not free.
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee": "no", "fee:conditional": "Mo-Fr 18:00-09:00"]), .conditional)
        XCTAssertEqual(ParkingFeeParser.state(from: ["fee": "no", "charge": "1 EUR"]), .paid)
    }

    func testChargeParsingKeepsTheCurrencyAndTheUnit() {
        let charge = ParkingFeeParser.chargeValue("1,50 EUR/hour")
        XCTAssertEqual(charge?.amount, Decimal(string: "1.50"))
        XCTAssertEqual(charge?.currency, "EUR")
        XCTAssertEqual(charge?.unit, "hour")
        XCTAssertEqual(charge?.raw, "1,50 EUR/hour")

        let plain = ParkingFeeParser.chargeValue("2 EUR")
        XCTAssertEqual(plain?.amount, Decimal(string: "2"))
        XCTAssertEqual(plain?.currency, "EUR")
        XCTAssertNil(plain?.unit)
    }

    func testAnUnreadableChargeKeepsTheOriginalTextAndNoParsedValue() {
        XCTAssertNil(ParkingFeeParser.chargeValue("ask at the machine"))
        XCTAssertNil(ParkingFeeParser.chargeValue("0"))
        XCTAssertNil(ParkingFeeParser.chargeValue(nil))
    }

    func testConditionsAreParsedOnlyWhenTheFormatIsUnderstood() {
        let conditions = ParkingFeeParser.conditions(from: ["fee:conditional": "Mo-Fr 18:00-09:00;Sa 09:00-18:00"])
        XCTAssertEqual(conditions.count, 2)
        XCTAssertEqual(conditions[0].window?.days, "Mo-Fr")
        XCTAssertEqual(conditions[0].window?.start, "18:00")
        XCTAssertEqual(conditions[0].window?.end, "09:00")
        XCTAssertTrue(conditions[0].isUnderstood)

        let unknown = ParkingFeeParser.conditions(from: ["fee:conditional": "free for residents"])
        XCTAssertEqual(unknown.count, 1)
        XCTAssertFalse(unknown[0].isUnderstood)
        XCTAssertEqual(unknown[0].raw, "free for residents")
    }

    func testTheSummaryKeepsTheEvidenceAndNeverInventsAValue() {
        let summary = ParkingFeeParser.summary(from: [
            "fee": "yes",
            "charge": "2,50 EUR/hour",
            "capacity": "120",
            "maxheight": "2.2",
            "access": "customers",
            "parking": "multi-storey"
        ])
        XCTAssertEqual(summary.state, .paid)
        XCTAssertEqual(summary.rawValue, "yes")
        XCTAssertEqual(summary.charge?.amount, Decimal(string: "2.50"))
        XCTAssertEqual(summary.capacity, "120")
        XCTAssertEqual(summary.maximumHeight, "2.2")
        XCTAssertEqual(summary.access, "customers")
        XCTAssertEqual(summary.parkingType, "multi-storey")
    }

    func testTheParkingProfileComesFromTheSourceKeyAndValue() {
        XCTAssertEqual(ParkingProfile(osmKey: "amenity", osmValue: "parking"), .surface)
        XCTAssertEqual(ParkingProfile(osmKey: "parking", osmValue: "multi-storey"), .multiStorey)
        XCTAssertEqual(ParkingProfile(osmKey: "parking", osmValue: "underground"), .underground)
        XCTAssertEqual(ParkingProfile(osmKey: "parking", osmValue: "park_and_ride"), .parkAndRide)
        XCTAssertEqual(ParkingProfile(osmKey: "shop", osmValue: "convenience"), .unknown)
    }

    func testTheSearchRecognisesTheCommonParkingAndFuelWords() {
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("parkoviště"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("parkování"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("parkovací dům"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("garáže"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("podzemní parkoviště"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("P+R"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("parking garage"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("car park"), .parking)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("benzínka"), .fuel)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("benzín"), .fuel)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("nafta"), .fuel)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("gas station"), .fuel)
        XCTAssertEqual(PlaceCategory.fromGeneralQuery("petrol station"), .fuel)
    }
}
