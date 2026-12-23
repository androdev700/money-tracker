import SwiftUI
import Testing
@testable import MoneyTracker

struct ActivityPageTests {
    @Test func countsAndAddsUpItsRows() {
        let refund = LogicSamples.txn(2, at: "2026-10-12T09:00:00", paise: 2550, kind: .refund)
        let page = ActivityPage(filter: TxnFilter(), txns: [LogicSamples.txn(1, paise: 10_000), refund])
        #expect(page.title == "2 transactions · ₹74.50" && page.groups.count == 2)
        #expect(ActivityPage(filter: TxnFilter(kind: .refund), txns: [refund]).title == "1 transaction · −₹25.50")
    }

    @Test func hasNoTotalWhereItWouldMeanNothing() {
        #expect(ActivityPage(filter: TxnFilter(kind: .all), txns: [LogicSamples.txn(1)]).title == "1 transaction")
        #expect(ActivityPage(filter: TxnFilter(), txns: []).title == "0 transactions")
    }

    @Test func hasNoTotalWhenTheServerLeftSomeOut() {
        let older = LogicSamples.txn(1, at: "2026-10-12T09:00:00")
        let latest = (2...ActivityPage.limit).map { LogicSamples.txn($0) }
        let page = ActivityPage(filter: TxnFilter(), txns: latest + [older])
        #expect(page.title == "Latest 2000 transactions" && page.total == nil)
        #expect(page.groups.map { $0.total != nil } == [true, false])
        #expect(ActivityPage(filter: TxnFilter(), txns: latest).total != nil)
    }

    @Test func anyFilterCanBeCleared() {
        #expect(!TxnFilter().isActive)
        let filters = [TxnFilter(month: "2026-10"), TxnFilter(category: .uncategorised), TxnFilter(kind: .all), TxnFilter(source: .manual), TxnFilter(search: "tea")]
        for filter in filters { #expect(filter.isActive) }
    }
}

@MainActor
struct SpendRowTests {
    @Test func canHaveNothingUnderItsName() {
        let txn = Txn(id: 1, source: .email, txnAt: "2026-10-13T12:00:00", amountPaise: 100, merchant: "Corner Shop", merchantKey: "cornershop",
                      categoryId: 1, kind: .spend, needsReview: false, userEdited: false, categoryName: "")
        #expect(ImageRenderer(content: SpendRow(txn: txn).environment(FakeServer().app())).uiImage != nil)
    }
}

@MainActor
struct ActivityLoaderTests {
    private func searches(_ server: FakeServer) -> [String] { server.calls.compactMap { $0.route.split(separator: "&q=").dropFirst().first.map(String.init) } }

    @Test func asksForMoreThanTheServerSendsByItself() async {
        let server = FakeServer()
        await ActivityLoader().load(TxnFilter(month: "2026-10", category: .id(3), kind: .refund, source: .email), from: server.app())
        #expect(server.calls.contains { $0.route == "GET /api/transactions?category=3&kind=refund&limit=2000&month=2026-10&source=email" })
    }

    @Test func waitsForAPauseInTyping() async {
        let server = FakeServer(), app = server.app(), loader = ActivityLoader()
        await loader.load(TxnFilter(), from: app)
        let typing = Task { await loader.load(TxnFilter(search: "te"), from: app) }
        typing.cancel()
        await typing.value
        #expect(searches(server) == [])

        let start = ContinuousClock.now
        await loader.load(TxnFilter(search: "tea"), from: app)
        #expect(ContinuousClock.now - start >= ActivityLoader.typingPause)
        #expect(searches(server) == ["tea"] && loader.page?.filter.search == "tea")
    }

    @Test func aLateReplyDoesNotReplaceANewerOne() async {
        let gate = Gate(), server = FakeServer { route, _ in
            if route.contains("kind=all") { await gate.wait() }
            return (200, "[\(Sample.txn(route.contains("kind=all") ? 1 : 2))]")
        }
        let app = server.app(), loader = ActivityLoader()
        let slow = Task { await loader.load(TxnFilter(kind: .all), from: app) }
        #expect(await eventually { server.calls.contains { $0.route.contains("kind=all") } })
        slow.cancel()
        await loader.load(TxnFilter(kind: .refund), from: app)
        gate.open()
        await slow.value
        #expect(loader.page?.filter.kind == .refund && loader.page?.groups.first?.txns.first?.id == 2)
    }

    @Test func keepsTheOldRowsUntilTheNewOnesArrive() async {
        let server = FakeServer { _, _ in (200, "[\(Sample.txn())]") }, app = server.app(), loader = ActivityLoader()
        #expect(!loader.isStale(TxnFilter()))
        await loader.load(TxnFilter(), from: app)
        #expect(!loader.isStale(TxnFilter()) && loader.isStale(TxnFilter(kind: .all)) && loader.page?.count == 1)
    }

    @Test func aFailureOnlyShowsWhereThereIsNothingElseToShow() async {
        var status = 500
        let server = FakeServer { _, _ in (status, status == 200 ? "[\(Sample.txn())]" : #"{"error":"busy"}"#) }
        let app = server.app(), loader = ActivityLoader(), refunds = TxnFilter(kind: .refund)
        await loader.load(TxnFilter(), from: app)
        #expect(loader.hasFailed(TxnFilter()))

        status = 200
        await loader.load(TxnFilter(), from: app)
        #expect(!loader.hasFailed(TxnFilter()) && loader.page?.count == 1)

        status = 500
        await loader.load(TxnFilter(), from: app)
        await loader.load(refunds, from: app)
        #expect(!loader.hasFailed(TxnFilter()) && loader.hasFailed(refunds) && loader.page?.count == 1)
    }

    @Test func anUnchangedReplyChangesNothing() async {
        let server = FakeServer { _, _ in (200, "[\(Sample.txn())]") }, app = server.app(), loader = ActivityLoader()
        await loader.load(TxnFilter(), from: app)
        await loader.load(TxnFilter(), from: app)
        #expect(loader.changes == 1)
    }
}
