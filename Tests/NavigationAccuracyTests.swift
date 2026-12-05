import XCTest
@testable import NovaMaps

final class NavigationAccuracyTests: XCTestCase {
    func testOrdinaryRightAndLeftStayDistinctFromRoundabouts() throws {
        let right = try cue("Odbočte doprava na ulici U Kruhového objezdu", points: [point(-85, 0), point(0, 0), point(0, -85)])
        XCTAssertEqual(right.kind, .right)
        XCTAssertEqual(right.kind.symbol, "arrow.turn.up.right")
        XCTAssertEqual(right.voiceInstruction, right.instruction)
        let left = try cue("Turn left", points: [point(-85, 0), point(0, 0), point(0, 85)])
        XCTAssertEqual(left.kind, .left)
        XCTAssertNotEqual(left.kind.symbol, NavigationManeuver.Kind.roundabout.symbol)
    }

    func testRoundaboutTextNeedsCorroborationAndKeepsExitNumber() throws {
        let turn = [point(-85, 0), point(0, 0), point(0, -85)]
        // V6.2 Milestone 8: A reliably identified roundabout instruction must NEVER degrade to a generic
        // `.unknown` arrow even on a short 1st-exit turn without a >= 105° circular arc.
        let uncorroborated = try cue("At the roundabout, take the second exit", points: turn)
        XCTAssertEqual(uncorroborated.kind, .roundabout)
        XCTAssertEqual(uncorroborated.confidence, .providerOnly)
        XCTAssertEqual(uncorroborated.exitNumber, 2)
        XCTAssertEqual(uncorroborated.roundabout?.confidence, .textOnly)

        let circle = [point(-85, 0), point(0, 0), point(12, 0), point(21, 6), point(25, 16), point(21, 25), point(11, 31)]
        let valid = try cue("Na kruhovém objezdu použijte 2. výjezd", points: circle)
        XCTAssertEqual(valid.kind, .roundabout)
        XCTAssertEqual(valid.exitNumber, 2)
        XCTAssertEqual(valid.presentationInstruction(locale: Locale(identifier: "cs_CZ")),
                       "Použijte na kruhovém objezdu druhý výjezd.")
        XCTAssertEqual(try cue("Na kruhovém objezdu vyjeďte druhým výjezdem", points: circle).exitNumber, 2)
        XCTAssertNil(try cue("At the roundabout, take the 2.5 exit", points: circle).exitNumber)
        let unknown = try cue("Continue along River Road", points: circle)
        XCTAssertEqual(unknown.kind, .unknown)
        XCTAssertNil(unknown.exitNumber)
    }

    func testCzechRoundaboutOrdinalDropsOnlyTheRedundantDecimalZero() throws {
        let circle = [point(-85, 0), point(0, 0), point(12, 0), point(21, 6), point(25, 16), point(21, 25), point(11, 31)]
        let original = "Na kruhovém objezdu použijte 2.0. výjezd"
        let maneuver = try cue(original, points: circle)
        XCTAssertEqual(maneuver.instruction, original)
        XCTAssertEqual(maneuver.exitNumber, 2)
        XCTAssertEqual(maneuver.step.presentationInstruction, "Na kruhovém objezdu použijte 2. výjezd")
        XCTAssertEqual(maneuver.presentationInstruction(locale: Locale(identifier: "cs_CZ")),
                       "Použijte na kruhovém objezdu druhý výjezd.")
        XCTAssertEqual(maneuver.voiceInstruction, maneuver.presentationInstruction)
        let otherInstructions = [
            "Na kruhovém objezdu použijte 2.5. výjezd",
            "Turn right onto Route 2.0",
            "Odbočte doprava na ulici 2.0. výjezd"
        ]
        for instruction in otherInstructions {
            XCTAssertEqual(NavigationValueFormatter.instruction(instruction), instruction)
        }
    }

    func testSharpTurnStraightAndOpposedText() throws {
        let sharp = try cue("Sharp", points: [point(-100, 0), point(0, 0), point(-60, -65)])
        XCTAssertEqual(sharp.kind, .unknown)
        let explicit = try cue("Turn sharply right", points: [point(-100, 0), point(0, 0), point(-60, -65)])
        XCTAssertEqual(explicit.kind, .sharpRight)
        let wrong = try cue("Turn left", points: [point(-100, 0), point(0, 0), point(0, -100)])
        XCTAssertNil(wrong.voiceInstruction)
        XCTAssertEqual(wrong.confidence, .conflict)
        let straight = try cue("Pokračujte rovně", points: [point(-100, 0), point(0, 0), point(100, 0)])
        XCTAssertEqual(straight.kind, .straight)
    }

    func testStepStartsAfterBlankProviderLegAndSharedGeometryStaysIntact() throws {
        let a = point(-100, 0), b = point(0, 0), c = point(0, -110)
        let steps = [step("", [a, b]), step("Turn right", [b, c])]
        let selected = route([a, b, c], steps)
        let index = try XCTUnwrap(RouteGeometryIndex(selected))
        let maneuver = try XCTUnwrap(index.legs.first?.maneuvers.first)
        XCTAssertEqual(maneuver.stepIndex, 1)
        XCTAssertEqual(maneuver.routeID, selected.id)
        XCTAssertEqual(maneuver.offset, 100, accuracy: 3)
        XCTAssertEqual(maneuver.location.distance(to: b), 0, accuracy: 1)
        XCTAssertEqual(index.legs.first?.route.option.geometry, [a, b, c])
    }

    func testProviderInstructionAtEndOfStepDoesNotFireAtItsStart() throws {
        let origin = point(-105, 0), junction = point(0, 0), end = point(0, -85)
        let steps = [step("Turn right", [origin, junction]), step("", [junction, end])]
        let index = try XCTUnwrap(RouteGeometryIndex(route([origin, junction, end], steps)))
        let cue = try XCTUnwrap(index.legs.first?.maneuvers.first)
        XCTAssertEqual(cue.kind, .right)
        XCTAssertEqual(cue.location.distance(to: junction), 0, accuracy: 1)
        XCTAssertEqual(cue.offset, 105, accuracy: 3)
        XCTAssertEqual(cue.stepStartOffset, 0)
        XCTAssertEqual(cue.voiceInstruction, "Turn right")
    }

    func testAmbiguousRepeatedTurnUsesEvidenceFromOtherStepsOnSameLeg() throws {
        let a = point(-120, 0), b = point(-55, 0), c = point(-55, -65), d = point(-120, -65)
        let steps = [step("Turn right", [a, b]), step("Turn right onto a different road", [b, c]), step("", [c, d])]
        let index = try XCTUnwrap(RouteGeometryIndex(route([a, b, c, d], steps)))
        let cues = try XCTUnwrap(index.legs.first?.maneuvers)
        XCTAssertEqual(cues.count, 2)
        XCTAssertEqual(cues.map(\.kind), [.right, .right])
        XCTAssertEqual(cues[0].location.distance(to: b), 0, accuracy: 1)
        XCTAssertEqual(cues[1].location.distance(to: c), 0, accuracy: 1)
    }

    func testShortConsecutiveManeuversAndUnreliableFixSuppressSpeech() throws {
        let a = point(-100, 0), b = point(0, 0), c = point(0, -22), d = point(100, -22)
        let selected = route([a, b, c, d], [step("", [a, b]), step("Turn right", [b, c]), step("Turn left", [c, d])])
        let index = try XCTUnwrap(RouteGeometryIndex(selected))
        var tracker = NavigationTracker(mode: .driving, index: index, targets: [.coordinate(d)])
        let epoch = Date(timeIntervalSince1970: 12_000)
        func fix(_ p: GeoPoint, seconds: Int, speed: Double, accuracy: Double = 3) -> NavigationProgress? {
            let time = epoch.addingTimeInterval(Double(seconds))
            return tracker.receive(.init(point: p, time: time, accuracy: accuracy, speed: speed, speedAccuracy: 1,
                                         course: nil, courseAccuracy: nil, compass: nil, simulated: false), now: time)?.progress
        }
        let approach = try XCTUnwrap(fix(point(-5, 0), seconds: 0, speed: 5))
        XCTAssertEqual(approach.current?.kind, .right)
        XCTAssertEqual(approach.following?.kind, .left)
        let stopped = try XCTUnwrap(fix(point(-4, 0), seconds: 1, speed: 0))
        XCTAssertEqual(stopped.current?.kind, .right)
        _ = fix(point(0, -8), seconds: 2, speed: 5)
        let departed = try XCTUnwrap(fix(point(0, -14), seconds: 3, speed: 5))
        XCTAssertEqual(departed.current?.kind, .left)
        let unreliable = try XCTUnwrap(fix(point(0, -20), seconds: 4, speed: 5, accuracy: 36))
        XCTAssertFalse(unreliable.reliable)
        var voice = NavigationCuePolicy()
        XCTAssertNil(voice.cue(route: selected.id, progress: unreliable, speed: 5, walking: false, mode: .full))
        XCTAssertNil(voice.cue(route: UUID(), progress: departed, speed: 5, walking: false, mode: .full))
    }

    func testDistanceSpeedTimeAndInvalidValuesInBothLocales() {
        let czech = Locale(identifier: "cs_CZ"), english = Locale(identifier: "en_US")
        XCTAssertTrue(NavigationValueFormatter.distance(348.728, units: .metric, locale: czech).contains("350"))
        XCTAssertTrue(NavigationValueFormatter.distance(1_283.739, units: .metric, locale: czech).contains("1,3"))
        XCTAssertTrue(NavigationValueFormatter.distance(1_283.739, units: .metric, locale: english).contains("1.3"))
        XCTAssertFalse(NavigationValueFormatter.distance(28_510, units: .metric, locale: english).contains("."))
        XCTAssertEqual(NavigationValueFormatter.speed(48.738 / 3.6, metric: true, locale: czech).amount, "49")
        XCTAssertTrue(NavigationValueFormatter.duration(14.837 * 60, locale: english).contains("15"))
        XCTAssertTrue(NavigationValueFormatter.duration(14.837 * 60, locale: czech).contains("15"))
        for invalid in [Double.nan, .infinity, -1] {
            XCTAssertEqual(NavigationValueFormatter.distance(invalid, units: .system, locale: czech), "–")
            XCTAssertEqual(NavigationValueFormatter.speed(invalid, metric: false, locale: english).amount, "–")
            XCTAssertEqual(NavigationValueFormatter.duration(invalid, locale: czech), "–")
        }
    }

    @MainActor
    func testDiagnosticsStartsOffAndExportsTechnicalEventsOnly() throws {
        let log = NavigationEventLog()
        log.note(state: .navigating, progress: nil, accuracy: 7)
        XCTAssertTrue(log.entries.isEmpty)
        log.enabled = true
        log.note(state: .navigating, progress: nil, accuracy: 7)
        log.note(state: .navigating, progress: nil, accuracy: 8)
        XCTAssertEqual(log.entries.count, 1)
        let json = String(decoding: try log.export(), as: UTF8.self)
        XCTAssertTrue(json.contains("high"))
        XCTAssertFalse(json.contains("latitude"))
        log.enabled = false
        XCTAssertTrue(log.entries.isEmpty)
    }

    private func cue(_ text: String, points: [GeoPoint]) throws -> NavigationManeuver {
        let step = step(text, Array(points.dropFirst()))
        let index = try XCTUnwrap(RouteGeometryIndex(route(points, [step])))
        return try XCTUnwrap(index.legs.first?.maneuvers.first)
    }

    private func point(_ x: Double, _ y: Double) -> GeoPoint {
        GeoPoint(latitude: y / 111_195, longitude: x / 111_195)!
    }

    private func step(_ text: String, _ points: [GeoPoint]) -> RouteManeuver {
        let length = zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
        return .init(instruction: text, notice: nil, distance: length, geometry: points, source: .appleDirections)
    }

    private func route(_ points: [GeoPoint], _ steps: [RouteManeuver]) -> RouteAlternative {
        let option = LegOption(name: "", distance: 300, duration: 80, geometry: points, steps: steps,
                               notices: [], tolls: .unavailable, highways: .unavailable)
        return RouteAlternative(legs: [.init(index: 0, option: option, departure: .now, arrival: .now)])
    }
}
