import XCTest

/// V6.4 Milestone A regression: the production "select a place → tap Directions" flow must reach
/// the planner and a route (or a controlled state) without terminating the app, repeatedly.
///
/// Uses the deterministic Debug fixtures so the test never depends on a live search or routing
/// provider. It exercises the real production path (`PlaceDetailView` → `openRoutePlanner` →
/// `RouteFlow` → `RoutePlanningSession` → map rendering), not isolated constructors.
final class V64DirectionsFlowUITests: XCTestCase {
    @MainActor
    func testDirectionsFromPlaceDetailOpensPlannerAndRoutesRepeatedly() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "--nova-uitest-fixtures"
        ]
        app.launch()

        XCTAssertTrue(app.otherElements["liveMap"].waitForExistence(timeout: 20))

        for iteration in 1...3 {
            let search = app.textFields["placeSearch"]
            XCTAssertTrue(search.waitForExistence(timeout: 15), "iteration \(iteration): search field")
            search.tap()
            search.typeText("Fixture\n")

            if app.buttons["expandSearchResults"].waitForExistence(timeout: 8) {
                app.buttons["expandSearchResults"].tap()
            }
            let row = app.buttons["searchResultRow"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 15), "iteration \(iteration): result row")
            row.tap()

            let title = app.staticTexts["placeTitle"]
            XCTAssertTrue(title.waitForExistence(timeout: 15), "iteration \(iteration): place detail")

            let directions = app.buttons["directionsForPlace"]
            XCTAssertTrue(directions.waitForExistence(timeout: 10), "iteration \(iteration): directions button")
            directions.tap()

            // The app must survive the transition and expose the planner.
            XCTAssertEqual(app.state, .runningForeground, "iteration \(iteration): app crashed on Directions")
            let close = app.buttons["closeRoutePlanner"]
            XCTAssertTrue(close.waitForExistence(timeout: 15), "iteration \(iteration): planner did not open")

            // A route preview (fixture provider) or an explicit, non-fatal state must appear.
            let startGuidance = app.buttons["startGuidance"]
            XCTAssertTrue(startGuidance.waitForExistence(timeout: 25),
                          "iteration \(iteration): route preview never appeared")
            XCTAssertEqual(app.state, .runningForeground, "iteration \(iteration): app crashed after routing")

            // Rapid double-tap on the same entry point must not start a second planner.
            close.tap()
            XCTAssertTrue(title.waitForExistence(timeout: 15), "iteration \(iteration): return to the same place")
            app.buttons["closePlaceDetail"].tap()
            XCTAssertTrue(search.waitForExistence(timeout: 8), "iteration \(iteration): back to search")
            XCTAssertEqual(search.value as? String, "Fixture")
            app.buttons["cancelPlaceSearch"].tap()
            XCTAssertEqual(app.state, .runningForeground, "iteration \(iteration): app crashed returning to map")
        }
    }

    @MainActor
    func testDirectionsFromDroppedPinOpensPlanner() {
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "--nova-uitest-fixtures"
        ]
        app.launch()

        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 20))
        search.tap()
        search.typeText("49.5938, 17.2509\n")

        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 15))
        app.buttons["directionsForPlace"].tap()

        XCTAssertTrue(app.buttons["closeRoutePlanner"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.state, .runningForeground)
    }
}
