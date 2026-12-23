import Foundation

/// What is filled in, and what it means to the server.
struct EditorForm: Equatable {
    enum Field { case amount, merchant, note }

    struct Problem: Equatable {
        var message: String
        var field: Field
    }

    let draft: EditorDraft
    var amount: String
    var merchant: String { didSet { merchant = Self.limited(merchant, from: oldValue, to: 80) } }
    /// Local time, YYYY-MM-DDTHH:MM.
    var when: String
    var categoryId: Int?
    var kind: Txn.Kind
    var note: String { didSet { note = Self.limited(note, from: oldValue, to: 500) } }
    /// Only counts while `canLearn`.
    var learn = false

    init(_ draft: EditorDraft, now: Date) {
        self.draft = draft
        amount = draft.amountPaise.map(AmountInput.text(paise:)) ?? ""
        merchant = draft.merchant
        when = draft.txnAt.map { String($0.prefix(16)) } ?? IST.serverDate(now)
        categoryId = draft.categoryId
        kind = draft.txn?.kind ?? .spend
        note = draft.txn?.note ?? ""
    }

    var isNew: Bool { draft.txn == nil }
    var kinds: [Txn.Kind] { isNew ? [.spend, .refund] : Txn.Kind.allCases }
    var day: String { String(when.prefix(10)) }

    /// "Always use for" is offered once the category of a saved spend changes.
    var canLearn: Bool {
        guard var txn = draft.txn, let categoryId, categoryId != txn.categoryId else { return false }
        txn.kind = kind
        return txn.canLearn
    }

    var problem: Problem? {
        if AmountInput.paise(amount) == nil { return Problem(message: "Enter an amount", field: .amount) }
        if merchant.trimmed.isEmpty { return Problem(message: "Enter where you spent it", field: .merchant) }
        return nil
    }

    /// Whether closing would lose something.
    func differs(from other: EditorForm) -> Bool {
        AmountInput.paise(amount) != AmountInput.paise(other.amount) || merchant.trimmed != other.merchant.trimmed || when != other.when
            || categoryId != other.categoryId || kind != other.kind || note.trimmed != other.note.trimmed
    }

    mutating func pick(_ suggestion: MerchantSuggestion) {
        merchant = suggestion.merchant
        if categoryId == nil { categoryId = suggestion.categoryId }
    }

    /// The ones that still match what is typed, because an answer can be about earlier text.
    func matching(_ suggestions: [MerchantSuggestion]) -> [MerchantSuggestion] {
        let typed = merchant.trimmed.lowercased()
        return Array(suggestions.filter {
            let name = $0.merchant.lowercased()
            return name != typed && (typed.isEmpty || name.contains(typed))
        }.prefix(5))
    }

    /// Nil while there is a `problem`.
    var newTxn: NewTxn? {
        guard problem == nil, let paise = AmountInput.paise(amount) else { return nil }
        return NewTxn(
            txnAt: when, amountPaise: paise, merchant: merchant.trimmed, categoryId: categoryId, note: note.trimmed.nilIfEmpty, kind: kind,
            emailId: draft.emailId, orderId: draft.orderId
        )
    }

    /// Leaves out what is the same, or saving would drop the seconds of the time and the reason a spend isn't counted.
    /// The category always goes along: saving a guessed one confirms it.
    func changes(to txn: Txn) -> TxnChanges {
        let paise = AmountInput.paise(amount), merchant = merchant.trimmed, note = note.trimmed.nilIfEmpty
        return TxnChanges(
            txnAt: when == txn.txnAt.prefix(16) ? nil : when,
            amountPaise: paise == txn.amountPaise ? nil : paise,
            merchant: merchant == txn.merchant ? nil : merchant,
            kind: kind == txn.kind ? nil : kind,
            categoryId: Change(categoryId),
            note: note == txn.note?.trimmed.nilIfEmpty ? .keep : Change(note),
            learn: canLearn && learn
        )
    }

    /// The server counts code points. A text that was already too long can still be made shorter.
    private static func limited(_ text: String, from old: String, to limit: Int) -> String {
        guard text.unicodeScalars.count > limit, text.unicodeScalars.count > old.unicodeScalars.count else { return text }
        if old.unicodeScalars.count >= limit { return old }
        var cut = text
        while cut.unicodeScalars.count > limit { cut.removeLast() }
        return cut
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
