import XCTest

/// Pure Release-configuration UI smoke tests.
/// Uses ZERO Debug fixtures (`--nova-uitest-fixtures`) and ZERO Debug simulation entry points,
/// validating the exact `SideStore` Release app configuration distributed to users.
final class ReleaseSmokeTests: XCTestCase {
    @MainActor
    func testReleaseLaunchCoordinateSearchAndCoreSurfaces() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        // 1. Live map visible + Explorer & coordinate search (no external network required)
        XCTAssertTrue(app.otherElements["liveMap"].waitForExistence(timeout: 12))
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 12))
        search.tap()
        search.typeText("49.5938, 17.2509\n")

        let title = app.staticTexts["placeTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Dropped pin")
        app.buttons["closePlaceDetail"].tap()
        if app.buttons["cancelPlaceSearch"].waitForExistence(timeout: 3) {
            app.buttons["cancelPlaceSearch"].tap()
        }
        XCTAssertTrue(app.otherElements["liveMap"].exists)

        // 2. Floating Map Layers
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 6))
        layers.tap()
        XCTAssertTrue(app.descendants(matching: .any)["floatingLayersPanel"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["closeLayersPanel"].tap()

        // 3. Saved Places sheet
        let saved = app.buttons["openSavedPlaces"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        saved.tap()
        XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 5))
        app.buttons["Done"].firstMatch.tap()

        // 4. Settings & Data Providers (verify no Debug simulation leaks in Release)
        let menu = app.buttons["openHomeMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 6))
        menu.tap()
        let settingsItem = app.buttons["Settings"].firstMatch
        XCTAssertTrue(settingsItem.waitForExistence(timeout: 5))
        settingsItem.tap()
        XCTAssertTrue(app.buttons["settingsBackButton"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["openNavigationSimulation"].exists)
        app.buttons["settingsBackButton"].tap()
    }

    @MainActor
    func testReleaseRoutePlannerOpensAndClosesCleanly() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let planner = app.buttons["routeMode.driving"]
        XCTAssertTrue(planner.waitForExistence(timeout: 12))
        planner.tap()

        let start = app.buttons["routeStart"]
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        start.tap()

        let field = app.textFields["routeWaypointSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText("49.5938, 17.2509\n")
        XCTAssertTrue(start.waitForExistence(timeout: 6))

        app.buttons["closeRoutePlanner"].tap()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 6))
    }
}
