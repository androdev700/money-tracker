/// What Activity shows. Until the filter asked for has loaded this is the last one that did, so its count and total always belong to its rows.
nonisolated struct ActivityPage: Equatable, Sendable {
    /// The most the server sends. It stops at 500 unless asked for more.
    static let limit = 2000

    let filter: TxnFilter
    let groups: [DayGroup]
    let count: Int
    /// Whether there may be older ones that the server left out.
    let isFull: Bool
    /// Nil when some of the rows aren't in the totals, or some that are weren't sent.
    let total: Int?

    init(filter: TxnFilter, txns: [Txn]) {
        self.filter = filter
        count = txns.count
        isFull = count >= Self.limit
        var groups = DayGroup.groups(txns)
        if isFull { groups[groups.count - 1].isCutShort = true }
        self.groups = groups
        total = !txns.isEmpty && !isFull && [.counted, .refund].contains(filter.kind) ? txns.netTotal : nil
    }

    /// "12 transactions · ₹4,520.50", or "Latest 2000 transactions"
    var title: String { [(isFull ? "Latest " : "") + Labels.plural(count, "transaction"), total.map(Money.signedExact)].compactMap(\.self).joined(separator: " · ") }
}

nonisolated extension TxnFilter {
    var isActive: Bool { self != TxnFilter() }
}

nonisolated extension TxnFilter.Kind {
    static let choices: [TxnFilter.Kind] = [.counted, .refund, .excluded, .duplicate, .all]

    var title: String {
        switch self {
        case .counted: "Counted"
        case .refund: "Refunds"
        case .excluded: "Not counted"
        case .duplicate: "Duplicates"
        case .all: "Everything"
        }
    }

    var detail: String {
        switch self {
        case .counted: "Spends and refunds in your totals"
        case .refund: "Money back that nets off spend"
        case .excluded: "Card bills, own transfers, wallet top-ups"
        case .duplicate: "Second alerts for a spend already counted"
        case .all: "All of the above"
        }
    }
}

nonisolated extension Txn.Source {
    var title: String { self == .email ? "Email" : "You" }
    var detail: String { self == .email ? "Read from your bank and payment emails" : "Added by hand" }
}
