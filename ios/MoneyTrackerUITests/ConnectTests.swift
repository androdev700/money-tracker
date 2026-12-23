import XCTest

final class ConnectTests: UITestCase {
    func testFirstLaunchAsksForTheServerAndRemembersIt() {
        addTeardownBlock { @MainActor [app] in
            app.launchArguments = ["-resetState", "YES"]
            app.launch()
            app.terminate()
        }
        app.launchArguments = ["-resetState", "YES"]
        app.launch()

        let field = app.textFields.firstMatch
        assertAppears(field)
        // Nothing listens on port 1.
        let wrong = "localhost:1"
        field.tap()
        field.typeText(wrong + "\n")
        assertAppears(app.staticTexts["Your Mac mini isn’t answering. Check that it’s awake and connected to Tailscale."])

        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: wrong.count) + server.url.absoluteString)
        app.buttons["Connect"].tap()
        assertAppears(app.staticTexts["Spent this month"])
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)

        app.terminate()
        app.launchArguments = []
        app.launch()
        assertAppears(app.staticTexts["Spent this month"])
        XCTAssertFalse(field.exists)
    }
}
