import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class V67LaneGuidanceTests: XCTestCase {
    // MARK: - Valhalla native lanes

    private let valhallaLaneFixture = """
    {
      "trip": {
        "legs": [{
          "shape": "o{}q}Agd|{_@obKwwPowH_pR",
          "maneuvers": [
            {
              "type": 10,
              "instruction": "Turn right onto Main.",
              "time": 10.0,
              "length": 0.10,
              "begin_shape_index": 0,
              "end_shape_index": 1,
              "lanes": [
                { "directions": 2 },
                { "directions": 64, "active": 64 }
              ]
            },
            {
              "type": 15,
              "instruction": "Turn left onto Side.",
              "time": 10.0,
              "length": 0.10,
              "begin_shape_index": 1,
              "end_shape_index": 2,
              "lanes": [
                { "directions": 10, "valid": 8 },
                { "directions": 8, "active": 8 }
              ]
            }
          ]
        }],
        "summary": { "length": 0.20, "time": 20.0 }
      }
    }
    """

    @MainActor
    func testValhallaRequestSendsTurnLanesAtTopLevel() throws {
        let start = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        let end = try XCTUnwrap(GeoPoint(latitude: 49.5950, longitude: 17.2520))
        let leg = LegRequest(start: start, end: end, mode: .driving,
                             preferences: RoutePreferences(), schedule: .now,
                             wantsAlternatives: false)
        let data = try ValhallaRoutingProvider.makeRequestBody(for: leg, costing: "auto", language: "en-US")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["turn_lanes"] as? Bool, true)
        XCTAssertNil((json["directions_options"] as? [String: Any])?["turn_lanes"])
    }

    @MainActor
    func testValhallaLaneBitmasksPreservePreferredRecommendedAndCombinedDirections() throws {
        let options = try ValhallaRoutingProvider.decode(Data(valhallaLaneFixture.utf8), mode: .driving)
        let option = try XCTUnwrap(options.first)
        XCTAssertEqual(option.steps.count, 2)

        let right = try XCTUnwrap(option.steps[0].lanes)
        XCTAssertEqual(right.sourceKind, .valhalla)
        XCTAssertEqual(right.lanesInTravelOrder.count, 2)
        XCTAssertEqual(right.lanesInTravelOrder[0].allowed, [.straight])
        XCTAssertFalse(right.lanesInTravelOrder[0].recommended)
        XCTAssertEqual(right.lanesInTravelOrder[0].evidence(for: .straight), .compatible)
        XCTAssertEqual(right.lanesInTravelOrder[1].allowed, [.right])
        XCTAssertTrue(right.lanesInTravelOrder[1].recommended)
        XCTAssertTrue(right.lanesInTravelOrder[1].isPreferred)
        XCTAssertEqual(right.lanesInTravelOrder[1].evidence(for: .right), .preferred)

        let left = try XCTUnwrap(option.steps[1].lanes)
        XCTAssertEqual(left.lanesInTravelOrder[0].allowed, [.straight, .left])
        XCTAssertTrue(left.lanesInTravelOrder[0].recommended)
        XCTAssertFalse(left.lanesInTravelOrder[0].isPreferred)
        XCTAssertEqual(left.lanesInTravelOrder[0].evidence(for: .left), .recommended)
        XCTAssertEqual(left.lanesInTravelOrder[0].evidence(for: .straight), .compatible)
        XCTAssertEqual(left.lanesInTravelOrder[1].allowed, [.left])
        XCTAssertTrue(left.lanesInTravelOrder[1].isPreferred)
        XCTAssertEqual(left.lanesInTravelOrder[1].evidence(for: .left), .preferred)
    }

    @MainActor
    func testValhallaDirectionsAloneNeverBecomeRecommendation() throws {
        let fixture = """
        {
          "trip": {
            "legs": [{
              "shape": "o{}q}Agd|{_@obKwwPowH_pR",
              "maneuvers": [{
                "type": 23,
                "instruction": "Keep right.",
                "time": 5.0,
                "length": 0.05,
                "begin_shape_index": 0,
                "end_shape_index": 1,
                "lanes": [
                  { "directions": 8 },
                  { "directions": 64 }
                ]
              }]
            }],
            "summary": { "length": 0.05, "time": 5.0 }
          }
        }
        """
        let options = try ValhallaRoutingProvider.decode(Data(fixture.utf8), mode: .driving)
        let lanes = try XCTUnwrap(options.first?.steps.first?.lanes)
        XCTAssertEqual(lanes.recommendedLaneCount, 0)
        XCTAssertFalse(lanes.hasRecommendation)
        XCTAssertEqual(lanes.lanesInTravelOrder.map(\.evidence), [.compatible, .compatible])
    }

    // MARK: - OSRM compatibility decoding

    func testOSRMLaneDecoderAcceptsStringValidAndKeepsNoneUnknown() throws {
        let json = """
        {
          "code": "Ok",
          "routes": [{
            "geometry": "gw|q}Ai`z{_@zC`I~Ohb@z@tBr@fB",
            "distance": 420.0,
            "duration": 55.0,
            "legs": [{
              "summary": "třída Svobody",
              "steps": [{
                "geometry": "gw|q}Ai`z{_@zC`I~Ohb@",
                "distance": 200.0,
                "duration": 28.0,
                "name": "třída Svobody",
                "maneuver": {
                  "type": "turn",
                  "modifier": "right",
                  "location": [17.2489, 49.5928],
                  "bearing_before": 232,
                  "bearing_after": 319
                },
                "intersections": [{
                  "lanes": [
                    { "indications": ["none"], "valid": "false" },
                    { "indications": ["right"], "valid": "true" },
                    { "indications": ["straight"] }
                  ]
                }]
              }]
            }]
          }]
        }
        """.data(using: .utf8)!
        let options = try OSRMRoutingProvider.decode(json, mode: .driving)
        let lanes = try XCTUnwrap(options.first?.steps.first?.lanes)
        XCTAssertEqual(lanes.lanesInTravelOrder.count, 3)
        XCTAssertEqual(lanes.lanesInTravelOrder[0].allowed, [.unknown])
        XCTAssertEqual(lanes.lanesInTravelOrder[0].evidence(for: .unknown), .unknown)
        XCTAssertTrue(lanes.lanesInTravelOrder[1].recommended)
        XCTAssertFalse(lanes.lanesInTravelOrder[2].recommended)
        XCTAssertEqual(lanes.lanesInTravelOrder[2].evidence(for: .straight), .compatible)
    }

    // MARK: - Direction-aware OSM parsing

    func testDirectionalTurnLanesAreReadInTravelOrderWithoutBlindReversal() {
        let tags = [
            "highway": "primary",
            "oneway": "no",
            "lanes:forward": "2",
            "lanes:backward": "2",
            "turn:lanes:forward": "left|right",
            "turn:lanes:backward": "right|left"
        ]
        let forward = OSMLaneParser.parse(tags: tags, direction: .forward, intendedManeuver: .right)
        XCTAssertEqual(forward?.lanesInTravelOrder.map(\.allowed), [[.left], [.right]])
        let backward = OSMLaneParser.parse(tags: tags, direction: .backward, intendedManeuver: .left)
        XCTAssertEqual(backward?.lanesInTravelOrder.map(\.allowed), [[.right], [.left]])
    }

    func testOneWayNegativeDoesNotBlindlyUseUnsuffixedTurnLanes() {
        let tags = [
            "highway": "primary",
            "oneway": "-1",
            "turn:lanes": "through|right"
        ]
        let detailed = OSMLaneParser.parseDetailed(tags: tags, direction: .backward,
                                                   intendedManeuver: .right)
        XCTAssertNil(detailed.guidance)
        XCTAssertEqual(detailed.rejectionReason, "noLaneTags")
    }

    func testLaneCountMismatchIsRejected() {
        let tags = [
            "highway": "primary",
            "oneway": "yes",
            "lanes": "3",
            "turn:lanes": "through|right"
        ]
        let detailed = OSMLaneParser.parseDetailed(tags: tags, direction: .forward,
                                                   intendedManeuver: .right)
        XCTAssertNil(detailed.guidance)
        XCTAssertEqual(detailed.rejectionReason, "laneCountMismatch")
    }

    func testBusAndRestrictedAccessLanesAreNotRecommended() {
        let tags = [
            "highway": "primary",
            "oneway": "yes",
            "turn:lanes": "through|through|right",
            "access:lanes": "yes|yes|no"
        ]
        let detailed = OSMLaneParser.parseDetailed(tags: tags, direction: .forward,
                                                   intendedManeuver: .right)
        XCTAssertNil(detailed.guidance)
        XCTAssertEqual(detailed.rejectionReason, "noCompatibleLane")
        XCTAssertEqual(detailed.restrictedLaneCount, 1)

        let bus = [
            "highway": "primary",
            "oneway": "yes",
            "turn:lanes": "through|right",
            "bus:lanes": "||designated" // one extra column -> mismatch, no partial merge
        ]
        let busResult = OSMLaneParser.parseDetailed(tags: bus, direction: .forward,
                                                    intendedManeuver: .right)
        XCTAssertNil(busResult.guidance)
        XCTAssertEqual(busResult.rejectionReason, "laneRestrictionCountMismatch")
    }

    func testDestinationLanesAreAttachedOnlyWhenCountsAgree() {
        let tags = [
            "highway": "primary",
            "oneway": "yes",
            "turn:lanes": "through|right",
            "destination:lanes": "Praha|Brno",
            "destination:ref:lanes": "D1|D2"
        ]
        let guidance = OSMLaneParser.parse(tags: tags, direction: .forward, intendedManeuver: .straight)
        XCTAssertEqual(guidance?.lanesInTravelOrder[0].destinations, ["Praha"])
        XCTAssertEqual(guidance?.lanesInTravelOrder[0].destinationRefs, ["D1"])
        XCTAssertEqual(guidance?.lanesInTravelOrder[1].destinations, ["Brno"])

        let mismatch = [
            "highway": "primary",
            "oneway": "yes",
            "turn:lanes": "through|right",
            "destination:lanes": "Praha|Brno|Ostrava"
        ]
        let mismatchGuidance = OSMLaneParser.parse(tags: mismatch, direction: .forward,
                                                   intendedManeuver: .straight)
        XCTAssertEqual(mismatchGuidance?.lanesInTravelOrder[0].destinations, [])
    }

    func testNoneIsUnknownAndNeverBecomesStraight() {
        let tags = [
            "highway": "primary",
            "oneway": "yes",
            "turn:lanes": "none|through"
        ]
        let guidance = OSMLaneParser.parse(tags: tags, direction: .forward, intendedManeuver: .straight)
        XCTAssertEqual(guidance?.lanesInTravelOrder[0].allowed, [.unknown])
        XCTAssertEqual(guidance?.lanesInTravelOrder[0].evidence, .unknown)
        XCTAssertFalse(guidance?.lanesInTravelOrder[0].allowed.contains(.straight) == true)
    }

    func testSharedCenterAndConditionalLaneAccessAreRejected() {
        let shared = [
            "highway": "primary",
            "oneway": "yes",
            "lanes": "3",
            "lanes:both_ways": "1",
            "turn:lanes": "left|through|right"
        ]
        let sharedResult = OSMLaneParser.parseDetailed(tags: shared, direction: .forward,
                                                       intendedManeuver: .straight)
        XCTAssertNil(sharedResult.guidance)
        XCTAssertEqual(sharedResult.rejectionReason, "sharedCenterLaneUncertain")

        let conditional = [
            "highway": "primary",
            "oneway": "yes",
            "turn:lanes": "through|right",
            "access:conditional": "no @ (Mo-Fr 07:00-09:00)"
        ]
        let conditionalResult = OSMLaneParser.parseDetailed(tags: conditional, direction: .forward,
                                                            intendedManeuver: .straight)
        XCTAssertNil(conditionalResult.guidance)
        XCTAssertEqual(conditionalResult.rejectionReason, "conditionalLaneAccess")
    }

    func testLayoutParseNeverFabricatesArrowsFromLaneCountAlone() {
        XCTAssertNil(OSMLaneParser.parseLayout(tags: ["highway": "primary", "lanes": "3"],
                                               direction: .forward))
    }

    // MARK: - Road reference edge cases

    func testRoadLabelDoesNotDuplicatePrimaryReference() {
        XCTAssertNil(RoadLabel.secondaryRef(name: nil, ref: "D1"))
        XCTAssertNil(RoadLabel.secondaryRef(name: "D1", ref: "D1"))
        XCTAssertEqual(RoadLabel.secondaryRef(name: "Sokolská", ref: "D1"), "D1")
    }

    func testBareNumericExitIdentifierIsNotAcceptedAsRoadReference() {
        let exitContext = RoadReferenceParser.Context(maneuverType: 20, isHighway: true,
                                                      exitNumbers: ["23"])
        XCTAssertNil(RoadReferenceParser.parse("23", context: exitContext))
        let roadContext = RoadReferenceParser.Context(maneuverType: 20, isHighway: true)
        XCTAssertEqual(RoadReferenceParser.parse("23", context: roadContext)?.display, "23")
    }

    func testUnparsedAlphanumericAliasDoesNotBecomePrimaryStreetName() {
        let split = RoadReferenceParser.splitStreetNames(
            ["L23"],
            context: RoadReferenceParser.Context(maneuverType: 10, isHighway: false)
        )
        XCTAssertTrue(split.names.isEmpty)
        XCTAssertEqual(split.aliases, ["L23"])
    }

    // MARK: - Independent association

    @MainActor
    func testResolverAssociatesRightTurnLaneWithConnectedDeparture() throws {
        let graph = try makeGraph(connected: true)
        let intersection = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0010))
        let routePoints = [
            try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0)),
            intersection,
            try XCTUnwrap(GeoPoint(latitude: 48.9990, longitude: 17.0010))
        ]
        let route = TestRoute(routePoints)
        let maneuverOffset = route.offset(at: 1)
        let maneuver = makeManeuver(at: intersection, offset: maneuverOffset, kind: .right)
        let request = ManeuverLaneResolver.Request(
            routeID: maneuver.routeID,
            provider: .valhalla,
            offset: 0,
            speed: 10,
            drivingSide: .right,
            maneuvers: [maneuver],
            positionAt: { route.position(at: $0) }
        )
        let output = ManeuverLaneResolver.resolve(graph: graph, request: request)
        let guidance = try XCTUnwrap(output.guidance)
        XCTAssertEqual(guidance.lanesInTravelOrder.count, 2)
        XCTAssertEqual(guidance.approachWayID, Int64(1))
        XCTAssertEqual(guidance.departureWayID, Int64(2))
        XCTAssertEqual(guidance.maneuverID, maneuver.id)
        XCTAssertEqual(guidance.lanesInTravelOrder.map(\.allowed), [[.straight], [.right]])
        XCTAssertTrue(guidance.lanesInTravelOrder[1].recommended)
        XCTAssertFalse(guidance.lanesInTravelOrder[0].recommended)
    }

    @MainActor
    func testResolverKeepsMultipleStraightThroughLanesCompatible() throws {
        let graph = try makeStraightGraph()
        let intersection = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0010))
        let routePoints = [
            try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0)),
            intersection,
            try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0022))
        ]
        let route = TestRoute(routePoints)
        let maneuver = makeManeuver(at: intersection, offset: route.offset(at: 1), kind: .straight)
        let request = ManeuverLaneResolver.Request(
            routeID: maneuver.routeID,
            provider: .valhalla,
            offset: 0,
            speed: 10,
            drivingSide: .right,
            maneuvers: [maneuver],
            positionAt: { route.position(at: $0) }
        )
        let output = ManeuverLaneResolver.resolve(graph: graph, request: request)
        let guidance = try XCTUnwrap(output.guidance)
        XCTAssertEqual(guidance.lanesInTravelOrder.count, 4)
        XCTAssertEqual(guidance.lanesInTravelOrder.map(\.allowed),
                       [[.left], [.straight], [.straight, .right], [.right]])
        XCTAssertEqual(guidance.lanesInTravelOrder.map(\.recommended),
                       [false, false, false, false])
        XCTAssertEqual(guidance.lanesInTravelOrder[1].evidence(for: .straight), .compatible)
        XCTAssertEqual(guidance.lanesInTravelOrder[2].evidence(for: .straight), .compatible)
    }

    @MainActor
    func testResolverRejectsProximityButDisconnectedDeparture() throws {
        let graph = try makeGraph(connected: false)
        let intersection = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0010))
        let routePoints = [
            try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0)),
            intersection,
            try XCTUnwrap(GeoPoint(latitude: 48.9990, longitude: 17.0010))
        ]
        let route = TestRoute(routePoints)
        let maneuver = makeManeuver(at: intersection, offset: route.offset(at: 1), kind: .right)
        let request = ManeuverLaneResolver.Request(
            routeID: maneuver.routeID,
            provider: .valhalla,
            offset: 0,
            speed: 10,
            drivingSide: .right,
            maneuvers: [maneuver],
            positionAt: { route.position(at: $0) }
        )
        let output = ManeuverLaneResolver.resolve(graph: graph, request: request)
        XCTAssertNil(output.guidance)
        XCTAssertEqual(output.rejectionReason, "approachDepartureDisconnected")
    }

    // MARK: - Voice

    func testCzechSingleLaneVoiceUsesNaturalWordingAndDoesNotRepeat() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0))
        let current = makeManeuver(at: point, offset: 100, kind: .right)
        let lanes = LaneGuidance(
            lanesInTravelOrder: [
                .init(allowed: [.straight], recommended: false),
                .init(allowed: [.straight, .right], recommended: true, evidenceByDirection: [
                    .init(.straight, .compatible), .init(.right, .recommended)
                ])
            ],
            approachBearingDegrees: nil,
            appliesBeforeMeters: 350,
            source: "Valhalla",
            confidence: 0.95,
            sourceKind: .valhalla
        )
        var policy = NavigationCuePolicy()
        let road = NavigationSettings.RoadValues()
        let progress = makeProgress(current: current, lanes: lanes, distance: 100)
        let first = policy.laneCue(route: current.routeID, progress: progress, lanes: lanes,
                                   distance: 100, speed: 10, mode: .full, road: road,
                                   locale: Locale(identifier: "cs"))
        XCTAssertEqual(first, "Držte se v pravém pruhu")
        XCTAssertNil(policy.laneCue(route: current.routeID, progress: progress, lanes: lanes,
                                    distance: 95, speed: 10, mode: .full, road: road,
                                    locale: Locale(identifier: "cs")))
    }

    func testCzechMultipleRightLaneVoiceAndMutedMode() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0))
        let current = makeManeuver(at: point, offset: 100, kind: .right)
        let lanes = LaneGuidance(
            lanesInTravelOrder: [
                .init(allowed: [.straight], recommended: false),
                .init(allowed: [.right], recommended: true),
                .init(allowed: [.right], recommended: true)
            ],
            approachBearingDegrees: nil,
            appliesBeforeMeters: 350,
            source: "OpenStreetMap",
            confidence: 0.86,
            sourceKind: .openStreetMap
        )
        var policy = NavigationCuePolicy()
        let road = NavigationSettings.RoadValues()
        let progress = makeProgress(current: current, lanes: lanes, distance: 100)
        XCTAssertEqual(
            policy.laneCue(route: current.routeID, progress: progress, lanes: lanes,
                           distance: 100, speed: 10, mode: .full, road: road,
                           locale: Locale(identifier: "cs")),
            "Použijte jeden ze dvou pravých pruhů"
        )

        var mutedPolicy = NavigationCuePolicy()
        XCTAssertNil(mutedPolicy.laneCue(route: current.routeID, progress: progress, lanes: lanes,
                                         distance: 100, speed: 10, mode: .alerts, road: road,
                                         locale: Locale(identifier: "cs")))
    }

    func testStraightThroughContextDoesNotBorrowMotorwayExitPrefix() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0))
        let current = makeManeuver(at: point, offset: 400, kind: .exit)
        let lanes = LaneGuidance(
            lanesInTravelOrder: [
                .init(allowed: [.left], recommended: false),
                .init(allowed: [.straight], recommended: true),
                .init(allowed: [.right], recommended: false)
            ],
            approachBearingDegrees: nil,
            appliesBeforeMeters: 350,
            source: "OpenStreetMap",
            confidence: 0.86,
            sourceKind: .openStreetMap,
            contextID: "osm-straight-1-2"
        )
        var policy = NavigationCuePolicy()
        let progress = makeProgress(current: current, lanes: lanes, distance: 120,
                                    straightThrough: lanes, straightThroughDistance: 120)
        let prompt = policy.laneCue(route: current.routeID, progress: progress, lanes: lanes,
                                    distance: 120, speed: 10, mode: .full,
                                    road: NavigationSettings.RoadValues(),
                                    locale: Locale(identifier: "cs"))
        XCTAssertEqual(prompt, "Pokračujte rovně prostředním pruhem")
        XCTAssertFalse(prompt?.contains("sjezd") == true)
    }

    // MARK: - Signboards

    func testSignpostDisplayUsesVerifiedFieldsOnly() {
        let sign = RouteSignpost(
            exitNumber: "203",
            branchNames: [],
            towardNames: ["Svitavy"],
            roadNumbers: ["50"],
            interchangeNames: ["Brno-východ"],
            exitNumbers: ["203"],
            source: .valhalla
        )
        XCTAssertEqual(sign.displayExitNumber, "203")
        XCTAssertEqual(sign.primaryInterchangeName, "Brno-východ")
        XCTAssertTrue(sign.hasDisplayableContent)
        XCTAssertEqual(sign.source, .valhalla)
    }

    // MARK: - HUD lifecycle

    func testUnrelatedCurrentRoadLayoutCannotAppearUnderAnotherManeuver() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0))
        let current = NavigationManeuver(
            routeID: UUID(), legIndex: 0, stepIndex: 0,
            step: RouteManeuver(instruction: "Turn right", notice: nil, distance: 100,
                                geometry: [point], source: .valhalla, structuredKind: .right),
            location: point, offset: 100, kind: .right, confidence: .confirmed,
            exitNumber: nil, roadName: "Departure", roadRef: nil,
            signpost: nil, lanes: nil, stepStartOffset: nil, stepEndOffset: nil
        )
        let layout = LaneGuidance(
            lanesInTravelOrder: [.init(allowed: [.straight], recommended: false)],
            approachBearingDegrees: nil,
            appliesBeforeMeters: 350,
            source: "OpenStreetMap (layout)",
            confidence: 0.5,
            sourceKind: .openStreetMap
        )
        let progress = NavigationProgress(
            legIndex: 0, offset: 0, previousDistance: 0, remainingDistance: 500,
            remainingTime: 60, waypointTime: 60, eta: Date(), current: current, following: nil,
            maneuverDistance: 50, waypoint: .coordinate(point), remainingStops: 0,
            reliable: true, contextualLanes: layout
        )
        XCTAssertNil(progress.activeLanes, "A current-road layout without maneuver identity must not show")

        let associated = LaneGuidance(
            lanesInTravelOrder: [.init(allowed: [.right], recommended: true)],
            approachBearingDegrees: nil,
            appliesBeforeMeters: 350,
            source: "OpenStreetMap",
            confidence: 0.86,
            sourceKind: .openStreetMap,
            maneuverID: current.id
        )
        let associatedProgress = NavigationProgress(
            legIndex: 0, offset: 0, previousDistance: 0, remainingDistance: 500,
            remainingTime: 60, waypointTime: 60, eta: Date(), current: current, following: nil,
            maneuverDistance: 50, waypoint: .coordinate(point), remainingStops: 0,
            reliable: true, contextualLanes: associated
        )
        XCTAssertEqual(associatedProgress.activeLanes?.lanesInTravelOrder.first?.allowed, [.right])

        let straight = LaneGuidance(
            lanesInTravelOrder: [.init(allowed: [.straight], recommended: false)],
            approachBearingDegrees: nil,
            appliesBeforeMeters: 400,
            source: "OpenStreetMap",
            confidence: 0.8,
            sourceKind: .openStreetMap,
            contextID: "osm-straight-1-2"
        )
        let straightProgress = NavigationProgress(
            legIndex: 0, offset: 0, previousDistance: 0, remainingDistance: 500,
            remainingTime: 60, waypointTime: 60, eta: Date(), current: current, following: nil,
            maneuverDistance: 50, waypoint: .coordinate(point), remainingStops: 0,
            reliable: true, contextualLanes: nil,
            straightThroughLanes: straight, straightThroughDistance: 120,
            straightThroughContextID: "osm-straight-1-2"
        )
        XCTAssertEqual(straightProgress.activeLanes?.contextID, "osm-straight-1-2")
    }

    // MARK: - Fixtures

    private func makeGraph(connected: Bool) throws -> RoadGraph {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let secondStart = connected ? 2 : 9
        let json = """
        {
          "osm3s": { "timestamp_osm_base": "\(timestamp)" },
          "elements": [
            {
              "type": "way", "id": 1, "nodes": [1, 2],
              "tags": {
                "highway": "primary", "oneway": "yes", "name": "Approach",
                "lanes:forward": "2", "turn:lanes:forward": "through|right"
              },
              "geometry": [
                { "lat": 49.0, "lon": 17.0000 },
                { "lat": 49.0, "lon": 17.0010 }
              ]
            },
            {
              "type": "way", "id": 2, "nodes": [\(secondStart), 3],
              "tags": { "highway": "primary", "oneway": "yes", "name": "Departure" },
              "geometry": [
                { "lat": 49.0, "lon": 17.0010 },
                { "lat": 48.9990, "lon": 17.0010 }
              ]
            }
          ]
        }
        """
        let point = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0010))
        let tile = try XCTUnwrap(RoadTile(at: point))
        return try RoadGraph(data: Data(json.utf8), tile: tile, fetchedAt: Date())
    }

    private func makeStraightGraph() throws -> RoadGraph {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let json = """
        {
          "osm3s": { "timestamp_osm_base": "\(timestamp)" },
          "elements": [
            {
              "type": "way", "id": 1, "nodes": [1, 2],
              "tags": {
                "highway": "primary", "oneway": "yes", "name": "Approach",
                "lanes:forward": "4", "turn:lanes:forward": "left|through|through;right|right"
              },
              "geometry": [
                { "lat": 49.0, "lon": 17.0000 },
                { "lat": 49.0, "lon": 17.0010 }
              ]
            },
            {
              "type": "way", "id": 2, "nodes": [2, 3],
              "tags": { "highway": "primary", "oneway": "yes", "name": "Continuation" },
              "geometry": [
                { "lat": 49.0, "lon": 17.0010 },
                { "lat": 49.0, "lon": 17.0022 }
              ]
            },
            {
              "type": "way", "id": 3, "nodes": [2, 4],
              "tags": { "highway": "residential", "name": "Side street" },
              "geometry": [
                { "lat": 49.0, "lon": 17.0010 },
                { "lat": 49.0010, "lon": 17.0010 }
              ]
            }
          ]
        }
        """
        let point = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0010))
        let tile = try XCTUnwrap(RoadTile(at: point))
        return try RoadGraph(data: Data(json.utf8), tile: tile, fetchedAt: Date())
    }

    private func makeProgress(current: NavigationManeuver, lanes: LaneGuidance?,
                              distance: Double,
                              straightThrough: LaneGuidance? = nil,
                              straightThroughDistance: Double? = nil) -> NavigationProgress {
        let point = current.location
        return NavigationProgress(
            legIndex: 0, offset: 0, previousDistance: 0, remainingDistance: 500,
            remainingTime: 60, waypointTime: 60, eta: Date(), current: current, following: nil,
            maneuverDistance: distance, waypoint: .coordinate(point), remainingStops: 0,
            reliable: true, contextualLanes: lanes,
            straightThroughLanes: straightThrough,
            straightThroughDistance: straightThroughDistance,
            straightThroughContextID: straightThrough?.contextID
        )
    }

    private func makeManeuver(at point: GeoPoint, offset: Double,
                              kind: NavigationManeuver.Kind) -> NavigationManeuver {
        let routeID = UUID()
        let step = RouteManeuver(
            instruction: "Turn right",
            notice: nil,
            distance: 100,
            geometry: [point],
            source: .valhalla,
            structuredKind: .right
        )
        return NavigationManeuver(
            routeID: routeID, legIndex: 0, stepIndex: 0,
            step: step, location: point, offset: offset, kind: kind, confidence: .confirmed,
            exitNumber: nil, roadName: "Departure", roadRef: nil,
            signpost: nil, lanes: nil, stepStartOffset: nil, stepEndOffset: nil
        )
    }
}

private struct TestRoute {
    let points: [GeoPoint]
    let cumulative: [Double]

    init(_ points: [GeoPoint]) {
        self.points = points
        var running: [Double] = [0]
        for index in 1..<points.count {
            running.append(running[index - 1] + points[index - 1].distance(to: points[index]))
        }
        cumulative = running
    }

    var length: Double { cumulative.last ?? 0 }

    func offset(at index: Int) -> Double {
        guard cumulative.indices.contains(index) else { return 0 }
        return cumulative[index]
    }

    func position(at offset: Double) -> GeoPoint? {
        guard let first = points.first, let last = points.last else { return nil }
        if offset <= 0 { return first }
        if offset >= length { return last }
        for index in 1..<points.count where cumulative[index] >= offset {
            let segment = cumulative[index] - cumulative[index - 1]
            let fraction = segment > 0 ? (offset - cumulative[index - 1]) / segment : 0
            return NavigationMath.interpolate(points[index - 1], points[index], fraction)
        }
        return last
    }
}
