import Foundation

// Every reply of the server. Keys arrive in snake_case and are matched by the decoder in APIClient.

nonisolated struct Category: Decodable, Identifiable, Hashable, Sendable {
    var id: Int
    var name: String
    var icon: String
    var color: String
    var sort: Int
    var archived: Bool

    var title: String { name.capitalisedFirst }
}

nonisolated struct Txn: Decodable, Identifiable, Hashable, Sendable {
    enum Kind: String, Decodable, CaseIterable, Sendable { case spend, refund, excluded }
    enum Source: String, Decodable, CaseIterable, Sendable { case email, manual }

    var id: Int
    var emailId: String?
    var source: Source
    var txnAt: String
    var amountPaise: Int
    var merchant: String
    var merchantKey: String
    var categoryId: Int?
    var kind: Kind
    var excludeReason: String?
    var instrument: String?
    var bank: String?
    var accountLast4: String?
    var refNo: String?
    var note: String?
    var categorisedBy: String?
    var needsReview: Bool
    var userEdited: Bool
    var duplicateOf: Int?
    var categoryName: String?
    var categoryIcon: String?
    var categoryColor: String?
    var label: String?
    var orderId: Int?
    var orderStore: String?

    var title: String { label ?? merchant }
    /// Whether "Always use for this merchant" means anything here.
    var canLearn: Bool { merchantKey != "unknown" && kind != .excluded }
}

nonisolated struct Summary: Decodable, Equatable, Sendable {
    struct CategoryTotal: Decodable, Identifiable, Hashable, Sendable {
        var categoryId: Int?
        var name: String?
        var icon: String?
        var color: String?
        var total: Int
        var count: Int
        var id: Int? { categoryId }
    }

    struct DayTotal: Decodable, Identifiable, Hashable, Sendable {
        var day: String
        var total: Int
        var id: String { day }
    }

    var month: String
    var total: Int
    var prevTotal: Int
    /// Last month up to the same day. Only for the current month.
    var prevToDate: Int?
    var byCategory: [CategoryTotal]
    var byDay: [DayTotal]
    var excludedCount: Int
    var reviewCount: Int
}

nonisolated struct MonthTotal: Decodable, Identifiable, Hashable, Sendable {
    var month: String
    var total: Int
    var count: Int
    var id: String { month }
}

nonisolated struct MerchantSuggestion: Decodable, Identifiable, Hashable, Sendable {
    var merchant: String
    var uses: Int
    var categoryId: Int?
    var id: String { merchant }
}

nonisolated struct CategoryChange: Decodable, Sendable {
    var txn: Txn
    /// Goes back to the server exactly as it came.
    var undo: JSONValue
}

nonisolated struct Status: Decodable, Equatable, Sendable {
    struct Gmail: Decodable, Equatable, Sendable {
        var configured: Bool
        var user: String
        var label: String
    }

    struct Ollama: Decodable, Equatable, Sendable {
        var enabled: Bool
        var available: Bool
        var model: String
    }

    var lastSync: SyncResult?
    var syncing: Bool
    var gmail: Gmail
    var ollama: Ollama
    var reviewCount: Int
    var unparsedCount: Int
    var unmatchedOrders: Int

    var waiting: Int { reviewCount + unparsedCount + unmatchedOrders }
}

/// A sync that failed is still a normal reply: `ok` is false and `error` says why.
nonisolated struct SyncResult: Decodable, Equatable, Sendable {
    /// UTC, unlike the dates of spends.
    var at: String
    var ok: Bool
    var fetched: Int?
    var counts: [String: Int]?
    var orders: [String: Int]?
    var ordersError: String?
    var error: String?
}

nonisolated struct Rule: Decodable, Identifiable, Hashable, Sendable {
    var merchantKey: String
    var displayName: String?
    var categoryId: Int
    var categoryName: String
    var categoryIcon: String
    var txnCount: Int
    var id: String { merchantKey }
}

nonisolated struct EmailSummary: Decodable, Identifiable, Hashable, Sendable {
    var id: String
    var fromAddr: String
    var subject: String
    var receivedAt: String
    var parseStatus: String
    var parser: String?
    var error: String?
    var snippet: String
}

nonisolated struct Email: Decodable, Identifiable, Hashable, Sendable {
    var id: String
    var fromAddr: String
    var subject: String
    var receivedAt: String
    var parseStatus: String
    var parser: String?
    var error: String?
    var bodyText: String
}

nonisolated struct OrderItem: Decodable, Identifiable, Hashable, Sendable {
    var id: Int
    var name: String
    var qty: Int
    var pricePaise: Int?
    var categoryId: Int?
    var categorisedBy: String?
    var categoryName: String?
    var categoryIcon: String?
    var categoryColor: String?
}

nonisolated struct Order: Decodable, Identifiable, Hashable, Sendable {
    enum Kind: String, Decodable, Sendable { case food, grocery, retail }

    struct Suggestion: Decodable, Hashable, Sendable {
        var label: String?
        var categoryId: Int?
    }

    var id: Int
    var source: String
    var store: String?
    var orderedAt: String
    var totalPaise: Int
    var kind: Kind
    var txnId: Int?
    var status: String
    var extractedBy: String
    var items: [OrderItem]
    /// Only in the list of orders, not on a spend's own order.
    var suggested: Suggestion?

    var storeName: String { store ?? source.capitalisedFirst }
}

/// A spend that an order could belong to.
nonisolated struct Candidate: Decodable, Identifiable, Hashable, Sendable {
    var id: Int
    var txnAt: String
    var amountPaise: Int
    var merchant: String
    var label: String?
    var categoryIcon: String?
    var categoryColor: String?
    var categoryName: String?

    var title: String { label ?? merchant }
}

nonisolated extension KeyedDecodingContainer {
    /// SQLite has no booleans, so the server sends 0 and 1 for those that come from a table. The decoders made by the compiler use this too.
    func decode(_ type: Bool.Type, forKey key: Key) throws -> Bool {
        if let number = try? decode(Int.self, forKey: key) { return number != 0 }
        return try superDecoder(forKey: key).singleValueContainer().decode(Bool.self)
    }
}

nonisolated extension String {
    var capitalisedFirst: String { prefix(1).uppercased() + dropFirst() }
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nonEmpty: String? { isEmpty ? nil : self }
}
