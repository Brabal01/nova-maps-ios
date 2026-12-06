import XCTest

final class RoutePlannerSmokeTests: XCTestCase {
    @MainActor
    func testWaypointEditorAndReturnToExplorer() {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let planner = app.buttons["routeMode.driving"]
        XCTAssertTrue(planner.waitForExistence(timeout: 10))
        planner.tap()

        let start = app.buttons["routeStart"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertTrue(start.label.contains("Current location"))
        start.tap()

        let field = app.textFields["routeWaypointSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("49.5938, 17.2509\n")
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertTrue(start.label.contains("49.593800"))

        let library = app.buttons["openRouteLibrary"]
        library.tap()
        XCTAssertTrue(app.switches["Keep route history"].waitForExistence(timeout: 5))
        app.buttons["routeBack"].tap()
        app.buttons["closeRoutePlanner"].tap()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }
}
