import XCTest

final class NavigationSmokeTests: XCTestCase {
    @MainActor
    func testSimulationCameraControlsAndReturnToMap() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let simulation = app.buttons["openNavigationSimulation"]
        XCTAssertTrue(simulation.waitForExistence(timeout: 10))
        simulation.tap()

        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.exists)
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
}
