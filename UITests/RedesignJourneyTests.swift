import XCTest

@MainActor
final class RedesignJourneyTests: XCTestCase {
    func testRecoveryShowsStationaryStateAndRemainingDestination() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-stopped-recovery",
                                        "-map.appearance", "dark"])
        let restore = app.buttons["restoreNavigation"]
        XCTAssertTrue(restore.waitForExistence(timeout: 10))
        restore.tap()
        let review = app.buttons["recoveryContinue"]
        XCTAssertTrue(review.waitForExistence(timeout: 6))
        XCTAssertEqual(review.label, "Review stopped trip")
        XCTAssertTrue(app.staticTexts["Fixture stop"].exists)
        XCTAssertTrue(app.staticTexts["Fixture destination"].exists)
        capture("66-v7-dark-recovery-fixture")
        app.navigationBars.buttons["Close"].tap()
        XCTAssertTrue(restore.waitForExistence(timeout: 6))
    }

    func testKeyboardDoesNotCoverSearchListAndCloseRestoresDock() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        for _ in 0..<2 {
            app.textFields["placeSearch"].tap()
            let keyboard = app.keyboards.firstMatch
            XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
            let scroll = app.scrollViews["explorerPanelScroll"]
            let viewport = app.descendants(matching: .any)["explorerPanelViewport"].firstMatch
            XCTAssertTrue(viewport.waitForExistence(timeout: 5))
            XCTAssertTrue(scroll.waitForExistence(timeout: 5))
            XCTAssertGreaterThan(viewport.frame.height, 0)
            XCTAssertLessThanOrEqual(viewport.frame.maxY, keyboard.frame.minY + 1)
            scroll.swipeUp()
            XCTAssertTrue(app.buttons["cancelPlaceSearch"].isHittable)
            app.buttons["cancelPlaceSearch"].tap()
            XCTAssertTrue(app.buttons["openRoutePlanner"].waitForExistence(timeout: 5))
            XCTAssertFalse(scroll.exists)
            XCTAssertFalse(viewport.exists)
        }
    }

    func testLayersAndForegroundRoundTrip() {
        let app = launchNova()
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 8))
        layers.tap()
        let hybrid = app.buttons["mapStyle.hybrid"]
        XCTAssertTrue(hybrid.waitForExistence(timeout: 5))
        hybrid.tap()
        XCTAssertTrue(hybrid.isSelected)
        capture("41-map-layers")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(hybrid.waitForExistence(timeout: 5))
        app.buttons["mapStyle.standard"].tap()
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }

    func testTransportPickerAndActiveTravelSurfaces() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        search.tap()
        search.typeText("49.598, 17.259\n")
        app.buttons["directionsForPlace"].tap()
        for mode in ["cycling", "transit"] {
            let picker = app.buttons["routeMode." + mode]
            XCTAssertTrue(picker.waitForExistence(timeout: 8))
            picker.tap()
            let start = app.buttons["startGuidance"]
            XCTAssertTrue(start.waitForExistence(timeout: 8))
            reveal(start, in: app)
            XCTAssertTrue(picker.isHittable)
            capture(mode == "transit" ? "42-transit-planning" : "43-cycling-preview")
            start.tap()
            let surface = mode == "transit" ? "transitNavigationCard" : "navigationInstruction"
            XCTAssertTrue(app.descendants(matching: .any)[surface].firstMatch.waitForExistence(timeout: 10))
            XCTAssertFalse(app.descendants(matching: .any)["navigationSpeed"].firstMatch.exists)
            capture(mode == "transit" ? "44-transit-navigation" : "45-cycling-navigation")
            endActiveNavigation(in: app)
        }
    }

    func testStructuredDrivingGuidance() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-signs"])
        app.textFields["placeSearch"].tap()
        app.textFields["placeSearch"].typeText("49.598, 17.259\n")
        app.buttons["directionsForPlace"].tap()
        let start = app.buttons["startGuidance"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["navigationLaneGuidance"].firstMatch.waitForExistence(timeout: 10))
        capture("46-roundabout-sign-and-lanes")
        endActiveNavigation(in: app)
    }
}
