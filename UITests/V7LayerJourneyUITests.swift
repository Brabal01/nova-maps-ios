import XCTest

@MainActor
final class V7LayerJourneyUITests: XCTestCase {
    func testRadarMarkersAreVisibleAndSelectableWithoutGuidance() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures", "--nova-uitest-layer-fixtures"])
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.tap()
        app.buttons["radarLayerToggle"].tap()
        let allow = app.alerts.buttons["Allow OpenStreetMap radar data"]
        XCTAssertTrue(allow.waitForExistence(timeout: 5))
        allow.tap()
        app.buttons["Done"].firstMatch.tap()

        let markers = app.descendants(matching: .any).matching(identifier: "radarMarker")
        let device = markers.matching(NSPredicate(format: "label == %@", "Speed camera")).firstMatch
        let first = device.waitForExistence(timeout: 5) ? device : markers.firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertFalse(app.descendants(matching: .any)["navigationInstruction"].firstMatch.exists)
        capture("61-v7-radar-map-fixture")
        first.tap()
        XCTAssertTrue(app.navigationBars["TEST FIXTURE"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["Mapped speed limit"].exists)
        capture("62-v7-radar-detail-fixture")
    }

    func testTransitStopDepartureAndTripUseProductionPresentation() {
        let app = launchNova(arguments: [
            "--nova-uitest-fixtures", "--nova-uitest-layer-fixtures", "-map.transit.layer", "NO"
        ])
        let layers = app.buttons["mapLayersButton"]
        XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.tap()
        app.buttons["transitLayerToggle"].tap()
        app.buttons["Done"].firstMatch.tap()

        let stop = app.descendants(matching: .any)["transitStopMarker"].firstMatch
        XCTAssertTrue(stop.waitForExistence(timeout: 10))
        XCTAssertTrue(stop.label.contains("Fixture Central"))
        capture("63-v7-transit-map-fixture")
        stop.tap()
        XCTAssertTrue(app.navigationBars["Fixture Central"].waitForExistence(timeout: 6))
        let trip = app.buttons["transitDepartureTrip"].firstMatch
        XCTAssertTrue(trip.waitForExistence(timeout: 8))
        XCTAssertTrue(trip.label.contains("Fixture Terminus"))
        let favorite = app.buttons["favoriteTransitStop"]
        XCTAssertTrue(favorite.exists)
        if favorite.label == "Remove favorite stop" { favorite.tap() }
        XCTAssertEqual(favorite.label, "Save favorite stop")
        favorite.tap()
        XCTAssertEqual(favorite.label, "Remove favorite stop")
        capture("64-v7-transit-departure-board-fixture")
        trip.tap()
        XCTAssertTrue(app.navigationBars["Trip details"].waitForExistence(timeout: 6))
        let terminal = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Fixture Terminus")
        ).firstMatch
        XCTAssertTrue(terminal.waitForExistence(timeout: 8))
        capture("65-v7-transit-trip-detail-fixture")
    }
}
