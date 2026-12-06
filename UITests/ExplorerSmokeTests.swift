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
        let handle = app.buttons["panelHandle"]
        if handle.waitForExistence(timeout: 3) {
            for _ in 0..<2 where (handle.value as? String) != "Expanded" {
                handle.tap()
            }
        }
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
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let location = system.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "While Using")).firstMatch
        if location.waitForExistence(timeout: 3) { location.tap() }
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

    @MainActor
    func testCzechDockLabelsAndTouchTargetsAtLargeType() {
        let app = launchNova(arguments: ["-map.appearance", "dark",
                                         "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"],
                             language: "cs", locale: "cs_CZ")
        let drive = app.buttons["openFreeDrive"]
        XCTAssertTrue(drive.waitForExistence(timeout: 10))
        XCTAssertEqual(drive.label, "Jízda bez cíle")
        let saved = app.buttons["openSavedPlaces"]
        XCTAssertEqual(saved.label, "Uložená místa")
        for control in [drive, saved, app.buttons["openRoutePlanner"], app.buttons["openSettings"]] {
            XCTAssertTrue(control.isHittable)
            XCTAssertGreaterThanOrEqual(control.frame.width, 44)
            XCTAssertGreaterThanOrEqual(control.frame.height, 44)
        }
        capture("68-v7-czech-dark-large-type")
    }

    @MainActor
    func testFloatingLayersAndSavedPlacesCaptures() {
        let app = launchNova()
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.tap()
        XCTAssertTrue(app.descendants(matching: .any)["floatingLayersPanel"].firstMatch.waitForExistence(timeout: 5))
        capture("37-floating-layers")
        app.buttons["Done"].firstMatch.tap()

        let saved = app.buttons["openSavedPlaces"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        saved.tap()
        XCTAssertTrue(app.navigationBars["Saved places"].waitForExistence(timeout: 5))
        capture("38-saved-places")
        app.buttons["Done"].firstMatch.tap()
    }

    @MainActor
    func testDarkSettingsDashboard() {
        let app = launchNova(arguments: ["-map.appearance", "dark"])
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        capture("39-dark-settings")
    }

    @MainActor
    func testV6TrafficAndDataProvidersSettings() {
        let app = launchNova()
        let settings = app.buttons["openSettings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))

        let trafficLink = app.descendants(matching: .any)["trafficSettingsLink"].firstMatch
        reveal(trafficLink, in: app)
        trafficLink.tap()
        XCTAssertTrue(app.navigationBars["Traffic"].waitForExistence(timeout: 5))
        capture("47-v6-traffic-settings")
        app.navigationBars.buttons.firstMatch.tap()

        let dataLink = app.descendants(matching: .any)["dataProvidersSettingsLink"].firstMatch
        reveal(dataLink, in: app)
        dataLink.tap()
        XCTAssertTrue(app.navigationBars["Data providers"].waitForExistence(timeout: 5))
        capture("48-v6-data-providers")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].firstMatch.tap()
    }
}
