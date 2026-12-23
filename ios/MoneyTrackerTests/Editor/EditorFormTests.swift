import Foundation
import Testing
@testable import MoneyTracker

@MainActor
struct EditorFormTests {
    /// 01:10 on the 24th in India.
    private let now = try! Date("2026-12-23T19:40:00Z", strategy: .iso8601)

    private func form(_ draft: EditorDraft = EditorDraft(), _ change: (inout EditorForm) -> Void = { _ in }) -> EditorForm {
        var form = EditorForm(draft, now: now)
        change(&form)
        return form
    }

    private func editing(_ change: (inout Txn) -> Void = { _ in }) -> EditorDraft {
        var txn = Sample.model()
        txn.txnAt = "2026-12-20T10:30:41"
        change(&txn)
        return EditorDraft(editing: txn)
    }

    private func suggestion(_ merchant: String, category: Int? = nil) -> MerchantSuggestion { MerchantSuggestion(merchant: merchant, uses: 1, categoryId: category) }

    @Test func aNewSpendStartsNowInIndia() {
        let new = form()
        #expect(new.when == "2026-12-24T01:10" && new.amount.isEmpty && new.kinds == [.spend, .refund])
    }

    @Test func whatIsMissing() {
        #expect(form().problem == .init(message: "Enter an amount", field: .amount))
        #expect(form { $0.amount = "0."; $0.merchant = "Shop" }.problem?.field == .amount)
        #expect(form { $0.amount = "5"; $0.merchant = "  " }.problem == .init(message: "Enter where you spent it", field: .merchant))
        #expect(form().newTxn == nil)
    }

    @Test func aNewSpend() {
        var draft = EditorDraft()
        draft.orderId = 8
        draft.txnAt = "2026-12-11T21:30:00"
        let new = form(draft) { $0.amount = "1,129.05"; $0.merchant = " Corner Shop "; $0.note = "  "; $0.kind = .refund; $0.categoryId = 3 }
        #expect(new.newTxn == NewTxn(txnAt: "2026-12-11T21:30", amountPaise: 112905, merchant: "Corner Shop", categoryId: 3, note: nil, kind: .refund, orderId: 8))
    }

    @Test func onlyWhatChangedIsSentAndTheCategory() {
        let draft = editing { $0.note = "Old"; $0.kind = .excluded }
        #expect(form(draft).changes(to: draft.txn!) == TxnChanges(categoryId: .set(1)))
        let changed = form(draft) { $0.amount = "99.99"; $0.merchant = "Other"; $0.when = "2026-12-21T10:30"; $0.kind = .spend; $0.note = " " }
        #expect(changed.changes(to: draft.txn!) == TxnChanges(
            txnAt: "2026-12-21T10:30", amountPaise: 9999, merchant: "Other", kind: .spend, categoryId: .set(1), note: .clear
        ))
    }

    @Test func alwaysUseIsOfferedOnceTheCategoryOfASavedSpendChanges() {
        let draft = editing()
        #expect(!form(draft).canLearn && form(draft) { $0.categoryId = 2 }.canLearn)
        #expect(!form(draft) { $0.categoryId = 2; $0.kind = .excluded }.canLearn)
        #expect(!form(editing { $0.merchantKey = "unknown" }) { $0.categoryId = 2 }.canLearn)
        #expect(!form { $0.categoryId = 2 }.canLearn)
        #expect(form(draft) { $0.categoryId = 2; $0.learn = true }.changes(to: draft.txn!).learn)
        #expect(!form(draft) { $0.learn = true }.changes(to: draft.txn!).learn)
    }

    @Test func closingAsksOnlyWhenSomethingWouldBeLost() {
        let start = form(editing { $0.note = "Old" })
        func differs(_ change: (inout EditorForm) -> Void) -> Bool {
            var changed = start
            change(&changed)
            return changed.differs(from: start)
        }
        #expect(!differs { $0.amount = "250.50" } && !differs { $0.merchant += " " } && !differs { $0.learn = true })
        #expect(differs { $0.amount = "250" } && differs { $0.note = "" } && differs { $0.kind = .refund } && differs { $0.categoryId = 2 })
        #expect(differs { $0.when = "2026-12-21T10:30" })
    }

    @Test func pickingAShopKeepsACategoryThatIsAlreadyPicked() {
        #expect(form { $0.pick(suggestion("Cafe", category: 1)) }.categoryId == 1)
        #expect(form { $0.categoryId = 2; $0.pick(suggestion("Cafe", category: 1)) }.categoryId == 2)
    }

    @Test func suggestionsForEarlierTextAreLeftOut() {
        let all = ["Corner Cafe", "Corner Tea Stall", "Metro"].map { suggestion($0) }
        #expect(form().matching(all).count == 3)
        #expect(form { $0.merchant = " corner" }.matching(all).map(\.merchant) == ["Corner Cafe", "Corner Tea Stall"])
        #expect(form { $0.merchant = "corner cafe" }.matching(all).isEmpty)
        #expect(form().matching((1...6).map { suggestion("Shop \($0)") }).count == 5)
    }

    @Test func textStopsAtTheServersLimit() {
        #expect(form { $0.merchant = String(repeating: "a", count: 90) }.merchant.count == 80)
        #expect(form { $0.merchant = String(repeating: "a", count: 80); $0.merchant = "b" + $0.merchant }.merchant.first == "a")
        let long = String(repeating: "a", count: 90)
        #expect(form(editing { $0.merchant = long }) { $0.merchant.removeLast() }.merchant.count == 89)
    }

    @Test func theFormSavesOverTheAPI() async throws {
        let server = FakeServer { route, _ in (200, route.hasPrefix("PATCH") ? Sample.txn() : "[]") }
        let app = server.app()
        let draft = editing { $0.note = "Old" }
        try await app.spends.save(draft.txn!, form(draft) { $0.note = "" }.changes(to: draft.txn!))
        #expect(server.writes == [.init(route: "PATCH /api/transactions/1", body: ["note": .null, "category_id": .int(1)])])
    }
}
