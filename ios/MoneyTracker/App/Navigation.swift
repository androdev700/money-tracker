import Foundation

/// A screen pushed on top of a tab.
enum Screen: Hashable {
    case receipt(Int)
    case settings
}

/// What the editor opens with. A new spend may come from an order or from an email we couldn't read.
struct EditorDraft: Identifiable, Equatable {
    let id = UUID()
    /// The spend being edited, or nil for a new one.
    var txn: Txn?
    var amountPaise: Int?
    var merchant = ""
    /// Local time, or nil for now.
    var txnAt: String?
    var categoryId: Int?
    var orderId: Int?
    var emailId: String?

    init() {}

    init(editing txn: Txn) {
        self.txn = txn
        amountPaise = txn.amountPaise
        merchant = txn.merchant
        txnAt = txn.txnAt
        categoryId = txn.categoryId
    }

    init(from order: Order) {
        amountPaise = order.totalPaise
        merchant = order.storeName
        txnAt = order.orderedAt
        categoryId = order.suggested?.categoryId
        orderId = order.id
    }

    init(from email: EmailSummary) {
        emailId = email.id
        txnAt = email.receivedAt
    }
}

struct Toast: Identifiable {
    enum Tone { case normal, failure }

    struct Action {
        var label: String
        var run: () async -> Void
    }

    let id = UUID()
    var message: String
    var tone = Tone.normal
    var action: Action?
}
