import XCTest

final class SpendTests: UITestCase {
    func testAddFindDeleteAndUndo() async throws {
        let shop = "Paper Kite Stall"
        addTeardownBlock { [server = server!] in
            for spend in try await server.spends(at: shop) { try await server.call("DELETE", "api/transactions/\(spend.id)") }
        }
        launch()

        app.tabBars.buttons["Add"].tap()
        assertAppears(app.textFields["Amount"])
        app.textFields["Amount"].typeText("1234")
        app.textFields["Where"].tap()
        app.textFields["Where"].typeText(shop)
        app.buttons["Add spend"].tap()
        assertAppears(app.staticTexts["Added ₹1,234 · \(shop)"])

        searchActivity(for: shop)
        let row = rows(shop, "₹1,234").firstMatch
        assertAppears(row)
        row.tap()
        assertAppears(app.navigationBars["Transaction"])
        app.buttons["More"].tap()
        app.buttons["Delete spend"].tap()
        assertAppears(app.staticTexts["Nothing matches"])

        app.buttons["Undo"].tap()
        assertAppears(row)
    }

    func testAlwaysUseForMovesTheShopsOtherSpendAndUndoPutsBothBack() async throws {
        let shop = "Highway Toll Plaza"
        let before = String(decoding: try await server.spendsJSON(at: shop), as: UTF8.self)
        addTeardownBlock { [server = server!] in
            try await server.call("POST", "api/transactions/category/undo", body: #"{"merchant_key":"highwaytollplaza","rule":null,"rows":\#(before)}"#)
        }
        launch()

        searchActivity(for: shop)
        let unchanged = rows(shop, "Vehicle")
        assertAppears(unchanged.element(boundBy: 1))
        XCTAssertEqual(unchanged.count, 2)
        unchanged.firstMatch.tap()
        assertAppears(app.buttons["Category: Vehicle. Change"])
        app.buttons["Category: Vehicle. Change"].tap()

        let always = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Always use for “\(shop)”")).firstMatch
        assertAppears(always)
        XCTAssertEqual(always.value as? String, "0")
        // A tap is so short that a switch misses it now and then when the Mac is busy.
        always.switches.firstMatch.press(forDuration: 0.3)
        XCTAssertEqual(always.value as? String, "1")
        app.buttons["Food"].tap()

        // The toast with Undo goes after 5 seconds, too soon to go back to the list first.
        assertAppears(app.staticTexts["\(shop) is now Food"])
        let moved = try await server.spends(at: shop).map(\.category_name)
        XCTAssertEqual(moved, ["food", "food"])

        app.buttons["Undo"].tap()
        assertAppears(app.buttons["Category: Vehicle. Change"])
        app.navigationBars["Transaction"].buttons.firstMatch.tap()
        assertAppears(unchanged.element(boundBy: 1))
        XCTAssertEqual(unchanged.count, 2)
    }
}
