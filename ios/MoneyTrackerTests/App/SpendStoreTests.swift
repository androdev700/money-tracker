import Foundation
import Testing
@testable import MoneyTracker

@MainActor
struct SpendStoreTests {
    private func change(_ txn: String) -> String { "{\"txn\":\(txn),\"undo\":\(Sample.undo)}" }

    @Test func writesTakeTurns() async throws {
        let first = Gate()
        let server = FakeServer { route, body in
            guard route.hasPrefix("PATCH") else { return (200, "[]") }
            if body["note"] == .string("first") { await first.wait() }
            guard case .string(let note)? = body["note"] else { return (400, "") }
            return (200, Sample.txn(note: note))
        }
        let app = server.app()
        let txn = Sample.model()
        async let one = app.spends.save(txn, TxnChanges(note: .set("first")))
        #expect(await eventually { server.writes.count == 1 })
        async let two = app.spends.save(txn, TxnChanges(note: .set("second")))
        try await Task.sleep(for: .milliseconds(50))
        #expect(server.writes.count == 1)
        first.open()
        _ = try await (one, two)
        #expect(server.writes.map(\.body) == [["note": .string("first")], ["note": .string("second")]])
        #expect(app.spends[1]?.note == "second")
    }

    @Test func aFailedWriteDoesNotBlockTheNext() async throws {
        let server = FakeServer { route, body in
            guard route.hasPrefix("PATCH") else { return (200, "[]") }
            return body["note"] == .clear ? (400, #"{"error":"no"}"#) : (200, Sample.txn(note: "kept"))
        }
        let app = server.app()
        await #expect(throws: WriteError.self) { try await app.spends.save(Sample.model(), TxnChanges(note: .clear)) }
        try await app.spends.save(Sample.model(), TxnChanges(note: .set("kept")))
        #expect(app.spends[1]?.note == "kept")
    }

    @Test func anOldReplyNeverReplacesANewerSave() async throws {
        let slow = Gate()
        var held = false
        let server = FakeServer { route, _ in
            if route == "GET /api/transactions/1" {
                if !held {
                    held = true
                    await slow.wait()
                }
                return (200, Sample.txn(note: "old"))
            }
            return route.hasPrefix("PATCH") ? (200, Sample.txn(note: "new")) : (200, "[]")
        }
        let app = server.app()
        async let load: Void = app.spends.load(1)
        #expect(await eventually { held })
        try await app.spends.save(Sample.model(), TxnChanges(note: .set("new")))
        slow.open()
        try await load
        #expect(app.spends[1]?.note == "new")
        try await app.spends.load(1)
        #expect(app.spends[1]?.note == "old")
    }

    @Test func aLateReplyLeavesTheScreensAlone() async throws {
        let slow = Gate()
        let server = FakeServer { route, _ in
            guard route.hasPrefix("POST") else { return (200, "[]") }
            await slow.wait()
            return (200, "{\"txn\":\(Sample.txn(category: 2)),\"undo\":\(Sample.undo)}")
        }
        let app = server.app()
        app.openReceipt(Sample.model(1))
        async let filed = app.spends.recategorise(Sample.model(1), to: 2)
        #expect(await eventually { server.writes.count == 1 })
        app.closeReceipt(1)
        app.openReceipt(Sample.model(5))
        let draft = EditorDraft()
        app.edit(draft)
        slow.open()
        #expect(await filed)
        #expect(app.paths[.home] == [.receipt(5)] && app.editor == draft)
        #expect(app.spends[1]?.categoryId == 2 && app.spends[5]?.categoryId == 1)
    }

    @Test(arguments: [
        (URLError(.cannotFindHost), "Can’t reach your server. Nothing was changed."),
        (URLError(.timedOut), "Your server didn’t answer. Check whether this was saved before you try again."),
    ])
    func aFailureChangesNothingAndSaysSo(error: URLError, message: String) async {
        let server = FakeServer { route, _ in
            if route.hasPrefix("GET") { return (200, "[]") }
            throw error
        }
        let app = server.app()
        app.openReceipt(Sample.model())
        #expect(await app.spends.recategorise(Sample.model(), to: 2) == false)
        #expect(app.spends[1] == Sample.model())
        #expect(app.toast?.message == message && app.toast?.tone == .failure && app.toast?.action == nil)
        #expect(app.paths[.home] == [.receipt(1)])
    }

    @Test func undoOfACategoryAndTryAgain() async throws {
        var undoWorks = false
        let server = FakeServer { route, _ in
            if route.hasSuffix("/undo") { return undoWorks ? (200, #"{"ok":true}"#) : (500, #"{"error":"busy"}"#) }
            return route.hasPrefix("POST") ? (200, "{\"txn\":\(Sample.txn(category: 2)),\"undo\":\(Sample.undo)}") : (200, "[]")
        }
        let app = server.app()
        #expect(await app.spends.recategorise(Sample.model(), to: 2, learn: true))
        #expect(app.toast?.message == "Corner Shop is now Groceries" && app.toast?.action?.label == "Undo")
        await app.toast?.action?.run()
        #expect(app.toast?.message == "Busy" && app.toast?.action?.label == "Try again")
        undoWorks = true
        let version = app.version
        await app.toast?.action?.run()
        #expect(app.version == version + 1)
        let undos = server.writes.filter { $0.route == "POST /api/transactions/category/undo" }
        #expect(undos.count == 2 && undos[0] == undos[1])
        #expect(undos[0].body["merchant_key"] == .string("cornershop") && undos[0].body["rule"] == .null)
    }

    @Test func pickingTheSameCategoryDoesNothing() async {
        let server = FakeServer { route, _ in route.hasPrefix("POST") ? (200, "{\"txn\":\(Sample.txn(category: 2)),\"undo\":\(Sample.undo)}") : (200, "[]") }
        let app = server.app()
        #expect(await app.spends.recategorise(Sample.model(category: 2), to: 2))
        #expect(server.writes.isEmpty && app.toast == nil)
        #expect(await app.spends.recategorise(Sample.model(category: 2), to: 2, learn: true))
        #expect(await app.spends.recategorise(Sample.model(3, category: 2, needsReview: true), to: 2))
        #expect(server.writes.count == 2)
    }

    @Test func pickingTheFirstCategoryAgainWhileAnotherIsBeingSaved() async {
        let slow = Gate()
        let server = FakeServer { route, body in
            guard route.hasPrefix("POST"), case .int(let category)? = body["category_id"] else { return (200, "[]") }
            if category == 2 { await slow.wait() }
            return (200, "{\"txn\":\(Sample.txn(category: category)),\"undo\":\(Sample.undo)}")
        }
        let app = server.app()
        async let away = app.spends.recategorise(Sample.model(category: 1), to: 2)
        #expect(await eventually { server.writes.count == 1 })
        async let back = app.spends.recategorise(Sample.model(category: 1), to: 1)
        slow.open()
        _ = await (away, back)
        #expect(app.spends[1]?.categoryId == 1 && server.writes.count == 2)
    }

    @Test func deleteAndUndo() async throws {
        let server = FakeServer { route, _ in
            if route.hasPrefix("DELETE") { return (204, "") }
            return route.hasSuffix("/restore") ? (200, Sample.txn()) : (200, "[]")
        }
        let app = server.app()
        app.openReceipt(Sample.model())
        try await app.spends.delete(Sample.model())
        #expect(app.spends.isDeleted(1) && app.toast?.message == "Deleted Corner Shop")
        #expect(app.paths[.home] == [.receipt(1)])
        await app.toast?.action?.run()
        #expect(!app.spends.isDeleted(1) && app.spends[1] == Sample.model())
        #expect(server.writes.map(\.route) == ["DELETE /api/transactions/1", "POST /api/transactions/1/restore"])
    }

    @Test func aRepeatedDeleteOrRestoreIsFine() async throws {
        let server = FakeServer { route, _ in
            if route == "GET /api/transactions/1" { return (200, Sample.txn()) }
            return route.hasPrefix("GET") ? (200, "[]") : (404, #"{"error":"not found"}"#)
        }
        let app = server.app()
        try await app.spends.delete(Sample.model())
        #expect(app.spends.isDeleted(1))
        await app.spends.restore(1)
        #expect(!app.spends.isDeleted(1) && app.toast?.tone != .failure)
    }

    @Test func editingASpendDeletedElsewhere() async {
        let server = FakeServer { route, _ in route.hasPrefix("GET") ? (200, "[]") : (404, #"{"error":"not found"}"#) }
        let app = server.app()
        #expect(await app.spends.markNotDuplicate(Sample.model()) == false)
        #expect(app.spends.isDeleted(1) && app.toast?.message == "This spend was deleted")
    }

    @Test func theOtherWrites() async throws {
        let server = FakeServer { route, _ in route.hasPrefix("GET") ? (200, "[]") : (200, Sample.txn()) }
        let app = server.app()
        #expect(await app.spends.confirmCategory(Sample.model(needsReview: true)))
        #expect(app.toast?.message == "Filed under Food")
        #expect(await app.spends.markNotDuplicate(Sample.model()))
        #expect(app.toast?.message == "Counted as its own spend")
        try await app.spends.create(NewTxn(txnAt: "2026-12-20T10:30", amountPaise: 25050, merchant: "Corner Shop"))
        #expect(app.toast?.message == "Added ₹250.50 · Corner Shop")
        try await app.spends.save(Sample.model(), TxnChanges(categoryId: .set(1), learn: true))
        #expect(app.toast?.message == "Saved · Corner Shop is now Food")
        #expect(await app.spends.perform("Order ignored") { try await $0.dismissOrder(4) })
        #expect(app.toast?.message == "Order ignored")
        #expect(server.writes.map(\.body).prefix(2) == [["category_id": .int(1)], ["not_duplicate": .bool(true)]])
    }

    @Test func aWriteGoesOnlyToTheServerItWasFor() async {
        let slow = Gate()
        let server = FakeServer { route, _ in
            if route.hasPrefix("PATCH") { await slow.wait() }
            return (200, route.hasPrefix("PATCH") ? Sample.txn() : "[]")
        }
        let app = server.app()
        async let running = app.spends.markNotDuplicate(Sample.model(1))
        async let queued = app.spends.markNotDuplicate(Sample.model(2))
        #expect(await eventually { server.writes.count == 1 })
        app.connect(to: URL(string: "http://localhost:4200")!, remember: false)
        slow.open()
        #expect(await [running, queued] == [false, false])
        #expect(server.writes.count == 1 && app.toast == nil && app.spends[1] == nil)
    }
}

private extension JSONValue? { static var clear: JSONValue? { .some(.null) } }
