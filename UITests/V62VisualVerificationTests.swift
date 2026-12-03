import XCTest

/// Efficient batched V6.2 visual & screenshot verification suite on iPhone 14 simulator.
/// Uses strictly labeled `#if DEBUG` fixtures where deterministic traffic/roundabout/lanes are exercised.
final class V62VisualVerificationTests: XCTestCase {
    @MainActor
    func testV62TrafficPreviewSolidWalkingAndETABubbles() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-traffic-preview"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 12))
        search.tap()
        search.typeText("49.598, 17.259\n")

        let directions = app.buttons["directionsForPlace"]
        XCTAssertTrue(directions.waitForExistence(timeout: 8))
        directions.tap()

        let alternatives = app.buttons.matching(identifier: "routeAlternative")
        XCTAssertTrue(alternatives.firstMatch.waitForExistence(timeout: 10))
        capture("50-v62-driving-traffic-preview-and-bubbles")

        // Switch to Walking mode and capture continuous solid cyan walking route
        let walkingMode = app.buttons["routeMode.walking"]
        if walkingMode.waitForExistence(timeout: 6) {
            walkingMode.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.8))
            capture("51-v62-solid-walking-route")
        }

        // Switch back to Driving and start navigation to capture active driving camera + traffic
        let drivingMode = app.buttons["routeMode.driving"]
        if drivingMode.waitForExistence(timeout: 6) {
            drivingMode.tap()
        }
        let start = app.buttons["startGuidance"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        capture("52-v62-active-driving-camera-traffic")
        endActiveNavigation(in: app)
    }

    @MainActor
    func testV62RoundaboutExitInsideRingAndLanesBelowInstruction() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-signs"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 12))
        search.tap()
        search.typeText("49.598, 17.259\n")

        let directions = app.buttons["directionsForPlace"]
        XCTAssertTrue(directions.waitForExistence(timeout: 8))
        directions.tap()

        let start = app.buttons["startGuidance"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        reveal(start, in: app)
        start.tap()

        let panel = app.descendants(matching: .any)["navigationInstruction"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 10))
        let hasRoundaboutExit2 = panel.label.contains("Roundabout exit 2") ||
            app.descendants(matching: .any)["roundaboutIcon.exit.2"].firstMatch.waitForExistence(timeout: 4)
        XCTAssertTrue(hasRoundaboutExit2, "Expected roundabout exit 2 icon inside navigation HUD, got label: \(panel.label)")
        capture("53-v62-roundabout-exit-in-ring-and-lanes-below")
        endActiveNavigation(in: app)
    }

    @MainActor
    func testV62TrafficSettingsAndAppleFallbackDisclosure() {
        let app = launchNova()
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 12))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 6))

        let trafficLink = app.descendants(matching: .any)["trafficSettingsLink"].firstMatch
        reveal(trafficLink, in: app)
        trafficLink.tap()
        XCTAssertTrue(app.navigationBars["Traffic"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.switches["appleTrafficFallbackToggle"].firstMatch.waitForExistence(timeout: 5))
        capture("54-v62-traffic-settings-global-and-fallback")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].firstMatch.tap()
    }
}
