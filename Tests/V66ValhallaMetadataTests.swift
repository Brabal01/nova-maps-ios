import Foundation
import XCTest
@testable import NovaMaps

final class V66ValhallaMetadataTests: XCTestCase {
    private let fixture = """
    {
      "trip": {
        "legs": [{
          "shape": "o{}q}Agd|{_@obKwwPowH_pR",
          "maneuvers": [
            {
              "type": 15,
              "instruction": "Odbočte vlevo na Sokolská/8A.",
              "street_names": ["Sokolská", "8A"],
              "time": 10.0,
              "length": 0.10,
              "begin_shape_index": 0,
              "end_shape_index": 1
            },
            {
              "type": 20,
              "instruction": "Sjeďte na výjezdu 203 na 50 směrem na Svitavy.",
              "street_names": ["50"],
              "begin_street_names": ["D1", "E 462"],
              "time": 10.0,
              "length": 0.20,
              "begin_shape_index": 1,
              "end_shape_index": 2,
              "sign": {
                "exit_number_elements": [{ "text": "203", "consecutive_count": 1 }],
                "exit_branch_elements": [{ "text": "50" }],
                "exit_toward_elements": [{ "text": "Svitavy" }],
                "exit_name_elements": [{ "text": "Brno-východ" }]
              }
            },
            {
              "type": 8,
              "instruction": "Pokračujte po silnici 42.",
              "street_names": ["42"],
              "time": 10.0,
              "length": 0.20,
              "begin_shape_index": 2,
              "end_shape_index": 2
            },
            {
              "type": 26,
              "instruction": "Vjeďte na kruhový objezd.",
              "street_names": [],
              "time": 5.0,
              "length": 0.05,
              "begin_shape_index": 2,
              "end_shape_index": 2,
              "roundabout_exit_count": 2
            },
            {
              "type": 27,
              "instruction": "Vyjeďte z kruhového objezdu.",
              "street_names": ["D35"],
              "time": 5.0,
              "length": 0.05,
              "begin_shape_index": 2,
              "end_shape_index": 2,
              "highway": true
            },
            {
              "type": 99,
              "instruction": "Neznámý manévr.",
              "time": 1.0,
              "length": 0.0,
              "begin_shape_index": 2,
              "end_shape_index": 2
            }
          ]
        }],
        "summary": {
          "length": 0.60,
          "time": 41.0,
          "has_toll": false,
          "has_highway": true
        }
      }
    }
    """

    @MainActor
    func testValhallaStreetNamesAndSignpostsAreTypedCorrectly() throws {
        let options = try ValhallaRoutingProvider.decode(Data(fixture.utf8), mode: .driving)
        let option = try XCTUnwrap(options.first)
        XCTAssertEqual(option.steps.count, 6)
        XCTAssertEqual(option.name, "Sokolská")
        XCTAssertEqual(option.tolls, .absent)
        XCTAssertEqual(option.highways, .present)

        let cityTurn = option.steps[0]
        XCTAssertEqual(cityTurn.structuredKind, .left)
        XCTAssertEqual(cityTurn.roadName, "Sokolská")
        XCTAssertNil(cityTurn.roadRef)
        XCTAssertEqual(cityTurn.roadAliases, ["8A"])

        let exit = option.steps[1]
        XCTAssertEqual(exit.structuredKind, .exit)
        XCTAssertNil(exit.roadName)
        XCTAssertEqual(exit.roadRef, "50")
        XCTAssertNil(exit.exitNumber, "A motorway exit number is not a roundabout ordinal")
        XCTAssertEqual(exit.beginRoadRef, "D1")
        XCTAssertNil(exit.beginRoadName)
        XCTAssertEqual(exit.signpost?.exitNumber, "203")
        XCTAssertEqual(exit.signpost?.exitNumbers, ["203"])
        XCTAssertEqual(exit.signpost?.interchangeNames, ["Brno-východ"])
        XCTAssertEqual(exit.signpost?.towardNames, ["Svitavy"])
        XCTAssertEqual(exit.signpost?.roadNumbers, ["50"])
        XCTAssertEqual(exit.signpost?.branchNames, [])

        let continuation = option.steps[2]
        XCTAssertEqual(continuation.roadRef, "42")
        XCTAssertNil(continuation.roadName)

        let roundaboutEnter = option.steps[3]
        XCTAssertEqual(roundaboutEnter.structuredKind, .roundaboutEnter)
        XCTAssertEqual(roundaboutEnter.exitNumber, 2)

        let roundaboutExit = option.steps[4]
        XCTAssertEqual(roundaboutExit.structuredKind, .roundaboutExit)
        XCTAssertEqual(roundaboutExit.roadRef, "D35")
        XCTAssertNil(roundaboutExit.exitNumber)

        XCTAssertEqual(option.steps[5].structuredKind, .unknown)
    }

    @MainActor
    func testRouteValidatorPreservesTypedValhallaMetadata() throws {
        let options = try ValhallaRoutingProvider.decode(Data(fixture.utf8), mode: .driving)
        let option = try XCTUnwrap(options.first)
        let start = try XCTUnwrap(option.geometry.first)
        let end = try XCTUnwrap(option.geometry.last)
        let normalized = try XCTUnwrap(RouteValidator.normalize(option, start: start, end: end).option)
        let exit = normalized.steps[1]
        XCTAssertEqual(exit.roadRef, "50")
        XCTAssertEqual(exit.beginRoadRef, "D1")
        XCTAssertEqual(exit.signpost?.interchangeNames, ["Brno-východ"])
        XCTAssertEqual(exit.signpost?.roadNumbers, ["50"])
        XCTAssertEqual(exit.roadReferences.map(\.display), ["50"])
    }

    func testCzechAndInternationalRoadReferenceFormats() {
        let context = RoadReferenceParser.Context(maneuverType: 10)
        let expected: [(String, String)] = [
            ("D1", "D1"), ("D35", "D35"), ("I/35", "I/35"), ("I / 35", "I/35"),
            ("II/448", "II/448"), ("III/5704", "III/5704"),
            ("E442", "E442"), ("E 462", "E462"), ("A7", "A7"), ("B 2", "B2"),
            ("M25", "M25"), ("N7", "N7"), ("I-95", "I-95"), ("US 101", "US-101")
        ]
        for (raw, display) in expected {
            XCTAssertEqual(RoadReferenceParser.parse(raw, context: context)?.display, display, raw)
        }
        XCTAssertNil(RoadReferenceParser.parse("Brno-západ", context: context))
        XCTAssertNil(RoadReferenceParser.parse("8A", context: context))
        XCTAssertNil(RoadReferenceParser.parse("12345", context: context))
    }

    func testBareNumericReferenceNeedsVerifiedContext() {
        let turn = RoadReferenceParser.Context(maneuverType: 15, instruction: "Odbočte vlevo na 50.")
        XCTAssertNil(RoadReferenceParser.parse("50", context: turn),
                     "A bare numeric value on an ordinary turn is ambiguous")
        let ramp = RoadReferenceParser.Context(maneuverType: 20, instruction: "Sjeďte na 50.")
        XCTAssertEqual(RoadReferenceParser.parse("50", context: ramp)?.display, "50")
        let continuation = RoadReferenceParser.Context(maneuverType: 8, instruction: "Pokračujte po silnici 50.")
        XCTAssertEqual(RoadReferenceParser.parse("50", context: continuation)?.display, "50")
        let unrelated = RoadReferenceParser.Context(maneuverType: 8, instruction: "Pokračujte rovně.")
        XCTAssertNil(RoadReferenceParser.parse("50", context: unrelated))
    }

    func testStreetNameSplitSeparatesNamesReferencesAndUnverifiedNumerics() {
        let turn = RoadReferenceParser.Context(maneuverType: 15)
        let split = RoadReferenceParser.splitStreetNames(["Sokolská", "8A"], context: turn)
        XCTAssertEqual(split.names, ["Sokolská"])
        XCTAssertEqual(split.aliases, ["8A"])
        XCTAssertTrue(split.references.isEmpty)

        let ramp = RoadReferenceParser.Context(maneuverType: 20)
        let exit = RoadReferenceParser.splitStreetNames(["23", "E 461"], context: ramp)
        XCTAssertTrue(exit.names.isEmpty)
        XCTAssertEqual(exit.references.map(\.display), ["23", "E461"])

        let motorway = RoadReferenceParser.Context(maneuverType: 8, isHighway: true)
        let highway = RoadReferenceParser.splitStreetNames(["D1", "E 462"], context: motorway)
        XCTAssertTrue(highway.names.isEmpty)
        XCTAssertEqual(highway.references.map(\.display), ["D1", "E462"])
    }

    func testDisplayLabelsNeverDuplicateThePrimaryName() {
        XCTAssertEqual(RoadLabel.primary(name: "Sokolská", ref: "8A"), "Sokolská")
        XCTAssertEqual(RoadLabel.secondaryRef(name: "Sokolská", ref: "8A"), "8A")
        XCTAssertNil(RoadLabel.secondaryRef(name: "D1", ref: "D 1"))
        XCTAssertEqual(RoadLabel.primary(name: nil, ref: "D35"), "D35")
        XCTAssertNil(RoadLabel.secondaryRef(name: "D35", ref: "D35"))
    }

    func testSelectedValhallaPreferenceIsPreserved() throws {
        let suiteName = "V66ValhallaPreferenceTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        RoutingSettingsStore.setPreferredProvider(.valhalla, defaults: defaults)
        XCTAssertEqual(RoutingSettingsStore.preferredProvider(defaults: defaults), .valhalla)
        XCTAssertEqual(RoutingSettingsStore.preferredProvider(defaults: defaults), .valhalla)
    }
}
