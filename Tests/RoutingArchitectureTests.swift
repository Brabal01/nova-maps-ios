import XCTest
@testable import NovaMaps

@MainActor
final class RoutingArchitectureTests: XCTestCase {
    func testPolylineCodecDecodesPrecision6And7() {
        // Real OSRM precision-6 polyline from Olomouc Divadelni
        let osrmPoints = PolylineCodec.decode("gw|q}Ai`z{_@zC`I~Ohb@z@tBr@fB", precision: 6)
        XCTAssertGreaterThanOrEqual(osrmPoints.count, 4)
        XCTAssertEqual(osrmPoints[0].latitude, 49.59322, accuracy: 0.001)
        XCTAssertEqual(osrmPoints[0].longitude, 17.24981, accuracy: 0.001)

        // Real Transitous MOTIS precision-7 polyline from Prague
        let transitPoints = PolylineCodec.decode("ajjfz\\uzddrGyh@c}@", precision: 7)
        XCTAssertEqual(transitPoints.count, 2)
        XCTAssertEqual(transitPoints[0].latitude, 50.0815, accuracy: 0.01)
        XCTAssertEqual(transitPoints[0].longitude, 14.4265, accuracy: 0.01)
    }

    func testValhallaDecoderParsesStructuredRoundaboutAndSignpost() throws {
        let json = """
        {
          "trip": {
            "summary": { "length": 1.25, "time": 120.0, "has_toll": false, "has_highway": true },
            "legs": [{
              "shape": "gw|q}Ai`z{_@zC`I~Ohb@z@tBr@fB",
              "maneuvers": [
                {
                  "type": 1,
                  "instruction": "Jeďte na jihovýchod na Dolní náměstí.",
                  "street_names": ["Dolní náměstí"],
                  "time": 45.0,
                  "length": 0.45,
                  "begin_shape_index": 0,
                  "end_shape_index": 2
                },
                {
                  "type": 26,
                  "instruction": "Vjeďte na kruhový objezd a sjeďte na 2. výjezdu na Lafayettova.",
                  "street_names": ["Lafayettova"],
                  "time": 25.0,
                  "length": 0.2,
                  "begin_shape_index": 2,
                  "end_shape_index": 4,
                  "roundabout_exit_count": 2,
                  "sign": {
                    "exit_number_elements": [{"text": "12"}],
                    "exit_toward_elements": [{"text": "Brno"}],
                    "exit_branch_elements": [{"text": "D35", "is_route_number": true}],
                    "exit_name_elements": [{"text": "Olomouc-East"}]
                  }
                }
              ]
            }]
          }
        }
        """.data(using: .utf8)!

        let options = try ValhallaRoutingProvider.decode(json, mode: .driving)
        XCTAssertEqual(options.count, 1)
        let opt = options[0]
        XCTAssertEqual(opt.providerMetadata.provider, .valhalla)
        XCTAssertEqual(opt.providerMetadata.dataQuality, .structured)
        XCTAssertEqual(opt.tolls, .absent)
        XCTAssertEqual(opt.highways, .present)
        XCTAssertEqual(opt.steps.count, 2)
        XCTAssertEqual(opt.steps[1].structuredKind, .roundaboutEnter)
        XCTAssertEqual(opt.steps[1].exitNumber, 2)
        XCTAssertEqual(opt.steps[1].shapeIndex, 2)
        XCTAssertEqual(opt.steps[1].signpost?.exitNumber, "12")
        XCTAssertEqual(opt.steps[1].signpost?.roadNumbers, ["D35"])
        XCTAssertEqual(opt.steps[1].signpost?.interchangeNames, ["Olomouc-East"])
        XCTAssertEqual(opt.steps[1].duration, 25.0)
    }

    func testValhallaStraightRampRetainsNeutralRampSemantics() {
        XCTAssertEqual(ValhallaRoutingProvider.mapManeuverType(8), .straight)
        XCTAssertEqual(ValhallaRoutingProvider.mapManeuverType(17), .rampStraight)
        XCTAssertEqual(ValhallaRoutingProvider.mapManeuverType(18), .rampOn)
        XCTAssertEqual(ValhallaRoutingProvider.mapManeuverType(20), .exit)
        XCTAssertEqual(NavigationManeuver.Kind.rampStraight.symbol, "arrow.up.square")
    }

    func testOSRMDecoderParsesLaneGuidanceAndSignposts() throws {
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
                "ref": "446",
                "destinations": "Brno, Prostějov",
                "maneuver": {
                  "type": "turn",
                  "modifier": "right",
                  "location": [17.2489, 49.5928],
                  "bearing_before": 232,
                  "bearing_after": 319
                },
                "intersections": [{
                  "lanes": [
                    { "indications": ["straight"], "valid": false },
                    { "indications": ["straight", "right"], "valid": true },
                    { "indications": ["left", "straight"], "valid": true }
                  ]
                }]
              }]
            }]
          }]
        }
        """.data(using: .utf8)!

        let options = try OSRMRoutingProvider.decode(json, mode: .driving)
        XCTAssertEqual(options.count, 1)
        let step = try XCTUnwrap(options[0].steps.first)
        XCTAssertEqual(step.structuredKind, .right)
        XCTAssertEqual(step.roadRef, "446")
        XCTAssertEqual(step.signpost?.towardNames, ["Brno", "Prostějov"])
        let lanes = try XCTUnwrap(step.lanes)
        XCTAssertEqual(lanes.lanesInTravelOrder.count, 3)
        XCTAssertFalse(lanes.lanesInTravelOrder[0].recommended)
        let matching = lanes.lanesInTravelOrder[1]
        XCTAssertTrue(matching.recommended)
        XCTAssertEqual(matching.allowed, [.straight, .right])
        XCTAssertEqual(matching.evidence(for: .right), .recommended)
        XCTAssertEqual(matching.evidence(for: .straight), .compatible)
        let unresolved = lanes.lanesInTravelOrder[2]
        XCTAssertTrue(unresolved.recommended)
        XCTAssertEqual(unresolved.allowed, [.left, .straight])
        XCTAssertEqual(unresolved.evidenceByDirection.map(\.evidence), [.compatible, .compatible])
    }

    func testTransitousDecoderParsesPraguePIDTramLeg() throws {
        let json = """
        {
          "itineraries": [{
            "duration": 600,
            "legs": [
              {
                "mode": "WALK",
                "from": { "name": "START", "lat": 50.0815, "lon": 14.4265 },
                "to": { "name": "Václavské náměstí", "stopId": "PID_1", "lat": 50.0825, "lon": 14.4252, "track": "A" },
                "duration": 180,
                "distance": 150,
                "startTime": "2026-12-02T13:42:00Z",
                "endTime": "2026-12-02T13:45:00Z",
                "realTime": false,
                "legGeometry": { "points": "ajjfz\\\\uzddrGyh@c}@", "precision": 7 }
              },
              {
                "mode": "TRAM",
                "from": { "name": "Václavské náměstí", "stopId": "PID_1", "lat": 50.0825, "lon": 14.4252, "track": "A" },
                "to": { "name": "Újezd", "stopId": "PID_4", "lat": 50.0812, "lon": 14.4051, "track": "D" },
                "duration": 420,
                "startTime": "2026-12-02T13:47:00Z",
                "scheduledStartTime": "2026-12-02T13:45:00Z",
                "endTime": "2026-12-02T13:54:00Z",
                "scheduledEndTime": "2026-12-02T13:52:00Z",
                "realTime": true,
                "headsign": "Sídliště Řepy",
                "routeShortName": "9",
                "routeColor": "7a0603",
                "routeTextColor": "ffffff",
                "agencyName": "Pražská integrovaná doprava",
                "intermediateStops": [
                  { "name": "Národní třída", "stopId": "PID_2", "lat": 50.0816, "lon": 14.4194, "arrival": "2026-12-02T13:50:00Z" }
                ],
                "legGeometry": { "points": "ajjfz\\\\uzddrGyh@c}@", "precision": 7 }
              }
            ]
          }]
        }
        """.data(using: .utf8)!

        let options = try TransitousRoutingProvider.decode(json)
        XCTAssertEqual(options.count, 1)
        let opt = options[0]
        XCTAssertEqual(opt.providerMetadata.provider, .transitous)
        XCTAssertEqual(opt.providerMetadata.dataQuality, .transitLive)
        XCTAssertEqual(opt.transitLegs.count, 2)
        XCTAssertEqual(opt.transitLegs[0].kind, .walk)
        XCTAssertEqual(opt.transitLegs[1].kind, .tram)
        XCTAssertEqual(opt.transitLegs[1].shortName, "9")
        XCTAssertEqual(opt.transitLegs[1].colorHex, "7a0603")
        XCTAssertEqual(opt.transitLegs[1].delayMinutes, 2)
        XCTAssertEqual(opt.transitLegs[1].stopCount, 2)
    }

    func testRouteValidatorRejectsStraightLineBogusRoute() {
        let start = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let end = GeoPoint(latitude: 49.6100, longitude: 17.2800)!
        let straightOnly = LegOption(
            name: "Invalid", distance: 2500, duration: 180,
            geometry: [start, end], steps: [], notices: [], tolls: .unavailable, highways: .unavailable
        )
        let result = RouteValidator.normalize(straightOnly, start: start, end: end, rejectStraightLine: true)
        XCTAssertNil(result.option)
    }

    func testOSRMRejectsWalkingAndCyclingRoutesAndMatrices() async throws {
        let start = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let end = GeoPoint(latitude: 49.5955, longitude: 17.2600)!
        let offlineEndpoint = URL(fileURLWithPath: "/unsupported-osrm-request")
        let routes = OSRMRoutingProvider(baseURL: offlineEndpoint)
        let matrix = OSRMMatrixProvider(baseURL: offlineEndpoint)

        for mode: RouteMode in [.walking, .cycling] {
            let request = LegRequest(start: start, end: end, mode: mode,
                                     preferences: RoutePreferences(), schedule: .now, wantsAlternatives: true)
            do {
                _ = try await routes.options(for: request)
                XCTFail("OSRM returned a route for \(mode)")
            } catch let issue as RoutingIssue {
                XCTAssertEqual(issue, .unsupportedMode)
            }
            do {
                _ = try await matrix.matrix(for: [start, end], mode: mode, preferences: RoutePreferences())
                XCTFail("OSRM returned a matrix for \(mode)")
            } catch let issue as ItineraryOptimizationError {
                XCTAssertEqual(issue, .unsupportedMode)
            }
        }
    }

    func testCompositePreservesUnsupportedOSRMPreferenceAndReportsValhallaFallback() async throws {
        let start = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let mid = GeoPoint(latitude: 49.5945, longitude: 17.2550)!
        let end = GeoPoint(latitude: 49.5955, longitude: 17.2600)!
        let validOption = LegOption(
            name: "Walking route", distance: 750, duration: 540,
            geometry: [start, mid, end], steps: [], notices: [], tolls: .unavailable, highways: .unavailable,
            providerMetadata: RouteProviderMetadata(provider: .valhalla, fallbackFrom: nil,
                                                    dataQuality: .structured, attribution: "Valhalla")
        )
        let osrm = StubProvider { _ in
            XCTFail("The composite must never ask driving-only OSRM for walking")
            return []
        }
        let valhalla = StubProvider { _ in [validOption] }
        let request = LegRequest(start: start, end: end, mode: .walking,
                                 preferences: RoutePreferences(), schedule: .now, wantsAlternatives: false)
        let noFallback = CompositeRoutingProvider(valhalla: valhalla, osrm: osrm,
                                                  preferredProvider: { .osrm }, allowFallback: { false })
        do {
            _ = try await noFallback.options(for: request)
            XCTFail("An unsupported mode must respect disabled fallback")
        } catch let issue as RoutingIssue {
            XCTAssertEqual(issue, .unsupportedMode)
        }
        let fallback = CompositeRoutingProvider(valhalla: valhalla, osrm: osrm,
                                                preferredProvider: { .osrm }, allowFallback: { true })
        let options = try await fallback.options(for: request)
        XCTAssertEqual(options.first?.providerMetadata.provider, .valhalla)
        XCTAssertEqual(options.first?.providerMetadata.fallbackFrom, .osrm)
        XCTAssertEqual(options.first?.geometry, validOption.geometry)
    }

    func testCompositeRoutingProviderFallsBackCleanlyAndRecordsMetadata() async throws {
        let start = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let mid = GeoPoint(latitude: 49.5945, longitude: 17.2550)!
        let end = GeoPoint(latitude: 49.5955, longitude: 17.2600)!
        let validOption = LegOption(
            name: "Valhalla Street", distance: 700, duration: 60,
            geometry: [start, mid, end], steps: [], notices: [], tolls: .absent, highways: .absent,
            providerMetadata: RouteProviderMetadata(provider: .valhalla, fallbackFrom: nil, dataQuality: .structured, attribution: "Valhalla")
        )

        let failingApple = StubProvider { _ in throw RoutingIssue.throttled }
        let workingValhalla = StubProvider { _ in [validOption] }
        let failingOSRM = StubProvider { _ in throw RoutingIssue.unavailable }
        let failingTransit = StubProvider { _ in throw RoutingIssue.unavailable }

        let composite = CompositeRoutingProvider(
            apple: failingApple,
            valhalla: workingValhalla,
            osrm: failingOSRM,
            transitous: failingTransit,
            preferredProvider: { .automatic },
            allowFallback: { true }
        )

        let request = LegRequest(start: start, end: end, mode: .driving, preferences: RoutePreferences(), schedule: .now, wantsAlternatives: true)
        let options = try await composite.options(for: request)
        XCTAssertEqual(options.count, 1)
        XCTAssertEqual(options[0].providerMetadata.provider, .valhalla)
        XCTAssertEqual(options[0].providerMetadata.fallbackFrom, .apple)
    }
}

@MainActor
private final class StubProvider: RoutingProvider {
    let handler: (LegRequest) async throws -> [LegOption]
    init(_ handler: @escaping (LegRequest) async throws -> [LegOption]) { self.handler = handler }
    func options(for request: LegRequest) async throws -> [LegOption] { try await handler(request) }
}
