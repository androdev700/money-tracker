import XCTest

final class OfflineTests: UITestCase {
    func testTheServerGoesAwayAndComesBack() async throws {
        let shop = "Paper Kite Stall"
        let relay = Relay(to: server.url)
        try await relay.start()
        addTeardownBlock { await relay.stop() }
        launch(at: relay.url)

        app.tabBars.buttons["Activity"].tap()
        let row = rows("₹").firstMatch
        assertAppears(row)
        let spend = row.label
        app.tabBars.buttons["Home"].tap()

        await relay.stop()
        app.tabBars.buttons["Activity"].tap()
        let banner = app.staticTexts["Can’t reach your server"]
        assertAppears(banner)
        XCTAssertTrue(app.buttons[spend].exists)

        app.tabBars.buttons["Add"].tap()
        assertAppears(app.textFields["Amount"])
        app.textFields["Amount"].typeText("1234")
        app.textFields["Where"].tap()
        app.textFields["Where"].typeText(shop)
        app.buttons["Add spend"].tap()
        assertAppears(app.staticTexts["Can’t reach your server. Nothing was changed."])
        XCTAssertEqual(app.textFields["Amount"].value as? String, "1,234")
        XCTAssertEqual(app.textFields["Where"].value as? String, shop)

        try await relay.start()
        app.buttons["Close"].tap()
        app.buttons["Discard"].tap()
        assertDisappears(app.navigationBars["Add spend"])
        XCTAssertTrue(banner.exists)
        app.buttons["Retry"].tap()
        assertDisappears(banner)
        XCTAssertTrue(app.buttons[spend].exists)
        let saved = try await server.spends(at: shop)
        XCTAssertTrue(saved.isEmpty)
    }
}
