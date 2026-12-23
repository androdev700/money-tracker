import XCTest

final class SmokeTests: XCTestCase {
    @MainActor
    func testAddOpensTheEditorAndKeepsTheCurrentTab() {
        let app = XCUIApplication()
        app.launchArguments = ["-serverURL", "http://localhost:4100"]
        app.launch()

        app.tabBars.buttons["Spending"].tap()
        XCTAssertTrue(app.navigationBars["Spending"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Add"].tap()
        XCTAssertTrue(app.navigationBars["Add spend"].waitForExistence(timeout: 5))

        app.buttons["Close"].tap()
        XCTAssertTrue(app.navigationBars["Add spend"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["Spending"].exists)
        XCTAssertTrue(app.tabBars.buttons["Spending"].isSelected)
    }
}
