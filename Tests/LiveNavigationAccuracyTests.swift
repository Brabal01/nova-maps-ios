import XCTest
@testable import NovaMaps

final class LiveNavigationAccuracyTests: XCTestCase {
    // Public test endpoints only. Route shape and step text are evaluated in memory.
    @MainActor
    func testLiveAppleGuidanceInOlomouc() async throws {
        guard ProcessInfo.processInfo.environment["NOVA_LIVE_ROUTING"] == "1" else {
            throw XCTSkip("NOVA_LIVE_ROUTES not requested")
        }
        let sites: [(String, (Double, Double), (Double, Double), NavigationManeuver.Kind?)] = [
            ("right", (49.58197, 17.2470), (49.57995, 17.25075), .right),
            ("left", (49.58123, 17.25025), (49.5823, 17.2454), .left),
            ("straight", (49.5830, 17.2429), (49.5811, 17.25165), .straight),
            ("signal area", (49.58435, 17.24697), (49.57894, 17.2469), nil),
            ("roundabout area", (49.58805, 17.26285), (49.58930, 17.26052), .roundabout),
            ("fork area", (49.58155, 17.25340), (49.5887, 17.2638), .fork),
            ("successive streets", (49.59283, 17.24745), (49.59484, 17.25270), nil),
            ("Slavonin exit area", (49.5535, 17.2092), (49.5704, 17.2244), .exit)
        ]
        let provider = AppleRoutingProvider()
        var received = 0
        for (name, start, end, expected) in sites {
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
                print("NOVA_LIVE_ROUTES \(name) provider_steps=\(visibleSteps) anchored=\(maneuvers.count) conflicts=\(conflictCount) kinds=\(kinds) expected_kind=\(matchesIntent.map(String.init) ?? "n/a")")
            } catch let error as RoutingIssue {
                print("NOVA_LIVE_ROUTES \(name) unavailable=\(error)")
                if error == .throttled { break }
            }
        }
        print("NOVA_LIVE_ROUTES total_requested=\(sites.count) responses=\(received)")
        if received == 0 { throw XCTSkip("MapKit directions unavailable from this simulator") }
    }
}
