import Foundation
import Testing
@testable import MoneyTracker

@MainActor
struct SettingsTests {
    // MARK: Icons

    @Test(arguments: [
        ("🏡", "🏡"), ("👨‍👩‍👧", "👨‍👩‍👧"), ("👨‍👩‍👧‍👦", "👨‍👩‍👧‍👦"), (" 🛋️ ", "🛋️"), ("🇮🇳", "🇮🇳"), ("👍🏽", "👍🏽"), ("❤", "❤"), ("1️⃣", "1️⃣"), ("home 🏡", "🏡"), ("🍕🏡", "🏡"),
    ])
    func `Any emoji can be typed`(text: String, emoji: String) {
        #expect(Icons.emoji(in: text) == emoji)
        #expect(!Icons.isTooLong(emoji))
    }

    @Test(arguments: ["", "home", "24", "#", "*", "©", "é"])
    func `Words and digits are a search`(text: String) {
        #expect(Icons.emoji(in: text) == nil)
    }

    @Test func `An emoji longer than the server takes is known`() {
        #expect(Icons.isTooLong("👩🏽‍❤️‍💋‍👨🏽"))
        #expect(Icons.suggested.allSatisfy { !Icons.isTooLong($0.emoji) && Icons.emoji(in: $0.emoji) == $0.emoji })
        #expect(Set(Icons.suggested.map(\.emoji)).count == Icons.suggested.count)
    }

    @Test func `Icons are found by the start of their words`() {
        #expect(Icons.matching(":house_with_garden:").map(\.emoji) == ["🏡"])
        #expect(Icons.matching("Den").map(\.emoji) == ["🦷"])
        #expect(Icons.matching("zebra").isEmpty)
        #expect(Icons.matching(" ").count == Icons.suggested.count)
    }

    // MARK: Names

    @Test func `A name is only saved when it changed`() {
        #expect(CategoryName.change(from: "food", typed: " Eating out\n") == "Eating out")
        #expect(CategoryName.change(from: "food", typed: "Food") == nil)
        #expect(CategoryName.change(from: "food", typed: "  ") == nil)
        #expect(!CategoryName.isTooLong(String(repeating: "a", count: 30)))
        #expect(CategoryName.isTooLong(String(repeating: "a", count: 31)))
    }

    // MARK: Own accounts

    @Test func `Several accounts can be pasted at once`() throws {
        #expect(try OwnAccounts.adding(" 1111, me@demo\n\n2222 ", to: ["1111"]) == ["1111", "me@demo", "2222"])
        #expect(throws: OwnAccounts.Refusal.alreadyThere) { try OwnAccounts.adding("1111", to: ["1111"]) }
        #expect(throws: OwnAccounts.Refusal.tooLong) { try OwnAccounts.adding(String(repeating: "1", count: 81), to: []) }
        #expect(throws: OwnAccounts.Refusal.tooMany) { try OwnAccounts.adding("new", to: (1...50).map(String.init)) }
    }

    @Test func `Removing takes away one of two that are the same`() {
        #expect(OwnAccounts.removing("1111", from: ["1111", "2222", "1111"]) == ["2222", "1111"])
        #expect(OwnAccounts.removing("3333", from: ["1111"]) == ["1111"])
    }

    // MARK: Sync and re-read

    @Test func `What came in is listed in the server's order`() {
        #expect(MailJob.summary(["ignored": 1, "parsed": 3, "llm": 0, "fetched": 4]) == "Done: 3 parsed, 1 ignored")
        #expect(MailJob.summary(["linked to orders": 2, "orders": 5, "kept": 7]) == "Done: 7 kept, 5 orders, 2 linked to orders")
        #expect(MailJob.summary(["parsed": 0]) == "Done: nothing new")
    }

    @Test func `A second start does nothing while the first runs, even from a new screen`() async {
        let gate = Gate()
        let server = FakeServer { route, _ in
            guard route == "POST /api/sync" else { return (200, "[]") }
            await gate.wait()
            return (200, #"{"at":"2026-12-20T10:00:00.000Z","ok":true,"fetched":2,"counts":{"parsed":2}}"#)
        }
        let app = server.app()
        let job = app.mail
        job.start(.sync)
        app.mail.start(.reread)
        #expect(await eventually { server.writes.count == 1 })
        #expect(job.running == .sync)
        gate.open()
        #expect(await eventually { job.running == nil })
        #expect(job.outcome == .init(text: "Done: 2 parsed"))
        #expect(server.writes.map(\.route) == ["POST /api/sync"])
    }

    @Test func `A failed sync says why`() async {
        let server = FakeServer { route, _ in
            switch route {
            case "POST /api/sync": (200, #"{"at":"2026-12-20T10:00:00.000Z","ok":false,"error":"Mailbox is locked"}"#)
            case "POST /api/reparse": throw URLError(.networkConnectionLost)
            default: (200, "[]")
            }
        }
        let app = server.app()
        let job = MailJob(app: app)
        job.start(.sync)
        #expect(await eventually { job.running == nil })
        #expect(job.outcome == .init(text: "Mailbox is locked", isFailure: true))
        job.start(.reread)
        #expect(job.outcome == nil)
        #expect(await eventually { job.running == nil })
        #expect(job.outcome?.isFailure == true)
        #expect(job.outcome?.text.contains("may still be reading") == true)
    }

    @Test func `Changing the server leaves the old one's sync behind`() async {
        let gate = Gate()
        let server = FakeServer { route, _ in
            if route == "POST /api/sync" { await gate.wait() }
            return (200, "[]")
        }
        let app = server.app()
        let job = app.mail
        job.start(.sync)
        #expect(await eventually { !server.writes.isEmpty })
        app.connect(to: URL(string: "http://localhost:4999")!, remember: false)
        #expect(app.mail !== job)
        #expect(app.mail.running == nil)
        gate.open()
        #expect(await eventually { job.running == nil })
        #expect(job.outcome == nil)
    }

    @Test func `A sync never starts on a server chosen after the tap`() async {
        let server = FakeServer()
        let app = server.app()
        let job = app.mail
        job.start(.sync)
        app.connect(to: URL(string: "http://localhost:4999")!, remember: false)
        #expect(await eventually { job.running == nil })
        #expect(job.outcome == nil)
        #expect(server.writes.isEmpty)
    }
}
