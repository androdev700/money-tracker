import Foundation

nonisolated enum CategoryFilter: Hashable, Sendable {
    case uncategorised
    case id(Int)
}

/// What to list. The Activity screen's filters are one of these.
nonisolated struct TxnFilter: Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable { case counted, refund, excluded, duplicate, all }

    /// YYYY-MM, or nil for all time.
    var month: String?
    var category: CategoryFilter?
    var kind = Kind.counted
    var source: Txn.Source?
    var search = ""
    var needsReview = false
    var limit: Int?

    static let waitingForReview = TxnFilter(kind: .all, needsReview: true)

    var query: [String: String] {
        var query = ["kind": kind.rawValue]
        query["month"] = month
        query["source"] = source?.rawValue
        switch category {
        case .uncategorised: query["category"] = "none"
        case .id(let id): query["category"] = String(id)
        case nil: break
        }
        if !search.isEmpty { query["q"] = search }
        if needsReview { query["review"] = "1" }
        query["limit"] = limit.map { String($0) }
        return query
    }
}

nonisolated struct NewTxn: Equatable, Sendable {
    /// Local time, YYYY-MM-DDTHH:MM.
    var txnAt: String
    var amountPaise: Int
    var merchant: String
    var categoryId: Int?
    var note: String?
    var kind = Txn.Kind.spend
    var emailId: String?
    var orderId: Int?

    var body: [String: JSONValue] {
        [
            "txn_at": .string(txnAt),
            "amount_paise": .int(amountPaise),
            "merchant": .string(merchant),
            "category_id": categoryId.map(JSONValue.int) ?? .null,
            "note": note.map(JSONValue.string) ?? .null,
            "kind": .string(kind.rawValue),
            "email_id": emailId.map(JSONValue.string),
            "order_id": orderId.map(JSONValue.int),
        ].compactMapValues { $0 }
    }
}

nonisolated enum Change<Value: Equatable & Sendable>: Equatable, Sendable {
    case keep
    case clear
    case set(Value)

    /// Replaces what is there, where nil means none.
    init(_ value: Value?) { self = value.map(Change.set) ?? .clear }

    func json(_ wrap: (Value) -> JSONValue) -> JSONValue? {
        switch self {
        case .keep: nil
        case .clear: .null
        case .set(let value): wrap(value)
        }
    }
}

/// An edit of a spend. Whatever is left out stays as it is.
nonisolated struct TxnChanges: Equatable, Sendable {
    var txnAt: String?
    var amountPaise: Int?
    var merchant: String?
    var kind: Txn.Kind?
    var categoryId = Change<Int>.keep
    var note = Change<String>.keep
    /// Uses the new category for all of this merchant's spends, past and future.
    var learn = false
    var notDuplicate = false

    var body: [String: JSONValue] {
        [
            "txn_at": txnAt.map(JSONValue.string),
            "amount_paise": amountPaise.map(JSONValue.int),
            "merchant": merchant.map(JSONValue.string),
            "kind": kind.map { .string($0.rawValue) },
            "category_id": categoryId.json(JSONValue.int),
            "note": note.json(JSONValue.string),
            "apply_to_merchant": learn ? .bool(true) : nil,
            "not_duplicate": notDuplicate ? .bool(true) : nil,
        ].compactMapValues { $0 }
    }
}

nonisolated enum JSONValue: Codable, Hashable, Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() { self = .null }
        else if let bool = try? value.decode(Bool.self) { self = .bool(bool) }
        else if let int = try? value.decode(Int.self) { self = .int(int) }
        else if let double = try? value.decode(Double.self) { self = .double(double) }
        else if let string = try? value.decode(String.self) { self = .string(string) }
        else if let array = try? value.decode([JSONValue].self) { self = .array(array) }
        else { self = .object(try value.decode([String: JSONValue].self)) }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }
}
