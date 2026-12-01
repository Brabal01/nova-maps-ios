import XCTest

final class ExplorerSmokeTests: XCTestCase {
    @MainActor
    func testCoordinateSearchShowsPlaceAndCanOpenSettings() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("49.5938, 17.2509\n")
        let title = app.staticTexts["placeTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Dropped pin")

        app.buttons["openSettings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        capture("13-settings", in: app)
    }

    @MainActor
    func testMeasurementAndReturnToDetail() {
        let app = launchNova()
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("49.5938, 17.2509\n")
        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 5))
        let disclosure = app.buttons["Place information"].firstMatch
        reveal(disclosure, in: app)
        disclosure.tap()
        let measure = app.buttons["startMeasurement"]
        reveal(measure, in: app)
        measure.tap()
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.30, dy: 0.42)).tap()
        XCTAssertTrue(app.staticTexts["measurementDistance"].waitForExistence(timeout: 6))
        capture("12-distance-measurement", in: app)
        app.buttons["endMeasurement"].tap()
        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCompactExplorerAtCurrentSize() {
        let app = launchNova()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["openRoutePlanner"].isHittable)
        XCTAssertTrue(app.buttons["openFreeDrive"].isHittable)
        XCTAssertFalse(app.buttons["placeCategory.restaurants"].exists)
        capture("15-compact-explorer", in: app)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["openFreeDrive"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.textFields["placeSearch"].isHittable)
        capture("16-landscape-explorer", in: app)
    }

    @MainActor
    func testDarkExplorer() {
        let app = launchNova(arguments: ["-map.appearance", "dark"])
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 10))
        capture("14-dark-explorer", in: app)
    }
}
