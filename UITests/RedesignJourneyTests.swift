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
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-recent-history"])
        for _ in 0..<2 {
            app.textFields["placeSearch"].tap()
            let keyboard = app.keyboards.firstMatch
            XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
            let scroll = app.scrollViews["explorerPanelScroll"]
            let viewport = app.descendants(matching: .any)["explorerPanelViewport"].firstMatch
            XCTAssertTrue(viewport.waitForExistence(timeout: 5))
            XCTAssertTrue(scroll.waitForExistence(timeout: 5))
            XCTAssertGreaterThan(viewport.frame.height, 80)
            // Viewport must neither extend under the keyboard nor leave a wide map gap above it.
            XCTAssertLessThanOrEqual(viewport.frame.maxY, keyboard.frame.minY + 2)
            XCTAssertLessThanOrEqual(keyboard.frame.minY - viewport.frame.maxY, 24,
                                     "Search panel must sit flush above the keyboard without a map gap")
            scroll.swipeUp()
            XCTAssertTrue(app.buttons["cancelPlaceSearch"].isHittable)
            app.buttons["cancelPlaceSearch"].tap()
            XCTAssertTrue(app.buttons["openRoutePlanner"].waitForExistence(timeout: 5))
            XCTAssertFalse(scroll.exists)
            XCTAssertFalse(viewport.exists)
        }
    }

    func testCzechDarkSearchKeyboardScrollAndSelect() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-recent-history",
                                         "-map.appearance", "dark"],
                             language: "cs", locale: "cs_CZ")
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        let scroll = app.scrollViews["explorerPanelScroll"]
        let viewport = app.descendants(matching: .any)["explorerPanelViewport"].firstMatch
        XCTAssertTrue(viewport.waitForExistence(timeout: 5))
        XCTAssertTrue(scroll.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(viewport.frame.maxY, keyboard.frame.minY + 2)
        XCTAssertLessThanOrEqual(keyboard.frame.minY - viewport.frame.maxY, 24,
                                 "Czech dark search panel must not leave a map strip above the keyboard")
        capture("70-v8-cs-dark-search-keyboard")

        let deepRow = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Fixture Observatory")).firstMatch
        for _ in 0..<5 where !deepRow.isHittable {
            scroll.swipeUp()
        }
        capture("71-v8-cs-dark-search-scrolled")
        XCTAssertTrue(deepRow.isHittable, "Scrolling must bring lower recent places into the visible hittable area")
        deepRow.tap()
        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitForNoKeyboard(in: app))
        app.buttons["closePlaceDetail"].tap()
        XCTAssertTrue(app.buttons["cancelPlaceSearch"].waitForExistence(timeout: 5))
        app.buttons["cancelPlaceSearch"].tap()
        XCTAssertTrue(app.buttons["openRoutePlanner"].waitForExistence(timeout: 5))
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
        app.buttons["closeLayersPanel"].tap()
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
            if mode == "transit" {
                let schedule = app.buttons["plannerTransitSchedule"]
                XCTAssertTrue(schedule.waitForExistence(timeout: 8))
                reveal(schedule, in: app)
                schedule.tap()
                XCTAssertTrue(app.buttons["applyTransitSchedule"].waitForExistence(timeout: 5))
                capture("69-transit-schedule")
                app.buttons["Cancel"].tap()
            }
            let start = app.buttons["startGuidance"]
            XCTAssertTrue(start.waitForExistence(timeout: 8))
            reveal(start, in: app)
            if mode != "transit" { XCTAssertTrue(picker.isHittable) }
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
