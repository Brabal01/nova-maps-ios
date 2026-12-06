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
            XCTAssertTrue(app.buttons["routeMode.driving"].waitForExistence(timeout: 5))
            XCTAssertTrue(waitForNoKeyboard(in: app))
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
        XCTAssertTrue(app.buttons["routeMode.driving"].waitForExistence(timeout: 5))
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

    func testTenReferenceLightSuite() {
        let app = launchNova(
            arguments: [
                "--nova-uitest-fixtures", "--nova-uitest-recent-history",
                "--nova-uitest-seed-favorites", "--nova-uitest-signs",
                "-map.appearance", "light"
            ],
            language: "cs", locale: "cs_CZ"
        )

        // Ref 01: Light Home Map
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        capture("81-ref01-home-light")

        // Ref 10: Light Search & Results (top-anchored card over live map)
        search.tap()
        search.typeText("Restaurace\n")
        XCTAssertTrue(waitForNoKeyboard(in: app))
        let rows = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8))
        capture("90-ref10-search-light")

        // Open place detail -> Route Preview (Ref 02)
        rows.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 6))
        app.buttons["directionsForPlace"].tap()
        let start = app.buttons["startGuidance"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        capture("82-ref02-route-preview-light")

        // Ref 03: Light Driving Guidance with lanes & Then
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        capture("83-ref03-driving-light")
        endActiveNavigation(in: app)

        // Ref 09: Light Walking Guidance with continuous solid blue route and directional navigation arrow
        let walkMode = app.buttons["routeMode.walking"]
        XCTAssertTrue(walkMode.waitForExistence(timeout: 8))
        walkMode.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        capture("89-ref09-walking-light")
        endActiveNavigation(in: app)
    }

    func testTenReferenceDarkSuite() {
        let app = launchNova(
            arguments: [
                "--nova-uitest-fixtures", "--nova-uitest-recent-history",
                "--nova-uitest-seed-favorites", "--nova-uitest-signs",
                "-map.appearance", "dark"
            ],
            language: "cs", locale: "cs_CZ"
        )

        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        capture("92-home-dark")

        // Layers Dark
        app.buttons["mapLayersButton"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["floatingLayersPanel"].firstMatch.waitForExistence(timeout: 5))
        capture("91-layers-dark")
        app.buttons["closeLayersPanel"].tap()

        // Ref 07: Dark Settings
        openSettingsFromHome(in: app)
        capture("87-ref07-settings-dark")
        app.buttons["settingsBackButton"].tap()

        // Ref 05: Dark Search Results
        XCTAssertTrue(search.waitForExistence(timeout: 6))
        search.tap()
        search.typeText("Restaurace\n")
        XCTAssertTrue(waitForNoKeyboard(in: app))
        let rows = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8))
        capture("85-ref05-search-dark")

        // Ref 06: Dark Place Detail
        rows.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 6))
        capture("86-ref06-place-detail-dark")

        // Route Preview -> Dark Driving Guidance (Ref 08)
        app.buttons["directionsForPlace"].tap()
        let start = app.buttons["startGuidance"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        capture("88-ref08-driving-dark")
        endActiveNavigation(in: app)

        // Ref 04: Dark Active Transit Guidance
        let transitMode = app.buttons["routeMode.transit"]
        XCTAssertTrue(transitMode.waitForExistence(timeout: 8))
        transitMode.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["transitNavigationCard"].firstMatch.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        capture("84-ref04-transit-dark")
        endActiveNavigation(in: app)
    }
}
