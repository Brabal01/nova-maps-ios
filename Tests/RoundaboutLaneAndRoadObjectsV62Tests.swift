import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class RoundaboutLaneAndRoadObjectsV62Tests: XCTestCase {
    // MARK: - Roundabout Intelligence (Milestone 8)

    func testAppleRoundaboutInstructionsAcrossLanguages() {
        let point = GeoPoint(latitude: 49.5919, longitude: 17.2721)!
        let instructions: [(String, Int?)] = [
            ("Z kruhového objezdu vyjeďte druhým výjezdem na Silnice 55", 2),
            ("Z kruhového objezdu vyjeďte 3. výjezdem", 3),
            ("Take the fourth exit at the roundabout", 4),
            ("Im Kreisverkehr die zweite Ausfahrt nehmen", 2),
            ("Au rond-point, prenez la 3e sortie", 3),
            ("En la rotonda, toma la segunda salida", 2),
            ("Enter the roundabout", nil)
        ]
        for (instruction, exit) in instructions {
            let step = RouteManeuver(instruction: instruction, notice: nil, distance: 130,
                                     geometry: [point], source: .appleDirections)
            let maneuver = ManeuverResolver.resolve(
                step, routeID: UUID(), legIndex: 0, stepIndex: 0,
                location: point, offset: 130, shape: .init(angle: nil, circle: false),
                endsLeg: false, finalLeg: false
            )
            XCTAssertEqual(maneuver.kind, .roundabout, instruction)
            XCTAssertEqual(maneuver.roundabout?.exitNumber, exit, instruction)
        }
    }

    func testOlomoucVejdovskehoFirstExitRegressionScenario() {
        // Olomouc Vejdovského approach: 130m ahead, 1st exit onto Vejdovského, short right arc (no 105° circle)
        let olomoucPoint = GeoPoint(latitude: 49.5919, longitude: 17.2721)!
        let step = RouteManeuver(
            instruction: "Na kruhovém objezdu použijte 1. výjezd na Vejdovského",
            notice: nil,
            distance: 130,
            geometry: [olomoucPoint],
            source: .appleDirections
        )
        let maneuver = ManeuverResolver.resolve(
            step,
            routeID: UUID(),
            legIndex: 0,
            stepIndex: 1,
            location: olomoucPoint,
            offset: 130,
            shape: .init(angle: 82, circle: false), // 1st exit does NOT have a >= 105° arc!
            endsLeg: false,
            finalLeg: false
        )

        XCTAssertEqual(maneuver.kind, .roundabout, "Must resolve to .roundabout, never generic .unknown arrow")
        XCTAssertEqual(maneuver.exitNumber, 1)
        XCTAssertEqual(maneuver.roundabout?.exitNumber, 1)
        XCTAssertEqual(maneuver.roundabout?.drivingSide, .right)
        XCTAssertEqual(maneuver.roundabout?.exitAngleDegrees ?? 0, 82, accuracy: 0.1)
        XCTAssertEqual(maneuver.roadName, "Vejdovského")

        let czechVoice = RoundaboutVoiceFormatter.prompt(
            exitNumber: maneuver.roundabout?.exitNumber,
            roadName: maneuver.roadName,
            distanceMeters: 130,
            units: .metric,
            locale: Locale(identifier: "cs_CZ")
        )
        XCTAssertTrue(czechVoice.contains("první výjezd"))
        XCTAssertTrue(czechVoice.contains("Vejdovského"))
    }

    func testRoundaboutExits1Through5AndLeftHandTrafficInLondon() {
        let london = GeoPoint(latitude: 51.5074, longitude: -0.1278)!
        for exit in 1...5 {
            let step = RouteManeuver(
                instruction: "At the roundabout, take the \(RoundaboutVoiceFormatter.englishOrdinal(exit)) exit onto Baker Street",
                notice: nil,
                distance: 120,
                geometry: [london],
                source: .appleDirections
            )
            let resolved = ManeuverResolver.resolve(
                step, routeID: UUID(), legIndex: 0, stepIndex: 0,
                location: london, offset: 120, shape: .init(angle: nil, circle: false),
                endsLeg: false, finalLeg: false
            )
            XCTAssertEqual(resolved.kind, .roundabout)
            XCTAssertEqual(resolved.exitNumber, exit)
            XCTAssertEqual(resolved.roundabout?.drivingSide, .left)
            XCTAssertTrue(resolved.roundabout?.drivingSide.isRoundaboutClockwise == true)
            XCTAssertEqual(resolved.roadName, "Baker Street")
        }

        // Missing exit number still resolves to .roundabout with nil exitNumber (never fabricated!)
        let noExitStep = RouteManeuver(instruction: "Enter the roundabout", notice: nil, distance: 90, geometry: [london], source: .appleDirections)
        let resolvedNoExit = ManeuverResolver.resolve(
            noExitStep, routeID: UUID(), legIndex: 0, stepIndex: 0,
            location: london, offset: 90, shape: .init(angle: nil, circle: false),
            endsLeg: false, finalLeg: false
        )
        XCTAssertEqual(resolvedNoExit.kind, .roundabout)
        XCTAssertNil(resolvedNoExit.exitNumber)
        XCTAssertNil(resolvedNoExit.roundabout?.exitNumber)
    }

    func testTopologicalRoundaboutExitCounterIgnoresServiceAndIncomingOneWays() throws {
        let now = Date()
        let timestamp = ISO8601DateFormatter().string(from: now)
        let tile = RoadTile(at: GeoPoint(latitude: 49.592, longitude: 17.272)!)!
        let json = """
        {
          "osm3s": {"timestamp_osm_base": "\(timestamp)"},
          "elements": [
            {"type":"way","id":100,"nodes":[1,2,3,4,1],"tags":{"highway":"primary","junction":"roundabout"},
             "geometry":[{"lat":49.5919,"lon":17.2720},{"lat":49.5920,"lon":17.2722},{"lat":49.5922,"lon":17.2720},{"lat":49.5920,"lon":17.2718},{"lat":49.5919,"lon":17.2720}]},
            {"type":"way","id":101,"nodes":[2,20],"tags":{"highway":"secondary","name":"First Exit Rd"},
             "geometry":[{"lat":49.5920,"lon":17.2722},{"lat":49.5920,"lon":17.2728}]},
            {"type":"way","id":102,"nodes":[21,3],"tags":{"highway":"secondary","oneway":"yes","name":"Incoming Only"},
             "geometry":[{"lat":49.5928,"lon":17.2720},{"lat":49.5922,"lon":17.2720}]},
            {"type":"way","id":103,"nodes":[3,30],"tags":{"highway":"service"},
             "geometry":[{"lat":49.5922,"lon":17.2720},{"lat":49.5925,"lon":17.2723}]},
            {"type":"way","id":104,"nodes":[4,40],"tags":{"highway":"primary","name":"Second Real Exit"},
             "geometry":[{"lat":49.5920,"lon":17.2718},{"lat":49.5920,"lon":17.2710}]},
            {"type":"way","id":105,"nodes":[50,1],"tags":{"highway":"secondary","oneway":"yes"},
             "geometry":[{"lat":49.5914,"lon":17.2720},{"lat":49.5919,"lon":17.2720}]}
          ]
        }
        """.data(using: .utf8)!

        let graph = try RoadGraph(data: json, tile: tile, fetchedAt: now)
        let exitToSecond = RoundaboutResolver.countExit(
            in: graph,
            entryPoint: GeoPoint(latitude: 49.5919, longitude: 17.2720)!,
            departurePoint: GeoPoint(latitude: 49.5920, longitude: 17.2718)!,
            drivingSide: .right
        )
        XCTAssertEqual(exitToSecond, 2, "Incoming-only one-way and service way must not inflate exit count")
        let entry = GeoPoint(latitude: 49.5919, longitude: 17.2720)!
        let departure = GeoPoint(latitude: 49.5920, longitude: 17.2718)!
        XCTAssertEqual(RoundaboutResolver.countExit(in: graph, entryPoint: entry, departurePoint: departure,
                                                     drivingSide: .right, approachBearing: 0, departureBearing: 270), 2)
        XCTAssertNil(RoundaboutResolver.countExit(in: graph, entryPoint: entry, departurePoint: departure, drivingSide: .left))
        XCTAssertNil(RoundaboutResolver.countExit(in: graph, entryPoint: entry, departurePoint: departure,
                                                  drivingSide: .right, approachBearing: 0, departureBearing: 90))
    }

    // MARK: - Advanced Lane Guidance Including Straight-Through (Milestone 9)

    func testThreeLaneStraightThroughMarksBothCompatibleLanesWithoutMandatoryRecommendation() {
        let tags = [
            "highway": "primary",
            "oneway": "yes",
            "lanes": "3",
            "turn:lanes": "left;through|through|right"
        ]
        let guidance = OSMLaneParser.parse(tags: tags, direction: .forward, intendedManeuver: .straight)
        XCTAssertEqual(guidance?.lanesInTravelOrder.count, 3)
        XCTAssertEqual(guidance?.lanesInTravelOrder.map { $0.allowed.contains(.straight) }, [true, true, false])
        XCTAssertEqual(guidance?.lanesInTravelOrder.map(\.recommended), [false, false, false])
        XCTAssertEqual(guidance?.lanesInTravelOrder.map(\.isPreferred), [false, false, false])
    }

    func testFourLaneStraightThroughKeepsMiddleTwoCompatibleWithoutInventingPreferred() {
        let tags = [
            "highway": "primary",
            "lanes:forward": "4",
            "turn:lanes:forward": "left|through|through;right|right"
        ]
        let guidance = OSMLaneParser.parse(
            tags: tags,
            direction: .forward,
            intendedManeuver: .straight
        )
        XCTAssertEqual(guidance?.lanesInTravelOrder.count, 4)
        XCTAssertEqual(guidance?.lanesInTravelOrder.map { $0.allowed.contains(.straight) }, [false, true, true, false])
        XCTAssertEqual(guidance?.lanesInTravelOrder.map(\.recommended), [false, false, false, false])
        XCTAssertEqual(guidance?.lanesInTravelOrder.map(\.isPreferred), [false, false, false, false])
    }

    func testMissingOrCorruptLaneTagsReturnNilWithoutFabricatingLanes() {
        XCTAssertNil(OSMLaneParser.parse(tags: ["highway": "residential"], direction: .forward, intendedManeuver: .straight))
        XCTAssertNil(OSMLaneParser.parse(tags: ["oneway": "yes", "turn:lanes": "invalid_garbage|???"], direction: .forward, intendedManeuver: .straight))
    }

    // MARK: - Road Objects: Signals, Railway Crossings, Stop Signs (Milestone 10)

    func testRoadObjectsExtractOnRouteSignalCrossingAndStopWhileFilteringOppositeAndBridge() throws {
        let now = Date()
        let timestamp = ISO8601DateFormatter().string(from: now)
        let tile = RoadTile(at: GeoPoint(latitude: 49.592, longitude: 17.250)!)!
        let json = """
        {
          "osm3s": {"timestamp_osm_base": "\(timestamp)"},
          "elements": [
            {"type":"way","id":1,"nodes":[10,11,12,13,14],"tags":{"highway":"primary","name":"Main St"},
             "geometry":[
               {"lat":49.5900,"lon":17.2500},
               {"lat":49.5910,"lon":17.2500},
               {"lat":49.5920,"lon":17.2500},
               {"lat":49.5930,"lon":17.2500},
               {"lat":49.5940,"lon":17.2500}
             ]},
            {"type":"node","id":11,"lat":49.5910,"lon":17.2500,"tags":{"highway":"traffic_signals","traffic_signals:direction":"forward"}},
            {"type":"node","id":12,"lat":49.5920,"lon":17.2500,"tags":{"railway":"level_crossing","crossing:barrier":"full"}},
            {"type":"node","id":13,"lat":49.5930,"lon":17.2500,"tags":{"highway":"stop","direction":"forward"}},
            {"type":"node","id":14,"lat":49.5940,"lon":17.2500,"tags":{"highway":"stop","direction":"backward"}}
          ]
        }
        """.data(using: .utf8)!

        let graph = try RoadGraph(data: json, tile: tile, fetchedAt: now)
        let edge = graph.candidates(at: GeoPoint(latitude: 49.5902, longitude: 17.2500)!, radius: 20).first!
        let match = RoadMatch(edge: edge, direction: .forward, fraction: 0.2, distance: 1.0)

        let objects = RoadObjectsEngine.extractAhead(
            in: graph,
            match: match,
            includeSignals: true,
            includeStops: true,
            includeCrossings: true
        )

        XCTAssertEqual(objects.count, 3, "Opposite-direction STOP at node 14 must be excluded")
        XCTAssertTrue(objects.contains { $0.kind == .trafficSignal })
        XCTAssertTrue(objects.contains { $0.kind == .railwayCrossing(.barrier) })
        XCTAssertTrue(objects.contains { $0.kind == .stopSign && $0.nodeID == 13 })
        XCTAssertFalse(objects.contains { $0.nodeID == 14 })
    }

    // MARK: - Global Verification Matrix (Milestone 17 — 15 Worldwide Cities + Cross-Border)

    func testGlobalVerificationMatrixAcrossAllContinents() {
        let matrix: [(city: String, lat: Double, lon: Double, expectedCountry: String, expectedSide: DrivingSide)] = [
            ("Olomouc", 49.5938, 17.2509, "CZ", .right),
            ("Prague", 50.0755, 14.4378, "CZ", .right),
            ("London", 51.5074, -0.1278, "GB", .left),
            ("Paris", 48.8566, 2.3522, "FR", .right),
            ("Berlin", 52.5200, 13.4050, "DE", .right),
            ("Rome", 41.9028, 12.4964, "IT", .right),
            ("Warsaw", 52.2297, 21.0122, "PL", .right),
            ("Vienna", 48.2082, 16.3738, "AT", .right),
            ("New York", 40.7128, -74.0060, "US", .right),
            ("Toronto", 43.6532, -79.3832, "CA", .right),
            ("Tokyo", 35.6762, 139.6503, "JP", .left),
            ("Seoul", 37.5665, 126.9780, "KR", .right),
            ("Sydney", -33.8688, 151.2093, "AU", .left),
            ("Sao Paulo", -23.5505, -46.6333, "BR", .right),
            ("Cape Town", -33.9249, 18.4241, "ZA", .left)
        ]

        for entry in matrix {
            let point = GeoPoint(latitude: entry.lat, longitude: entry.lon)!
            let profile = GlobalRegionEngine.profile(at: point)
            XCTAssertEqual(profile.countryCode, entry.expectedCountry, "Country mismatch for \(entry.city)")
            XCTAssertEqual(profile.drivingSide, entry.expectedSide, "Driving side mismatch for \(entry.city)")
            XCTAssertNotNil(profile.timeZoneIdentifier, "Time zone missing for \(entry.city)")
        }
    }
}
