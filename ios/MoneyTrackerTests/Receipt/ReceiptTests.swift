import SwiftUI
import Testing
@testable import MoneyTracker

@MainActor
struct ReceiptTests {
    private func lines(_ change: (inout Txn) -> Void) -> [ReceiptLine] {
        var txn = Sample.model()
        change(&txn)
        return ReceiptLine.of(txn)
    }

    private func line(_ name: String, _ change: (inout Txn) -> Void) -> ReceiptLine? { lines(change).first { $0.name == name } }

    @Test func aPlainSpend() {
        #expect(lines { _ in } == [
            ReceiptLine(name: "Date", text: "Sun, 20 Dec 2026", detail: "10:30 am"),
            ReceiptLine(name: "Paid with", text: "UPI", detail: "EXAMPLE ••1234"),
            ReceiptLine(name: "Type"),
            ReceiptLine(name: "Category from", text: "A guess"),
        ])
    }

    @Test func everythingThereIsToSay() {
        let all = lines {
            $0.label = "Dinner"
            $0.orderStore = "Example Kitchen"
            $0.note = "Shared"
            $0.refNo = "0001"
            $0.excludeReason = "marked by you"
        }
        #expect(all.map(\.name) == ["Date", "Paid with", "Shop", "Type", "Note", "Reference", "Category from"])
        #expect(all[2] == ReceiptLine(name: "Shop", text: "Example Kitchen", detail: "Billed as Corner Shop"))
        #expect(all[3].detail == "Marked by you")
    }

    @Test func theShopIsNotNamedTwice() {
        #expect(line("Shop") { $0.label = "Dinner"; $0.orderStore = "CORNER SHOP" } == ReceiptLine(name: "Shop", text: "CORNER SHOP"))
        #expect(line("Shop") { $0.label = "Dinner" } == ReceiptLine(name: "Shop", text: "Corner Shop"))
    }

    @Test func missingAndUnknownDetails() {
        #expect(line("Date") { $0.txnAt = "2026-12-20T12:00:00" }?.detail == nil)
        #expect(line("Paid with") { $0.instrument = nil } == nil)
        #expect(line("Paid with") { $0.instrument = "CC"; $0.bank = nil; $0.accountLast4 = nil } == ReceiptLine(name: "Paid with", text: "Credit card"))
        #expect(line("Paid with") { $0.instrument = "CHEQUE" }?.text == "CHEQUE")
        #expect(line("Category from") { $0.categorisedBy = "import" }?.text == "Import")
        #expect(line("Note") { $0.note = "" } == nil)
    }

    @Test func aSpendAddedByHand() {
        let names = lines { $0.source = .manual; $0.categorisedBy = "user" }.map(\.name)
        #expect(names.contains("Added by") && !names.contains("Category from"))
    }

    @Test func onlyACountedSpendWaitsForReview() {
        #expect(Sample.model(needsReview: true).isWaitingForReview)
        var duplicate = Sample.model(needsReview: true)
        duplicate.duplicateOf = 2
        #expect(!duplicate.isWaitingForReview)
    }

    @Test func theEmailIsCutShort() {
        let email = Email(id: "1", fromAddr: "", subject: "", receivedAt: "", parseStatus: "", bodyText: "\n  " + String(repeating: "a", count: 2000) + "\n")
        #expect(email.excerpt == String(repeating: "a", count: 1500))
    }

    @Test(arguments: [288.0, 370.0, 408.0])
    func thePaperHasWholeBitesOnlyAtTheBottom(width: Double) {
        let path = ReceiptPaper().path(in: CGRect(x: 0, y: 0, width: width, height: 200))
        let step = width / (width / 24).rounded()
        #expect(!path.contains(CGPoint(x: step / 2, y: 199)) && !path.contains(CGPoint(x: width - step / 2, y: 199)))
        #expect(path.contains(CGPoint(x: step, y: 199)) && path.contains(CGPoint(x: step / 2, y: 185)) && path.contains(CGPoint(x: width / 2, y: 1)))
        #expect(!path.contains(CGPoint(x: 1, y: 1)))
    }
}
