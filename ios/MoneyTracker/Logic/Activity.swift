nonisolated extension Txn {
    /// Whether it is in the totals: "Not spend" and duplicates are not.
    var isCounted: Bool { kind != .excluded && duplicateOf == nil }
    var isWaitingForReview: Bool { needsReview && isCounted }
    /// Refunds are below zero.
    var signedPaise: Int { kind == .refund ? -amountPaise : amountPaise }
    /// "2026-10-14"
    var day: String { String(txnAt.prefix(10)) }
}

nonisolated extension [Txn] {
    var netTotal: Int { filter(\.isCounted).reduce(0) { $0 + $1.signedPaise } }
}

/// One day's heading and rows in Activity.
nonisolated struct DayGroup: Identifiable, Equatable, Sendable {
    let day: String
    var txns: [Txn]
    /// Whether the list goes on after these, maybe on the same day.
    var isCutShort = false

    var id: String { day }
    /// Nil when nothing that day counts, or some of it is missing, so the heading shows no total. Format it with `Money.signedExact`.
    var total: Int? { !isCutShort && txns.contains(where: \.isCounted) ? txns.netTotal : nil }

    /// Days in the order they first appear.
    static func groups(_ txns: [Txn]) -> [DayGroup] {
        var groups: [DayGroup] = []
        var index: [String: Int] = [:]
        for txn in txns {
            if let at = index[txn.day] {
                groups[at].txns.append(txn)
            } else {
                index[txn.day] = groups.count
                groups.append(DayGroup(day: txn.day, txns: [txn]))
            }
        }
        return groups
    }
}
