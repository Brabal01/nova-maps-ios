import XCTest
@testable import NovaMaps

final class LiveNavigationAccuracyTests: XCTestCase {
    // Public test endpoints only. Route shape and step text are evaluated in memory.
    @MainActor
    func testLiveAppleGuidanceInOlomouc() async throws {
        guard ProcessInfo.processInfo.environment["NOVA_LIVE_ROUTING"] == "1" else {
            throw XCTSkip("NOVA_LIVE_ROUTES not requested")
        }
        let sites: [(String, (Double, Double), (Double, Double), NavigationManeuver.Kind?, (Double, Double)?)] = [
            ("right", (49.58197, 17.2470), (49.57995, 17.25075), .right, nil),
            ("left at Schweitzerova", (49.58164, 17.24857), (49.58234, 17.24942), .left, (49.58153, 17.24931)),
            ("straight at Schweitzerova", (49.58164, 17.24857), (49.58118, 17.25090), .straight, (49.58150, 17.24935)),
            ("signal at Schweitzerova", (49.58105, 17.24925), (49.58234, 17.24942), nil, (49.58155, 17.24933)),
            ("Wittgensteinova roundabout", (49.58845, 17.26210), (49.58875, 17.26152), .roundabout, (49.58854, 17.26175)),
            ("Wittgensteinova alternate approach", (49.58832, 17.26127), (49.588405, 17.2621), .roundabout, (49.58854, 17.26175)),
            ("fork area", (49.58155, 17.25340), (49.5887, 17.2638), .fork, nil),
            ("successive streets", (49.59283, 17.24745), (49.59484, 17.25270), nil, nil),
            ("Slavonin exit area", (49.5535, 17.2092), (49.5704, 17.2244), .exit, nil)
        ]
        let provider = AppleRoutingProvider()
        var received = 0
        for (name, start, end, expected, landmark) in sites {
            let request = LegRequest(start: GeoPoint(latitude: start.0, longitude: start.1)!,
                                     end: GeoPoint(latitude: end.0, longitude: end.1)!, mode: .driving,
                                     preferences: RoutePreferences(), schedule: .now, wantsAlternatives: false)
            do {
                let options = try await withThrowingTaskGroup(of: [LegOption].self) { group in
                    group.addTask { try await provider.options(for: request) }
                    group.addTask {
                        try await Task.sleep(for: .seconds(14))
                        throw RoutingIssue.unavailable
                    }
                    defer { group.cancelAll() }
                    return try await group.next() ?? []
                }
                guard let option = options.first else { print("NOVA_LIVE_ROUTES \(name) no route"); continue }
                received += 1
                let route = RouteAlternative(legs: [.init(index: 0, option: option, departure: .now, arrival: .now)])
                let index = try XCTUnwrap(RouteGeometryIndex(route))
                let maneuvers = try XCTUnwrap(index.legs.first?.maneuvers)
                let visibleSteps = option.steps.filter(\.hasInstruction).count
                XCTAssertEqual(index.legs.first?.route.option.geometry, option.geometry)
                XCTAssertFalse(maneuvers.isEmpty, "\(name) must anchor at least one provider step")
                XCTAssertEqual(maneuvers.map(\.offset), maneuvers.map(\.offset).sorted())
                for cue in maneuvers {
                    XCTAssertEqual(cue.step.source, .appleDirections)
                    XCTAssertTrue((0...index.length).contains(cue.offset))
                    XCTAssertEqual(cue.instruction, option.steps[cue.stepIndex].instruction)
                    XCTAssertEqual(cue.voiceInstruction, cue.confidence == .conflict ? nil : cue.instruction)
                }
                let matchesIntent = expected.map { kind in maneuvers.contains { $0.kind == kind } }
                let conflictCount = maneuvers.filter { $0.confidence == .conflict }.count
                let kinds = Set(maneuvers.map { $0.kind.rawValue }).sorted().joined(separator: ",")
                let publicPoint = landmark.flatMap { GeoPoint(latitude: $0.0, longitude: $0.1) }
                let crossed = publicPoint.map { point in
                    index.segments.contains { NavigationMath.project(point, from: $0.a, to: $0.b).distance <= 20 }
                }
                let explicitCircle = option.steps.contains { step in
                    let text = step.instruction.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                    return text.contains("roundabout") || text.contains("kruhov")
                }
                let audit = turnAnchorAgreement(maneuvers, index: index)
                let iconKinds = Set(maneuvers.map { $0.kind.symbol }).sorted().joined(separator: ",")
                print("NOVA_LIVE_ROUTES \(name) provider_steps=\(visibleSteps) anchored=\(maneuvers.count) conflicts=\(conflictCount) kinds=\(kinds) symbols=\(iconKinds) expected_kind=\(matchesIntent.map(String.init) ?? "n/a") near_public_landmark=\(crossed.map(String.init) ?? "n/a") provider_circle=\(explicitCircle) left_right_start_end=\(audit.start)/\(audit.end)/\(audit.total)")
            } catch let error as RoutingIssue {
                print("NOVA_LIVE_ROUTES \(name) unavailable=\(error)")
                if error == .throttled { break }
            }
        }
        print("NOVA_LIVE_ROUTES total_requested=\(sites.count) responses=\(received)")
        if received == 0 { throw XCTSkip("MapKit directions unavailable from this simulator") }
    }

    private func turnAnchorAgreement(_ maneuvers: [NavigationManeuver], index: RouteGeometryIndex)
        -> (start: Int, end: Int, total: Int) {
        var result = (start: 0, end: 0, total: 0)
        for cue in maneuvers {
            let instructions = cue.instruction.lowercased()
            let sign: Double
            if instructions.hasPrefix("turn left") { sign = -1 }
            else if instructions.hasPrefix("turn right") { sign = 1 }
            else { continue }
            result.total += 1
            if agrees(index, offset: cue.offset, sign: sign) { result.start += 1 }
            let distance = zip(cue.step.geometry, cue.step.geometry.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
            if agrees(index, offset: cue.offset + distance, sign: sign) { result.end += 1 }
        }
        return result
    }

    private func agrees(_ index: RouteGeometryIndex, offset: Double, sign: Double) -> Bool {
        guard offset >= 15, offset + 15 <= index.length, let before = index.position(at: offset - 15),
              let nearBefore = index.position(at: offset - 3), let nearAfter = index.position(at: offset + 3),
              let after = index.position(at: offset + 15) else { return false }
        let angle = NavigationMath.delta(NavigationMath.bearing(before, nearBefore), NavigationMath.bearing(nearAfter, after))
        return (22...145).contains(angle * sign)
    }
}
