import Foundation
import Testing
@testable import MoneyTracker

@MainActor
struct DecodingTests {
    private func reply(_ json: String) -> APIClient { FakeServer { _, _ in (200, json) }.client }

    @Test func aSpend() async throws {
        let txn = try await reply(Sample.txn(7, category: nil, needsReview: true, duplicateOf: 3)).transaction(7)
        #expect(txn.id == 7)
        #expect(txn.accountLast4 == "1234")
        #expect(txn.amountPaise == 25050)
        #expect(txn.txnAt == "2026-12-20T10:30:00")
        #expect(txn.categoryId == nil && txn.categoryName == nil && txn.note == nil)
        #expect(txn.duplicateOf == 3)
        #expect(txn.needsReview && !txn.userEdited)
        #expect(txn.source == .email && txn.kind == .spend)
    }

    @Test func aMonth() async throws {
        let summary = try await reply("""
        {"month":"2026-11","total":-500,"prevTotal":100,"prevToDate":null,"excludedCount":2,"reviewCount":1,
        "byCategory":[{"category_id":null,"name":null,"icon":null,"color":null,"total":-500,"count":1}],"byDay":[{"day":"2026-11-02","total":-500}]}
        """).summary(month: "2026-11")
        #expect(summary.total == -500 && summary.prevToDate == nil && summary.excludedCount == 2)
        #expect(summary.byCategory.first?.categoryId == nil && summary.byDay.first?.day == "2026-11-02")
    }

    @Test func statusBeforeAndAfterASync() async throws {
        func status(_ lastSync: String) -> String {
            """
            {"lastSync":\(lastSync),"syncing":true,"gmail":{"configured":false,"user":"","label":"transactions"},
            "ollama":{"enabled":true,"available":false,"model":"example:1b"},"reviewCount":2,"unmatchedOrders":3,"unparsedCount":4}
            """
        }
        let never = try await reply(status("null")).status()
        #expect(never.lastSync == nil && never.syncing && never.waiting == 9 && never.ollama.enabled)
        let failed = try await reply(status(#"{"at":"2026-12-20T05:00:00.000Z","ok":false,"error":"No label"}"#)).status()
        #expect(failed.lastSync?.ok == false && failed.lastSync?.error == "No label" && failed.lastSync?.counts == nil)
    }

    @Test func countsKeepTheirNames() async throws {
        let counts = try await reply(#"{"parsed":5,"llm":0,"not_a_name":2,"orders":3,"linked to orders":1}"#).reread()
        #expect(counts == ["parsed": 5, "llm": 0, "not_a_name": 2, "orders": 3, "linked to orders": 1])
        let sync = try await reply(#"{"at":"2026-12-20T05:00:00.000Z","ok":true,"fetched":4,"counts":{"parsed_now":4},"orders":{"matched":1},"ordersError":"No label"}"#).sync()
        #expect(sync.counts == ["parsed_now": 4] && sync.orders == ["matched": 1] && sync.ordersError == "No label" && sync.fetched == 4)
    }

    @Test func ordersWithAndWithoutASuggestion() async throws {
        let order = """
        {"id":1,"email_id":"o1","source":"example","store":null,"order_ref":null,"ordered_at":"2026-12-20T10:00:00","total_paise":25050,"kind":"grocery","txn_id":null,
        "status":"unmatched","extracted_by":"parser","created_at":"2026-12-20 10:00:00","linked_by":null,"items":[{"id":1,"name":"Milk","qty":2,"price_paise":null,
        "category_id":null,"categorised_by":null,"category_name":null,"category_icon":null,"category_color":null}]
        """
        let listed = try await reply("[\(order),\"suggested\":{\"label\":\"Milk ×2\",\"categoryId\":2}}]").orders()
        #expect(listed.first?.suggested == Order.Suggestion(label: "Milk ×2", categoryId: 2))
        #expect(listed.first?.storeName == "Example" && listed.first?.items.first?.pricePaise == nil)
        #expect(try await reply(order + "}").order(ofTransaction: 1)?.suggested == nil)
        #expect(try await reply("null").order(ofTransaction: 1) == nil)
    }

    @Test func theRest() async throws {
        let category = try await reply(##"[{"id":1,"name":"food","icon":"🍜","color":"#e8590c","sort":1,"archived":1}]"##).categories()
        #expect(category.first?.archived == true && category.first?.title == "Food")
        let rule = try await reply(#"[{"merchant_key":"shop@example","display_name":null,"category_id":2,"category_name":"groceries","category_icon":"🛒","txn_count":3}]"#).rules()
        #expect(rule.first?.txnCount == 3 && rule.first?.displayName == nil)
        let email = #""id":"e1","from_addr":"alerts@example.com","subject":"Alert","received_at":"2026-12-20T05:00:00.000Z","parse_status":"unparsed","parser":null,"error":null"#
        #expect(try await reply("[{\(email),\"snippet\":\"Body\"}]").emails().first?.snippet == "Body")
        #expect(try await reply("{\(email),\"body_text\":\"Whole body\",\"uid\":null}").email("e1").bodyText == "Whole body")
        #expect(try await reply(#"[{"merchant":"Corner Shop","uses":2,"category_id":null}]"#).merchants(matching: "").first?.categoryId == nil)
        #expect(try await reply(#"[{"month":"2026-12","total":25050,"count":1}]"#).months().first?.count == 1)
        #expect(try await reply(#"{"ownAccounts":["1234"]}"#).ownAccounts() == ["1234"])
        let candidate = try await reply(#"[{"id":1,"txn_at":"2026-12-20T10:30:00","amount_paise":100,"merchant":"Shop","label":null,"category_icon":null,"category_color":null,"category_name":null}]"#).candidates(forOrder: 1)
        #expect(candidate.first?.title == "Shop")
    }
}

@MainActor
struct RequestTests {
    @Test func anEditSendsOnlyWhatChanged() async throws {
        let server = FakeServer { _, _ in (200, Sample.txn()) }
        _ = try await server.client.update(1, TxnChanges(note: .clear))
        _ = try await server.client.update(1, TxnChanges(amountPaise: 100, categoryId: .set(2), learn: true))
        _ = try await server.client.update(1, TxnChanges(categoryId: Change(nil), notDuplicate: true))
        #expect(server.calls.map(\.route) == Array(repeating: "PATCH /api/transactions/1", count: 3))
        #expect(server.calls.map(\.body) == [
            ["note": .null],
            ["amount_paise": .int(100), "category_id": .int(2), "apply_to_merchant": .bool(true)],
            ["category_id": .null, "not_duplicate": .bool(true)],
        ])
    }

    @Test func aNewSpendLeavesOutWhatItDidntComeFrom() async throws {
        let server = FakeServer { _, _ in (201, Sample.txn()) }
        _ = try await server.client.create(NewTxn(txnAt: "2026-12-20T10:30", amountPaise: 100, merchant: "Shop", orderId: 4))
        #expect(server.calls.first?.body == [
            "txn_at": .string("2026-12-20T10:30"), "amount_paise": .int(100), "merchant": .string("Shop"),
            "category_id": .null, "note": .null, "kind": .string("spend"), "order_id": .int(4),
        ])
    }

    @Test func everyPostHasAJSONBody() async throws {
        let server = FakeServer { _, _ in (200, #"{"ok":true}"#) }
        try await server.client.dismissOrder(1)
        try await server.client.delete(1)
        #expect(server.requests[0].httpBody == Data("{}".utf8))
        #expect(server.requests[0].value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(server.requests[1].httpBody == nil && server.requests[1].value(forHTTPHeaderField: "Content-Type") == nil)
    }

    @Test func idsAndSearchesAreEscaped() async throws {
        let server = FakeServer { _, _ in (200, "[]") }
        try await server.client.dismissEmail("<a+b/c@example.com>")
        _ = try await server.client.transactions(TxnFilter(month: "2026-12", category: .uncategorised, source: .manual, search: "a+b & c"))
        _ = try await server.client.transactions(.waitingForReview)
        #expect(server.calls.map(\.route) == [
            "POST /api/emails/%3Ca%2Bb%2Fc%40example.com%3E/dismiss",
            "GET /api/transactions?category=none&kind=counted&month=2026-12&q=a%2Bb%20%26%20c&source=manual",
            "GET /api/transactions?kind=all&review=1",
        ])
    }

    @Test func undoGoesBackAsItCame() async throws {
        let server = FakeServer { route, _ in (200, route.hasSuffix("undo") ? #"{"ok":true}"# : "{\"txn\":\(Sample.txn()),\"undo\":\(Sample.undo)}") }
        let change = try await server.client.recategorise(1, to: 2, learn: true)
        try await server.client.undoRecategorise(change.undo)
        #expect(server.calls[0].body == ["category_id": .int(2), "learn": .bool(true)])
        #expect(JSONValue.object(server.calls[1].body) == (try JSONDecoder().decode(JSONValue.self, from: Data(Sample.undo.utf8))))
    }

    @Test func syncWaitsLongerThanTheRest() async throws {
        let server = FakeServer { _, _ in (200, #"{"at":"","ok":true}"#) }
        _ = try await server.client.sync()
        _ = try? await server.client.months()
        #expect(server.requests.map(\.timeoutInterval) == [900, 15])
    }
}

@MainActor
struct ErrorTests {
    private func error(_ handler: @escaping FakeServer.Handler) async -> (any Error)? {
        do { _ = try await FakeServer(handler).client.months(); return nil } catch { return error }
    }

    @Test func theServersOwnWords() async {
        #expect(await error { _, _ in (409, #"{"error":"a category with that name exists"}"#) } as? APIError == .server(status: 409, message: "a category with that name exists"))
        let invalid = await error { _, _ in (400, #"{"statusCode":400,"code":"FST_ERR_VALIDATION","error":"Bad Request","message":"body must be object"}"#) }
        #expect(invalid as? APIError == .server(status: 400, message: "body must be object"))
        #expect(APIError.server(status: 404, message: "not found").localizedDescription == "Not found")
    }

    @Test func aProxyWithNoServerBehindIt() async {
        let error = await error { _, _ in (502, "<html>") } as? APIError
        #expect(error == .server(status: 502, message: nil))
        #expect(error?.isUnreachable == true)
    }

    @Test func connectionFailuresKeepTheirCode() async {
        #expect(await error { _, _ in throw URLError(.cannotFindHost) } as? APIError == .connection(URLError(.cannotFindHost)))
        #expect(await error { _, _ in throw URLError(.cancelled) } is CancellationError)
    }

    @Test func anotherWebsite() async {
        #expect(await error { _, _ in (200, "<html>") } as? APIError == .unexpectedReply)
    }

    @Test func whatMayHaveBeenDone() {
        #expect(APIError.connection(URLError(.timedOut)).mayHaveBeenDone)
        #expect(APIError.connection(URLError(.networkConnectionLost)).mayHaveBeenDone)
        #expect(!APIError.connection(URLError(.cannotConnectToHost)).mayHaveBeenDone)
        #expect(!APIError.server(status: 409, message: "no").mayHaveBeenDone)
    }
}
