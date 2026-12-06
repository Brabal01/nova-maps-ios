import XCTest

final class V66CategorySearchUITests: XCTestCase {
    @MainActor
    func testRestaurantsFromMainSearchPanelCommitAndRemainAfterDelayedCallback() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()

        let category = app.buttons["placeCategory.restaurants"]
        XCTAssertTrue(category.waitForExistence(timeout: 5))
        category.tap()

        let compact = app.buttons["compactSearchResult"]
        XCTAssertTrue(compact.waitForExistence(timeout: 10))
        XCTAssertTrue(compact.label.contains("Fixture Bistro") || compact.label.contains("results"))

        // The old defect replaced a committed category batch with a delayed autocomplete request.
        // Wait past the 260 ms autocomplete debounce and the SwiftUI update pass, then verify the
        // committed result survives.
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        XCTAssertTrue(compact.exists, "Committed category results must survive the delayed SwiftUI callback")

        app.buttons["expandSearchResults"].tap()
        let rows = app.buttons.matching(identifier: "searchResultRow")
        XCTAssertTrue(rows.element(boundBy: 2).waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(rows.count, 3)
        XCTAssertTrue(app.buttons["showSearchResultsOnMap"].exists)
        capture("55-v66-main-panel-restaurants")
    }

    @MainActor
    func testHomeMapKeepsCategoriesInsideSearchAndCommitsCleanly() {
        let app = launchNova(arguments: ["--nova-uitest-fixtures"])
        let search = app.textFields["placeSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        // Redesign Section 4: Categories live inside Search, keeping the Home map unobstructed.
        XCTAssertFalse(app.buttons["homeCategory.restaurants"].exists)
        XCTAssertTrue(app.buttons["mapLocationButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["mapLayersButton"].waitForExistence(timeout: 5))

        search.tap()
        let category = app.buttons["placeCategory.restaurants"]
        reveal(category, in: app)
        category.tap()

        let compact = app.buttons["compactSearchResult"]
        XCTAssertTrue(compact.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1.0))
        XCTAssertTrue(compact.exists)
        capture("56-v66-search-category-restaurants")
    }
}
