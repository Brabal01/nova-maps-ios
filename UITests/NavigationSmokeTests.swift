import XCTest

final class NavigationSmokeTests: XCTestCase {
    @MainActor
    func testSimulationCameraControlsAndReturnToMap() {
        let app = launchNova()
        openSimulation("openNavigationSimulation", in: app)

        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.exists)
        capture("09-driving-navigation")
        let pitch = app.buttons["navigationPitch"]
        XCTAssertTrue(pitch.exists)
        pitch.tap()
        let overview = app.buttons["navigationOverview"]
        XCTAssertTrue(overview.waitForExistence(timeout: 5))
        overview.tap()
        let recentre = app.buttons["navigationRecentre"]
        XCTAssertTrue(recentre.waitForExistence(timeout: 5))
        recentre.tap()

        app.buttons["navigationOptions"].tap()
        app.buttons["Navigation settings"].tap()
        let guidance = app.descendants(matching: .any)["navigationVoiceGuidance"].firstMatch
        XCTAssertTrue(guidance.waitForExistence(timeout: 5))
        guidance.tap()
        let silent = app.buttons["navigationVoice.muted"]
        XCTAssertTrue(silent.waitForExistence(timeout: 5))
        silent.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(guidance.waitForExistence(timeout: 5))
        XCTAssertTrue(guidance.label.contains("Silent") || guidance.value as? String == "Silent")
        app.buttons["Done"].tap()
        app.buttons["endNavigation"].tap()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testWalkingSimulationOmitsMotorSpeed() {
        let app = launchNova()
        openSimulation("openWalkingSimulation", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any)["navigationSpeed"].firstMatch.exists)
        capture("10-walking-navigation")
        app.buttons["endNavigation"].tap()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFreeDriveHasMapControlsWithoutGuidedRoute() {
        let app = launchNova()
        let free = app.buttons["openFreeDrive"]
        XCTAssertTrue(free.waitForExistence(timeout: 10))
        free.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow While Using App"].firstMatch
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        XCTAssertTrue(app.staticTexts["freeDriveTitle"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.descendants(matching: .any)["navigationSpeed"].firstMatch.exists)
        XCTAssertFalse(app.buttons["navigationOverview"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["navigationInstruction"].firstMatch.exists)
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        capture("11-free-drive")
        app.buttons["navigationPitch"].tap()
        app.buttons["endNavigation"].tap()
        XCTAssertTrue(free.waitForExistence(timeout: 6))
    }

    @MainActor
    private func openSimulation(_ id: String, in app: XCUIApplication) {
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let diagnostics = app.buttons["openDiagnostics"].firstMatch
        reveal(diagnostics, in: app)
        diagnostics.tap()
        let simulation = app.buttons[id]
        XCTAssertTrue(simulation.waitForExistence(timeout: 6))
        simulation.tap()
    }
}
