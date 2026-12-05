import XCTest

/// Production-path regression for the reported V6.8 defect: after swiping to a future maneuver
/// and pinch-zooming out, releasing the gesture must not restore the automatic preview scale.
final class V68ManeuverPreviewUITests: XCTestCase {
    @MainActor
    func testManualZoomOutSurvivesGestureCompletionAndRecenterKeepsSelection() {
        let app = launchNova(arguments: ["--ui-test-preview-68"])
        openSimulation(in: app)
        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch
            .waitForExistence(timeout: 10))

        let instruction = app.descendants(matching: .any)["navigationInstruction"].firstMatch
        let banner = app.descendants(matching: .any)["maneuverPreviewBanner"].firstMatch
        XCTAssertTrue(instruction.waitForExistence(timeout: 8))
        let first = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "Preview Alpha"),
                                              object: instruction)
        XCTAssertEqual(XCTWaiter.wait(for: [first], timeout: 8), .completed)

        instruction.swipeLeft()
        XCTAssertTrue(banner.waitForExistence(timeout: 5))
        waitForValuePrefix("auto", banner: banner)
        RunLoop.current.run(until: Date().addingTimeInterval(1.4))
        let originalInstruction = instruction.label
        let autoSpan = span(of: banner)
        XCTAssertGreaterThan(autoSpan, 0, "The map must report a visible span")

        var map = app.maps.firstMatch
        if !map.waitForExistence(timeout: 2) {
            map = app.otherElements["liveMap"].firstMatch
        }
        XCTAssertTrue(map.waitForExistence(timeout: 5), "The navigation map must be hittable")

        map.pinch(withScale: 0.35, velocity: -1)
        waitForValuePrefix("manual", banner: banner)
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        let zoomedOutSpan = span(of: banner)
        XCTAssertGreaterThan(zoomedOutSpan, autoSpan * 1.15,
                             "Pinch zoom-out must actually widen the visible map")

        // Releasing the gesture must keep the manual camera. This is the exact reported defect.
        RunLoop.current.run(until: Date().addingTimeInterval(1.2))
        XCTAssertTrue(value(of: banner).hasPrefix("manual"),
                      "Gesture completion must not return to automatic preview framing")
        let settledSpan = span(of: banner)
        XCTAssertEqual(settledSpan, zoomedOutSpan, accuracy: max(50, zoomedOutSpan * 0.12))

        // A pan continues manual ownership and does not drop the selected maneuver.
        let start = map.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.55))
        let end = map.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.45))
        start.press(forDuration: 0.1, thenDragTo: end)
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        XCTAssertTrue(value(of: banner).hasPrefix("manual"))
        XCTAssertEqual(instruction.label, originalInstruction,
                       "Manual pan must preserve the selected preview instruction")

        // Explicit recenter restores automatic framing but stays in preview.
        let recenter = app.buttons["previewRecenter"]
        XCTAssertTrue(recenter.waitForExistence(timeout: 5))
        recenter.tap()
        waitForValuePrefix("auto", banner: banner)
        XCTAssertTrue(banner.exists)
        XCTAssertEqual(instruction.label, originalInstruction,
                       "Recenter must not exit maneuver preview or change the selected maneuver")
        capture("57-v68-preview-recenter")

        // A new selection ends manual ownership and applies the new target immediately.
        let previousCount = banner.label
        instruction.swipeLeft()
        let updated = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label != %@", previousCount), object: banner
        )
        XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 2.0), .completed,
                       "The instruction header must update without waiting for external data")
        waitForValuePrefix("auto", banner: banner)
        capture("58-v68-preview-next-step")

        endActiveNavigation(in: app)
    }

    @MainActor
    private func openSimulation(in app: XCUIApplication) {
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 6))
        let diagnostics = app.descendants(matching: .any)["openDiagnostics"].firstMatch
        reveal(diagnostics, in: app)
        diagnostics.tap()
        XCTAssertTrue(app.navigationBars["Diagnostics"].waitForExistence(timeout: 6))
        let simulation = app.buttons["openNavigationSimulation"]
        reveal(simulation, in: app)
        simulation.tap()
    }

    @MainActor
    private func waitForValuePrefix(_ prefix: String, banner: XCUIElement,
                                    timeout: TimeInterval = 5) {
        let predicate = NSPredicate(format: "value BEGINSWITH %@", prefix)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: banner)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed,
                       "Expected preview camera value to begin with \(prefix), got \(value(of: banner))")
    }

    private func value(of banner: XCUIElement) -> String {
        guard banner.exists else { return "missing" }
        return (banner.value as? String) ?? ""
    }

    private func span(of banner: XCUIElement) -> Double {
        let raw = value(of: banner)
        guard let range = raw.range(of: "span=") else { return 0 }
        return Double(raw[range.upperBound...]) ?? 0
    }
}
