import Foundation
@testable import MoneyTracker

/// Answers requests from the test instead of the network.
@MainActor
final class FakeServer {
    typealias Handler = (_ route: String, _ body: [String: JSONValue]) async throws -> (Int, String)

    struct Call: Equatable {
        /// "POST /api/transactions/1/category"
        var route: String
        var body: [String: JSONValue]
    }

    private(set) var calls: [Call] = []
    private(set) var requests: [URLRequest] = []
    var handler: Handler

    init(_ handler: @escaping Handler = { _, _ in (200, "[]") }) { self.handler = handler }

    var writes: [Call] { calls.filter { !$0.route.hasPrefix("GET") } }

    nonisolated var transport: APIClient.Transport { { try await self.answer($0) } }

    var client: APIClient { APIClient(baseURL: URL(string: "http://localhost:4100")!, transport: transport) }

    func app(now: String = "2026-12-20T10:30:00Z") -> AppModel {
        let name = "test-\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let date = try! Date(now, strategy: .iso8601)
        let app = AppModel(defaults: defaults, transport: transport, now: { date })
        app.connect(to: URL(string: "http://localhost:4100")!, remember: false)
        return app
    }

    private func answer(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let url = request.url!
        let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        let route = "\(request.httpMethod!) \(parts.percentEncodedPath)\(parts.percentEncodedQuery.map { "?" + $0 } ?? "")"
        let body = try request.httpBody.map { try JSONDecoder().decode([String: JSONValue].self, from: $0) } ?? [:]
        requests.append(request)
        calls.append(Call(route: route, body: body))
        let (status, reply) = try await handler(route, body)
        return (Data(reply.utf8), HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
}

/// Holds a reply back until the test lets it go.
@MainActor
final class Gate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if !isOpen { await withCheckedContinuation { waiting.append($0) } }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }
}

/// Waits for something another task is about to do.
@MainActor
func eventually(_ condition: () -> Bool) async -> Bool {
    for _ in 0..<500 {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}

enum Sample {
    static func txn(_ id: Int = 1, category: Int? = 1, needsReview: Bool = false, amount: Int = 25050, note: String? = nil, duplicateOf: Int? = nil) -> String {
        let names = [1: "food", 2: "groceries", 3: "home"]
        let name = category.flatMap { names[$0] }.map { "\"\($0)\"" } ?? "null"
        return """
        {"id":\(id),"email_id":"<a+b/c@example.com>","source":"email","txn_at":"2026-12-20T10:30:00","amount_paise":\(amount),"merchant":"Corner Shop",
        "merchant_key":"cornershop","category_id":\(category.map(String.init) ?? "null"),"kind":"spend","exclude_reason":null,"instrument":"UPI","bank":"example",
        "account_last4":"1234","ref_no":null,"note":\(note.map { "\"\($0)\"" } ?? "null"),"categorised_by":"llm","needs_review":\(needsReview ? 1 : 0),"user_edited":0,
        "duplicate_of":\(duplicateOf.map(String.init) ?? "null"),"label":null,"category_name":\(name),"category_icon":null,"category_color":null,"order_id":null,"order_store":null}
        """
    }

    static let undo = #"{"merchant_key":"cornershop","rule":null,"rows":[{"id":1,"category_id":null,"categorised_by":null,"needs_review":1,"user_edited":0}]}"#

    static func decode<T: Decodable>(_ json: String) -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try! decoder.decode(T.self, from: Data(json.utf8))
    }

    static func model(_ id: Int = 1, category: Int? = 1, needsReview: Bool = false) -> Txn { decode(txn(id, category: category, needsReview: needsReview)) }
}
