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
        capture("13-settings")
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
        capture("12-distance-measurement")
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
        capture("15-compact-explorer")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["openFreeDrive"].waitForExistence(timeout: 5))
        let search = app.textFields["placeSearch"]
        let deadline = Date().addingTimeInterval(6)
        while Date() < deadline {
            let frame = app.frame
            if frame.width > frame.height && search.frame.midY > frame.midY && search.isHittable { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        XCTAssertGreaterThan(search.frame.midY, app.frame.midY)
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        capture("16-landscape-explorer")
    }

    @MainActor
    func testDarkExplorer() {
        let app = launchNova(arguments: ["-map.appearance", "dark"])
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 10))
        capture("14-dark-explorer")
    }
}
