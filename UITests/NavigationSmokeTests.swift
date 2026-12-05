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
        endActiveNavigation(in: app)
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
        endActiveNavigation(in: app)
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFreeDriveHasMapControlsWithoutGuidedRoute() {
        let app = launchNova()
        let free = app.buttons["openFreeDrive"]
        XCTAssertTrue(free.waitForExistence(timeout: 10))
        free.tap()
        let skipRoadSetup = app.alerts.buttons["Skip road setup"]
        if skipRoadSetup.waitForExistence(timeout: 3) { skipRoadSetup.tap() }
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
        app.buttons["navigationOptions"].tap()
        app.buttons["Parked car"].tap()
        XCTAssertTrue(app.navigationBars["Parked car"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["saveParkedCar"].exists || app.buttons["Walk to parked car"].exists)
        capture("67-v7-parked-car")
        app.navigationBars.buttons["Done"].tap()
        endActiveNavigation(in: app)
        XCTAssertTrue(free.waitForExistence(timeout: 6))
    }

    @MainActor
    func testRoadLimitOverspeedAndSignalLossInLabeledSimulation() {
        let app = launchNova(arguments: ["--ui-test-road-intelligence"])
        openSimulation("openNavigationSimulation", in: app)

        let limit = app.descendants(matching: .any)["roadSpeedLimit"].firstMatch
        let speed = app.descendants(matching: .any)["navigationSpeed"].firstMatch
        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(limit.waitForExistence(timeout: 12))
        XCTAssertEqual(limit.value as? String, "30 km/h")
        capture("28-v4-speed-limit")
        let exceeded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Speed limit exceeded"), object: speed)
        XCTAssertEqual(XCTWaiter.wait(for: [exceeded], timeout: 8), .completed)
        capture("29-v4-overspeed")
        let simulation = app.buttons["simulationControls"]
        XCTAssertTrue(simulation.waitForExistence(timeout: 5))
        simulation.tap()
        let noGPS = app.buttons["Simulate GPS loss"].firstMatch
        XCTAssertTrue(noGPS.waitForExistence(timeout: 5))
        noGPS.tap()
        XCTAssertTrue(limit.waitForNonExistence(timeout: 15))
        capture("30-v4-unavailable-road-data")
    }

    @MainActor
    func testRoadIntelligencePrivacySettingAndAttribution() {
        let app = launchNova()
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 6))
        let link = app.descendants(matching: .any)["roadIntelligenceSettings"].firstMatch
        reveal(link, in: app)
        link.tap()
        XCTAssertTrue(app.navigationBars["Road intelligence"].waitForExistence(timeout: 6))
        let toggle = app.switches["roadDataEnabled"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 6))
        let initialValue = toggle.value as? String
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", initialValue ?? ""), object: toggle)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(toggle.value as? String, initialValue)
        capture("31-v4-road-settings")
        reveal(app.descendants(matching: .any)["osmAttribution"].firstMatch, in: app)
    }

    @MainActor
    func testLabeledFreeDriveFixedCameraAndAverageSpeed() {
        let app = launchNova(arguments: ["--ui-test-free-drive-road"])
        let freeDrive = app.buttons["openFreeDrive"]
        XCTAssertTrue(freeDrive.waitForExistence(timeout: 10))
        freeDrive.tap()
        XCTAssertTrue(app.staticTexts["freeDriveTitle"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.exists)
        let camera = app.descendants(matching: .any)["roadAlertCard"].firstMatch
        XCTAssertTrue(camera.waitForExistence(timeout: 12))
        XCTAssertTrue(camera.label.localizedCaseInsensitiveContains("camera"))
        capture("32-v4-fixed-camera-free-drive")
        if app.descendants(matching: .any)["roadUpcomingLimit"].firstMatch.exists { capture("34-v4-upcoming-speed-limit") }
        let average = app.descendants(matching: .any)["roadAverageSectionHUD"].firstMatch
        XCTAssertTrue(average.waitForExistence(timeout: 15))
        XCTAssertTrue(average.label.localizedCaseInsensitiveContains("average speed"))
        capture("33-v4-average-speed-free-drive")
        let limit = app.descendants(matching: .any)["roadSpeedLimit"].firstMatch
        let changedLimit = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "30 km/h"), object: limit)
        XCTAssertEqual(XCTWaiter.wait(for: [changedLimit], timeout: 13), .completed)
        XCTAssertFalse(app.buttons["navigationOverview"].exists)
    }

    @MainActor
    func testV41NormalJunctionsAndCurrentInstructionTransition() {
        let app = launchNova(arguments: ["--ui-test-guidance-41"])
        openSimulation("openNavigationSimulation", in: app)
        let panel = app.descendants(matching: .any)["navigationInstruction"].firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 8))
        let right = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "Turn right onto"), object: panel)
        XCTAssertEqual(XCTWaiter.wait(for: [right], timeout: 7), .completed)
        capture("35-v41-right-turn")
        let left = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@ AND NOT label CONTAINS %@",
                                                                   "Turn left onto", "Turn right onto"), object: panel)
        XCTAssertEqual(XCTWaiter.wait(for: [left], timeout: 20), .completed)
        capture("36-v41-left-turn")
    }

    @MainActor
    func testDarkDrivingNavigationHUD() {
        let app = launchNova(arguments: ["-map.appearance", "dark"])
        openSimulation("openNavigationSimulation", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.waitForExistence(timeout: 10))
        let instruction = app.descendants(matching: .any)["navigationInstruction"].firstMatch
        let active = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", "simulated bend"),
                                               object: instruction)
        XCTAssertEqual(XCTWaiter.wait(for: [active], timeout: 10), .completed)
        capture("40-dark-driving-navigation")
        endActiveNavigation(in: app)
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func openSimulation(_ id: String, in app: XCUIApplication) {
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 6))
        let diagnostics = app.descendants(matching: .any)["openDiagnostics"].firstMatch
        reveal(diagnostics, in: app)
        diagnostics.tap()
        XCTAssertTrue(app.navigationBars["Diagnostics"].waitForExistence(timeout: 6))
        let simulation = app.buttons[id]
        reveal(simulation, in: app)
        simulation.tap()
    }
}
