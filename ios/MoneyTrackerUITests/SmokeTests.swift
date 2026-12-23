import XCTest

final class SmokeTests: UITestCase {
    func testAddOpensTheEditorAndKeepsTheCurrentTab() {
        launch()

        app.tabBars.buttons["Spending"].tap()
        assertAppears(app.navigationBars["Spending"])

        app.tabBars.buttons["Add"].tap()
        assertAppears(app.navigationBars["Add spend"])

        app.buttons["Close"].tap()
        assertDisappears(app.navigationBars["Add spend"])
        XCTAssertTrue(app.navigationBars["Spending"].exists)
        XCTAssertTrue(app.tabBars.buttons["Spending"].isSelected)
    }
}
