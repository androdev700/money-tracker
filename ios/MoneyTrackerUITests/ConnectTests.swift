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

    func testAnotherServerShowsNothingOfTheLastOne() async throws {
        let other = Relay(to: server.url, refusing: ["/api/transactions", "/api/summary"])
        try await other.start()
        addTeardownBlock { await other.stop() }
        launch()
        assertAppears(app.staticTexts["Spent this month"])
        app.tabBars.buttons["Activity"].tap()
        assertAppears(rows("₹").firstMatch)
        app.tabBars.buttons["Home"].tap()

        app.buttons["Settings"].tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Server'")).firstMatch.tap()
        let field = app.textFields["Server name"]
        assertAppears(field)
        field.tap()
        let old = try XCTUnwrap(field.value as? String)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + other.url.absoluteString)
        app.buttons["Connect"].tap()

        assertDisappears(field)
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
        assertAppears(app.staticTexts["Couldn’t load recent activity."])
        XCTAssertFalse(app.staticTexts["Spent this month"].exists)
        app.tabBars.buttons["Activity"].tap()
        assertAppears(app.navigationBars["Activity"])
        XCTAssertFalse(rows("₹").firstMatch.exists)
    }
}
