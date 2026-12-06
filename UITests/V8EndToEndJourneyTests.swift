import XCTest

/// Three uninterrupted end-to-end journeys covering cold start → driving, transit + recovery,
/// and Free Drive with the Radar Engine 3.0 layer.
@MainActor
final class V8EndToEndJourneyTests: XCTestCase {
    func testUninterruptedColdStartSearchDetailRouteDrivingAndReturn() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "-map.appearance", "dark"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        capture("72-v8-dark-home")

        search.tap()
        search.typeText("Fixture\n")
        XCTAssertTrue(waitForNoKeyboard(in: app))
        let rows = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 8))
        rows.firstMatch.tap()

        XCTAssertTrue(app.staticTexts["placeTitle"].waitForExistence(timeout: 5))
        capture("73-v8-dark-detail")
        app.buttons["directionsForPlace"].tap()

        let start = app.buttons["startGuidance"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        capture("74-v8-dark-planner")
        reveal(start, in: app)
        start.tap()

        XCTAssertTrue(app.descendants(matching: .any)["navigationInstruction"].firstMatch.waitForExistence(timeout: 10))
        capture("75-v8-dark-driving")
        endActiveNavigation(in: app)

        app.buttons["closeRoutePlanner"].tap()
        app.buttons["closePlaceDetail"].tap()
        app.buttons["cancelPlaceSearch"].tap()
        XCTAssertTrue(app.buttons["openRoutePlanner"].waitForExistence(timeout: 5))
    }

    func testUninterruptedTransitStopBoardTripAndReturn() {
        let app = launchNova(arguments: [
            "--nova-uitest-fixtures", "--nova-uitest-layer-fixtures",
            "-map.appearance", "dark", "-map.transit.layer", "NO"
        ])
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.tap()
        app.buttons["transitLayerToggle"].tap()
        app.buttons["closeLayersPanel"].tap()

        let stop = app.descendants(matching: .any)["transitStopMarker"].firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 10))
        stop.tap()
        XCTAssertTrue(app.navigationBars["Fixture Central"].waitForExistence(timeout: 6))
        let trip = app.buttons["transitDepartureTrip"].firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 8))
        trip.tap()
        XCTAssertTrue(app.navigationBars["Trip details"].waitForExistence(timeout: 6))
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 5))
    }

    func testUninterruptedFreeDriveWithRadarLayerAndDetail() {
        let app = launchNova(arguments: [
            "--nova-uitest-fixtures", "--nova-uitest-layer-fixtures", "-map.appearance", "dark"
        ])
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.tap()
        app.buttons["radarLayerToggle"].tap()
        let allow = app.alerts.buttons["Allow OpenStreetMap radar data"]
        XCTAssertTrue(allow.waitForExistence(timeout: 5))
        allow.tap()
        app.buttons["closeLayersPanel"].tap()

        let marker = app.descendants(matching: .any).matching(identifier: "radarMarker").firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: 8))
        marker.tap()
        XCTAssertTrue(app.navigationBars["TEST FIXTURE"].waitForExistence(timeout: 6))
        app.buttons["Done"].firstMatch.tap()

        let freeDrive = app.buttons["openFreeDrive"]
        XCTAssertTrue(freeDrive.waitForExistence(timeout: 6))
        freeDrive.tap()
        XCTAssertTrue(app.descendants(matching: .any)["freeDriveTitle"].firstMatch.waitForExistence(timeout: 8))
        capture("76-v8-dark-freedrive")
        endActiveNavigation(in: app)
        XCTAssertTrue(app.textFields["placeSearch"].waitForExistence(timeout: 6))
    }
}
