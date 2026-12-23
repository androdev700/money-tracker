import Foundation
import Testing
@testable import MoneyTracker

@MainActor
struct ReviewQueueTests {
    private static let lists = ["/api/transactions?kind=all&review=1", "/api/orders?status=unmatched", "/api/emails?status=unparsed"].map { "GET " + $0 }
    private static let order = #"{"id":7,"source":"demo","store":null,"ordered_at":"2026-12-19T20:00:00","total_paise":25050,"kind":"retail","txn_id":null,"status":"unmatched","extracted_by":"rules","items":[],"suggested":{"label":null,"category_id":2}}"#
    private static let email = #"{"id":"<a/b>","from_addr":"x","subject":"","received_at":"2026-12-19T20:00:00","parse_status":"unparsed","parser":null,"error":null,"snippet":"y"}"#

    /// Has spends until they are filed, and one order.
    @MainActor private final class Inbox {
        var spends: [Int]
        var orders = [ReviewQueueTests.order]
        var status = 200
        var hold: Gate?
        let server = FakeServer()

        private func reply(_ route: String) async -> (Int, String) {
            if route == lists[0] {
                return (200, "[\(spends.map { Sample.txn($0, category: nil, needsReview: true) }.joined(separator: ","))]")
            }
            if route == lists[1] { return (200, "[\(orders.joined(separator: ","))]") }
            guard route.hasPrefix("POST") else { return (200, "[]") }
            await hold?.wait()
            guard status == 200 else { return (status, #"{"error":"busy"}"#) }
            let id = route.split(separator: "/").compactMap { Int($0) }.first ?? 0
            guard route.hasSuffix("/category") else { return (200, #"{"ok":true}"#) }
            spends.removeAll { $0 == id }
            return (200, "{\"txn\":\(Sample.txn(id, category: 2)),\"undo\":\(Sample.undo)}")
        }

        init(_ spends: Int...) {
            self.spends = spends
            server.handler = { [unowned self] route, _ in await reply(route) }
        }
    }

    private func loaded(_ inbox: Inbox) async -> (AppModel, ReviewQueue) {
        let app = inbox.server.app(), queue = ReviewQueue()
        await queue.load(from: app)
        return (app, queue)
    }

    @Test func loadsAllThreeListsOrNone() async {
        let inbox = Inbox(1), (_, queue) = await loaded(inbox)
        #expect(Self.lists.allSatisfy { list in inbox.server.calls.contains { $0.route == list } })
        #expect(queue.waiting.spends.map(\.id) == [1] && queue.waiting.orders.map(\.id) == [7])

        let broken = FakeServer { route, _ in route == Self.lists[2] ? (500, "{}") : (200, "[]") }, other = ReviewQueue()
        await other.load(from: broken.app())
        #expect(!other.isLoaded && other.loadFailed)
    }

    @Test func quickPicksLeaveAtOnceAndAreSavedInOrder() async {
        let inbox = Inbox(1, 2, 3), (app, queue) = await loaded(inbox), gate = Gate()
        inbox.hold = gate
        for txn in queue.waiting.spends { queue.file(txn, under: 2, in: app) }
        #expect(queue.waiting.spends.isEmpty && queue.isSaving)
        gate.open()
        #expect(await eventually { queue.outcomes.saved == 3 })
        #expect(inbox.server.writes.map(\.route) == (1...3).map { "POST /api/transactions/\($0)/category" })
        #expect(inbox.server.writes.allSatisfy { $0.body == ["category_id": .int(2), "learn": .bool(true)] })
        #expect(!queue.isSaving)
    }

    @Test func aListAskedForBeforeTheAnswerDoesNotBringTheCardBack() async {
        let inbox = Inbox(1, 2), slow = Gate()
        var isSlow = false
        let base = inbox.server.handler
        inbox.server.handler = { route, body in
            let reply = try await base(route, body)
            if isSlow, route == Self.lists[0] { await slow.wait() }
            return reply
        }
        let (app, queue) = await loaded(inbox)
        isSlow = true
        let old = Task { await queue.load(from: app) }
        #expect(await eventually { inbox.server.calls.count { $0.route == Self.lists[0] } == 2 })
        queue.file(queue.waiting.spends[0], under: 2, in: app)
        #expect(await eventually { queue.outcomes.saved == 1 })
        slow.open()
        await old.value
        #expect(queue.waiting.spends.map(\.id) == [2])

        // Undone on the server: a new list has it again.
        inbox.spends = [1, 2]
        isSlow = false
        app.refresh()
        await queue.load(from: app)
        #expect(queue.waiting.spends.map(\.id) == [1, 2])
    }

    @Test func aFailedAnswerBringsTheCardBackAndTheOthersStillGo() async {
        let inbox = Inbox(1, 2), (app, queue) = await loaded(inbox), spends = queue.waiting.spends
        inbox.status = 503
        queue.file(spends[0], under: 2, in: app)
        #expect(queue.waiting.spends.map(\.id) == [2])
        #expect(await eventually { queue.outcomes.failed == 1 })
        #expect(queue.waiting.spends.map(\.id) == [1, 2] && queue.failed == [.spend(1)] && app.toast?.tone == .failure)

        inbox.status = 200
        queue.file(spends[0], under: 2, in: app)
        #expect(queue.failed.isEmpty)
        #expect(await eventually { queue.outcomes.saved == 1 })
        #expect(app.toast?.message == "Corner Shop → , now and in future" && app.toast?.action?.label == "Undo")
    }

    @Test func aSpendThatIsGoneDoesNotComeBack() async {
        let inbox = Inbox(1), (app, queue) = await loaded(inbox)
        inbox.status = 404
        queue.file(queue.waiting.spends[0], under: 2, in: app)
        #expect(await eventually { queue.outcomes.failed == 1 })
        #expect(queue.waiting.spends.isEmpty && app.toast?.message == "This spend was deleted")
    }

    @Test func anUnknownShopTeachesNothing() async {
        let inbox = Inbox(), (app, queue) = await loaded(inbox)
        var txn = Sample.model(4, category: nil, needsReview: true)
        txn.merchantKey = "unknown"
        queue.file(txn, under: 2, in: app)
        #expect(await eventually { queue.outcomes.saved == 1 })
        #expect(inbox.server.writes.map(\.body) == [["category_id": .int(2), "learn": .bool(false)]])
        #expect(app.toast?.message.hasPrefix("Filed under") == true)
    }

    @Test func anOrderAnsweredElsewhereIsLeftAlone() async {
        let inbox = Inbox(), (app, queue) = await loaded(inbox), order = queue.waiting.orders[0]
        let candidate: Candidate = Sample.decode(#"{"id":3,"txn_at":"2026-12-20T09:00:00","amount_paise":25050,"merchant":"Corner Shop"}"#)
        inbox.orders = []
        queue.link(order, to: candidate, in: app)
        #expect(await eventually { queue.outcomes.failed == 1 })
        #expect(inbox.server.writes.isEmpty && app.toast?.message == "This order isn’t waiting any more")

        inbox.orders = [Self.order]
        queue.link(order, to: candidate, in: app)
        #expect(await eventually { queue.outcomes.saved == 1 })
        #expect(inbox.server.writes == [.init(route: "POST /api/orders/7/link", body: ["txn_id": .int(3)])])
        #expect(app.toast?.message == "Linked to Corner Shop")
    }

    @Test func saysHowFarASpendIsFromItsOrder() {
        let order: Order = Sample.decode(Self.order)
        func distance(_ date: String) -> String {
            (Sample.decode("{\"id\":3,\"txn_at\":\"\(date)\",\"amount_paise\":1,\"merchant\":\"x\"}") as Candidate).distance(from: order)
        }
        #expect(distance("2026-12-19T00:01:00") == "Same day" && distance("2026-12-20T00:01:00") == "1 day later" && distance("2026-12-16T23:00:00") == "3 days earlier")
    }
}
