import XCTest

@MainActor
class UITestCase: XCTestCase {
    let app = XCUIApplication()
    private(set) var server: DemoServer!

    override func setUp() async throws {
        continueAfterFailure = false
        // No default: port 4100 may be the real server, and these tests write to it.
        let address = ProcessInfo.processInfo.environment["SERVER_URL"].flatMap(URL.init)
        server = DemoServer(url: try XCTUnwrap(address, "Run these with scripts/test-ios.sh, which starts a demo server"))
    }

    /// Opens the app connected to `url`, or else to the demo server.
    func launch(at url: URL? = nil) {
        app.launchArguments = ["-serverURL", (url ?? server.url).absoluteString]
        app.launch()
    }

    /// The rows of a list whose text has all of these words in it.
    func rows(_ words: String...) -> XCUIElementQuery {
        app.buttons.matching(NSCompoundPredicate(andPredicateWithSubpredicates: words.map { NSPredicate(format: "label CONTAINS %@", $0) }))
    }

    func searchActivity(for text: String) {
        app.tabBars.buttons["Activity"].tap()
        assertAppears(app.navigationBars["Activity"])
        app.navigationBars["Activity"].buttons["Search"].tap()
        assertAppears(app.searchFields.firstMatch)
        app.searchFields.firstMatch.typeText(text)
    }

    func assertAppears(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element) didn't appear", file: file, line: line)
    }

    func assertDisappears(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForNonExistence(timeout: 10), "\(element) is still there", file: file, line: line)
    }
}

/// For checking what the app did, and for putting it back.
struct DemoServer {
    struct Spend: Decodable {
        var id: Int
        var category_name: String?
    }

    let url: URL

    func spends(at shop: String) async throws -> [Spend] {
        try JSONDecoder().decode([Spend].self, from: await spendsJSON(at: shop))
    }

    func spendsJSON(at shop: String) async throws -> Data {
        try await call("GET", "api/transactions", query: shop)
    }

    @discardableResult
    func call(_ method: String, _ path: String, query: String? = nil, body: String? = nil) async throws -> Data {
        var request = URLRequest(url: url.appending(path: path).appending(queryItems: query.map { [URLQueryItem(name: "q", value: $0)] } ?? []))
        request.httpMethod = method
        if let body {
            request.httpBody = Data(body.utf8)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = try XCTUnwrap(response as? HTTPURLResponse).statusCode
        guard (200..<300).contains(status) else { throw URLError(.badServerResponse, userInfo: [NSLocalizedDescriptionKey: "\(method) \(path): \(status)"]) }
        return data
    }
}
