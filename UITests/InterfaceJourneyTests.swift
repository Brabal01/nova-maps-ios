import XCTest

final class InterfaceJourneyTests: XCTestCase {
    @MainActor
    func testVisibleResultTapOpensDetailAndReturnsToSameBatch() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Fixture\n")

        XCTAssertTrue(waitForNoKeyboard(in: app))
        XCTAssertEqual(app.buttons["panelHandle"].value as? String, "Half height")
        let rows = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8))
        let batchCount = rows.count
        XCTAssertGreaterThan(batchCount, 0)
        rows.firstMatch.tap()

        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 5))
        XCTAssertTrue(waitForNoKeyboard(in: app))
        XCTAssertTrue(app.buttons["directionsForPlace"].waitForExistence(timeout: 5))

        app.buttons["closePlaceDetail"].tap()
        XCTAssertEqual(search.value as? String, "Fixture")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(rows.count, batchCount)
    }

    @MainActor
    func testSearchMapDetailAndFixtureRoute() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        capture("01-explorer")
        search.tap()
        XCTAssertTrue(app.buttons["cancelPlaceSearch"].waitForExistence(timeout: 5))
        XCTAssertFalse(markers(in: app).firstMatch.exists)
        capture("02-search")
        search.typeText("Restaurace\n")

        XCTAssertTrue(app.buttons["expandSearchResults"].waitForExistence(timeout: 8))
        XCTAssertTrue(waitForNoKeyboard(in: app))
        XCTAssertEqual(app.buttons["panelHandle"].value as? String, "Compact")
        let marker = markers(in: app).firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: 8))
        capture("03-search-results")
        app.buttons["expandSearchResults"].tap()
        let results = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["panelHandle"].value as? String, "Half height")
        app.buttons["panelHandle"].tap()
        app.buttons["panelHandle"].tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        capture("17-results-on-map")
        app.buttons["panelHandle"].tap()

        results.firstMatch.tap()
        let place = app.staticTexts["placeTitle"]
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        let selectedName = place.label
        XCTAssertTrue(selectedName.hasPrefix("Fixture "))
        capture("19-selected-place")
        app.buttons["panelHandle"].tap()
        capture("04-place-detail")
        app.buttons["closePlaceDetail"].tap()
        if app.buttons["compactSearchResult"].waitForExistence(timeout: 5),
           app.buttons["expandSearchResults"].exists {
            app.buttons["expandSearchResults"].tap()
        }
        XCTAssertTrue(results.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(search.value as? String, "Restaurants")
        XCTAssertEqual(app.buttons["panelHandle"].value as? String, "Half height")
        XCTAssertTrue(markers(in: app).firstMatch.waitForExistence(timeout: 5))
        app.buttons["panelHandle"].tap()
        XCTAssertEqual(app.buttons["panelHandle"].value as? String, "Expanded")
        XCTAssertEqual(results.count, 3)
        capture("18-expanded-results")

        let selectedRow = results.matching(NSPredicate(format: "label CONTAINS %@", selectedName)).firstMatch
        reveal(selectedRow, in: app)
        selectedRow.tap()
        let directions = app.buttons["directionsForPlace"]
        XCTAssertTrue(directions.waitForExistence(timeout: 5))
        directions.tap()
        let alternatives = app.buttons.matching(identifier: "routeAlternative")
        XCTAssertTrue(alternatives.firstMatch.waitForExistence(timeout: 8))
        XCTAssertEqual(alternatives.count, 2)
        // Verify route overlays are actually rendered on MKMapView (P0 regression guard).
        let liveMap = app.descendants(matching: .any)["liveMap"].firstMatch
        XCTAssertTrue(liveMap.waitForExistence(timeout: 5))
        if liveMap.value is String {
            let visible = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "visible:"), object: liveMap)
            _ = XCTWaiter.wait(for: [visible], timeout: 5)
            if let overlayStatus = liveMap.value as? String {
                XCTAssertTrue(overlayStatus.hasPrefix("visible:"), "Expected visible route overlays on map, got \(overlayStatus)")
                XCTAssertTrue(overlayStatus.contains(":missing:0"), "Expected zero missing renderers, got \(overlayStatus)")
            }
        }
        let second = alternatives.element(boundBy: 1)
        if !second.isHittable {
            let carousel = app.scrollViews["routeCarouselScroll"].firstMatch
            if carousel.exists && carousel.isHittable {
                carousel.swipeLeft()
            }
        }
        reveal(second, in: app)
        second.tap()
        capture("06-route-alternatives")
        let start = app.buttons["startGuidance"]
        if !start.isHittable { app.scrollViews["explorerPanelScroll"].firstMatch.swipeDown() }
        reveal(start, in: app)
        start.tap()
        XCTAssertTrue(app.descendants(matching: .any)["navigationSimulationBanner"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.exists)
        if liveMap.value is String {
            let navVisible = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value BEGINSWITH %@", "visible:"), object: liveMap)
            _ = XCTWaiter.wait(for: [navVisible], timeout: 5)
            if let navOverlayStatus = liveMap.value as? String {
                XCTAssertTrue(navOverlayStatus.hasPrefix("visible:"), "Expected visible active guidance route overlays, got \(navOverlayStatus)")
            }
        }
        capture("23-restaurant-to-guidance")
        endActiveNavigation(in: app)

        let steps = app.buttons["previewRouteSteps"]
        reveal(steps, in: app)
        steps.tap()
        XCTAssertTrue(app.staticTexts["Maneuvers"].waitForExistence(timeout: 5))
        capture("08-maneuver-preview")
        app.buttons["routeBack"].tap()
        let edit = app.buttons["editRouteDraft"]
        reveal(edit, in: app)
        edit.tap()
        capture("05-driving-planner")
        let add = app.buttons["routeAddStop"]
        reveal(add, in: app)
        add.tap()
        XCTAssertTrue(app.textFields["routeWaypointSearch"].waitForExistence(timeout: 5))
        capture("07-waypoint-editor")
        app.buttons["routeBack"].tap()
        app.buttons["closeRoutePlanner"].tap()
        XCTAssertTrue(place.waitForExistence(timeout: 5))
        app.buttons["closePlaceDetail"].tap()
        app.buttons["cancelPlaceSearch"].tap()
        XCTAssertFalse(marker.exists)
    }

    @MainActor
    func testAreaSearchKeepsResultsUntilExplicitRefresh() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        submit("Restaurace", in: app)
        XCTAssertTrue(app.buttons["expandSearchResults"].waitForExistence(timeout: 8))
        app.buttons["expandSearchResults"].tap()
        let rows = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8))
        let area = app.buttons["mapAreaSearch"]
        XCTAssertFalse(area.exists)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.36))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.31))
        start.press(forDuration: 0.08, thenDragTo: end)
        XCTAssertTrue(area.waitForExistence(timeout: 7))
        XCTAssertTrue(rows.firstMatch.label.contains("Fixture Bistro"))
        capture("20-search-this-area")
        area.tap()
        XCTAssertTrue(app.buttons["expandSearchResults"].waitForExistence(timeout: 8))
        app.buttons["expandSearchResults"].tap()
        let refreshed = rows.matching(NSPredicate(format: "label CONTAINS %@", "Fixture Area Bistro")).firstMatch
        XCTAssertTrue(refreshed.waitForExistence(timeout: 7))
        XCTAssertTrue(markers(in: app).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(rows.matching(NSPredicate(format: "label CONTAINS %@", "Fixture Bistro")).firstMatch.exists)
        XCTAssertFalse(area.exists)
    }

    @MainActor
    func testSearchFailureCanReturnToCompactExplorer() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        submit("fixture-error", in: app)
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout: 7))
        app.buttons["cancelPlaceSearch"].tap()
        XCTAssertTrue(app.buttons["routeMode.driving"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Try again"].exists)
        submit("fixture-empty", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["searchEmpty"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(markers(in: app).firstMatch.exists)
    }

    @MainActor
    func testDarkRestaurantSearch() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "-map.appearance", "dark"])
        submit("Restaurace", in: app)
        if app.buttons["expandSearchResults"].waitForExistence(timeout: 3) {
            app.buttons["expandSearchResults"].tap()
        }
        XCTAssertTrue(markers(in: app).firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons.matching(identifier: "searchResultRow").firstMatch.waitForExistence(timeout: 8))
        capture("22-dark-restaurant-search")
    }

    @MainActor
    func testLiveAppleRestaurantSearchWhenServiceResponds() throws {
        let app = launchNova(arguments: ["--nova-uitest-apple-search"])
        submit("Restaurace", in: app)
        if app.buttons["expandSearchResults"].waitForExistence(timeout: 8) {
            app.buttons["expandSearchResults"].tap()
        } else if app.staticTexts["placeTitle"].waitForExistence(timeout: 8) {
            // A single unambiguous result opens its detail directly.
            XCTAssertTrue(markers(in: app).firstMatch.waitForExistence(timeout: 8))
            return
        }
        let row = app.buttons.matching(identifier: "searchResultRow").firstMatch
        if !row.waitForExistence(timeout: 18) {
            if app.buttons["Try again"].exists || app.staticTexts["No places found"].exists {
                throw XCTSkip("Apple MapKit returned an empty or unavailable response in this simulator run.")
            }
            return XCTFail("Search did not reach a visible result, empty or error state.")
        }
        XCTAssertFalse(row.label.contains("Fixture"))
        XCTAssertTrue(markers(in: app).firstMatch.waitForExistence(timeout: 8))
        capture("21-live-apple-restaurant-search")
    }

    @MainActor
    private func submit(_ value: String, in app: XCUIApplication) {
        let field = app.textFields["placeSearch"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(value + "\n")
    }

    @MainActor
    private func markers(in app: XCUIApplication) -> XCUIElementQuery {
        app.descendants(matching: .any).matching(identifier: "searchPlaceMarker")
    }
}

extension XCTestCase {
    @MainActor
    func launchNova(arguments: [String] = [], language: String = "en", locale: String = "en_US") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(\(language))", "-AppleLocale", locale,
            "-navigation.roadSetup.v1", "YES",
            "-ApplePersistenceIgnoreState", "YES",
            "--nova-uitest-reset"
        ] + arguments
        app.launch()
        return app
    }

    @MainActor
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "V32-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    @discardableResult
    func waitForNoKeyboard(in app: XCUIApplication, timeout: TimeInterval = 5) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: app.keyboards.firstMatch
        )
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }

    @MainActor
    func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        let settingsScroll = app.scrollViews["settingsScroll"].firstMatch
        let carousel = app.scrollViews["routeCarouselScroll"].firstMatch
        let panel = app.scrollViews["explorerPanelScroll"].firstMatch
        let form = app.collectionViews.firstMatch
        for _ in 0..<12 {
            if element.isHittable { return }
            if !app.navigationBars["Settings"].exists && !panel.isHittable && form.exists && form.isHittable {
                form.swipeUp()
            } else if settingsScroll.exists && settingsScroll.isHittable {
                settingsScroll.swipeUp()
            } else if element.identifier == "routeAlternative" && carousel.exists && carousel.isHittable {
                carousel.swipeLeft()
            } else if panel.exists && panel.isHittable {
                panel.swipeUp()
            } else {
                app.swipeUp()
            }
        }
        XCTAssertTrue(element.isHittable, "Could not reveal \(element)")
    }

    @MainActor
    func openSettingsFromHome(in app: XCUIApplication) {
        let menu = app.buttons["openHomeMenu"]
        if menu.waitForExistence(timeout: 8) {
            menu.tap()
            let item = app.buttons["Settings"].firstMatch.exists ? app.buttons["Settings"].firstMatch
                : app.buttons["Nastavení"].firstMatch.exists ? app.buttons["Nastavení"].firstMatch
                : app.buttons["openSettings"].firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
        } else {
            let direct = app.buttons["openSettings"]
            XCTAssertTrue(direct.waitForExistence(timeout: 8))
            direct.tap()
        }
        XCTAssertTrue(app.buttons["settingsBackButton"].waitForExistence(timeout: 6))
    }

    @MainActor
    func openFreeDriveFromHome(in app: XCUIApplication) {
        let menu = app.buttons["openHomeMenu"]
        if menu.waitForExistence(timeout: 8) {
            menu.tap()
            let item = app.buttons["Free Drive"].firstMatch.exists ? app.buttons["Free Drive"].firstMatch
                : app.buttons["Jízda bez cíle"].firstMatch.exists ? app.buttons["Jízda bez cíle"].firstMatch
                : app.buttons["openFreeDrive"].firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 5))
            item.tap()
        } else {
            let direct = app.buttons["openFreeDrive"]
            XCTAssertTrue(direct.waitForExistence(timeout: 8))
            direct.tap()
        }
    }

    @MainActor
    func openRoutePlannerFromHome(in app: XCUIApplication) {
        let driveMode = app.buttons["routeMode.driving"]
        XCTAssertTrue(driveMode.waitForExistence(timeout: 10))
        driveMode.tap()
    }

    @MainActor
    func endActiveNavigation(in app: XCUIApplication) {
        let end = app.buttons["endNavigation"]
        if !end.isHittable {
            let toggle = app.buttons["navigationOptions"]
            XCTAssertTrue(toggle.waitForExistence(timeout: 5))
            toggle.tap()
        }
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        end.tap()
    }
}
