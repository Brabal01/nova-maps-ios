import XCTest

final class InterfaceJourneyTests: XCTestCase {
    @MainActor
    func testSearchMapDetailAndFixtureRoute() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        capture("01-explorer", in: app)
        search.tap()
        XCTAssertTrue(app.buttons["cancelPlaceSearch"].waitForExistence(timeout: 5))
        capture("02-search", in: app)
        search.typeText("Olomouc\n")
        let results = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(results.count, 3)
        capture("03-search-results", in: app)

        app.buttons["showSearchResultsOnMap"].tap()
        let marker = app.descendants(matching: .any).matching(identifier: "searchPlaceMarker").firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: 8))
        marker.tap()
        let place = app.staticTexts["placeTitle"]
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        XCTAssertTrue(place.label.hasPrefix("Fixture "))
        capture("04-place-detail", in: app)
        app.buttons["closePlaceDetail"].tap()
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(search.value as? String, "Olomouc")
        app.buttons["cancelPlaceSearch"].tap()
        XCTAssertFalse(marker.exists)

        app.buttons["openRoutePlanner"].tap()
        enterWaypoint("49.5903, 17.2460", id: "routeStart", in: app)
        enterWaypoint("49.5983, 17.2591", id: "routeDestination", in: app)
        capture("05-driving-planner", in: app)
        let calculate = app.buttons["calculateRoute"]
        reveal(calculate, in: app)
        calculate.tap()
        let alternatives = app.buttons.matching(identifier: "routeAlternative")
        XCTAssertTrue(alternatives.firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(alternatives.count, 2)
        let second = alternatives.element(boundBy: 1)
        reveal(second, in: app)
        second.tap()
        XCTAssertTrue(app.buttons["startGuidance"].exists)
        capture("06-route-alternatives", in: app)

        let steps = app.buttons["previewRouteSteps"]
        reveal(steps, in: app)
        steps.tap()
        XCTAssertTrue(app.staticTexts["Maneuvers"].waitForExistence(timeout: 5))
        capture("08-maneuver-preview", in: app)
        app.buttons["routeBack"].tap()
        let edit = app.buttons["editRouteDraft"]
        reveal(edit, in: app)
        edit.tap()
        let add = app.buttons["routeAddStop"]
        reveal(add, in: app)
        add.tap()
        XCTAssertTrue(app.textFields["routeWaypointSearch"].waitForExistence(timeout: 5))
        capture("07-waypoint-editor", in: app)
        app.buttons["routeBack"].tap()
        app.buttons["closeRoutePlanner"].tap()
        XCTAssertTrue(search.waitForExistence(timeout: 5))
    }

    @MainActor
    func testSearchFailureCanReturnToCompactExplorer() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("fixture-error\n")
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout: 7))
        app.buttons["cancelPlaceSearch"].tap()
        XCTAssertTrue(app.buttons["openFreeDrive"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Try again"].exists)
    }

    @MainActor
    private func enterWaypoint(_ coordinate: String, id: String, in app: XCUIApplication) {
        let button = app.buttons[id]
        reveal(button, in: app)
        button.tap()
        let input = app.textFields["routeWaypointSearch"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap()
        input.typeText(coordinate + "\n")
        XCTAssertTrue(button.waitForExistence(timeout: 5))
    }
}

extension XCTestCase {
    @MainActor
    func launchNova(arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + arguments
        app.launch()
        return app
    }

    @MainActor
    func capture(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "V31-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        let panel = app.scrollViews["explorerPanelScroll"].firstMatch
        for _ in 0..<4 {
            if element.isHittable { return }
            if panel.exists { panel.swipeUp() } else { app.swipeUp() }
        }
        XCTAssertTrue(element.isHittable, "Could not reveal \(element)")
    }
}
