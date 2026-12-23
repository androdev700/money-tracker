/// What Activity shows. Until the filter asked for has loaded this is the last one that did, so its count and total always belong to its rows.
nonisolated struct ActivityPage: Equatable, Sendable {
    let filter: TxnFilter
    let groups: [DayGroup]
    let count: Int
    /// Nil when some of the rows aren't in the totals.
    let total: Int?

    init(filter: TxnFilter, txns: [Txn]) {
        self.filter = filter
        groups = DayGroup.groups(txns)
        count = txns.count
        total = !txns.isEmpty && [.counted, .refund].contains(filter.kind) ? txns.netTotal : nil
    }

    /// "12 transactions · ₹4,520.50"
    var title: String { [Labels.plural(count, "transaction"), total.map(Money.signedExact)].compactMap(\.self).joined(separator: " · ") }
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
