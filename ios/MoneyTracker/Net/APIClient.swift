import Foundation

nonisolated enum APIError: Error, Equatable {
    /// No answer at all.
    case connection(URLError)
    /// The server refused. `message` is its own explanation, or nil when the reply didn't come from Money Tracker.
    case server(status: Int, message: String?)
    /// An answer that isn't what Money Tracker sends.
    case unexpectedReply

    /// A 502, 503 or 504 comes from the proxy in front of a server that isn't running.
    var isUnreachable: Bool {
        switch self {
        case .connection: true
        case .server(let status, let message): message == nil && (502...504).contains(status)
        case .unexpectedReply: false
        }
    }

    var isNotFound: Bool {
        if case .server(404, .some) = self { true } else { false }
    }

    /// The request may have been carried out even though it failed here.
    var mayHaveBeenDone: Bool {
        switch self {
        case .connection(let error): !Self.neverSent.contains(error.code)
        case .server(let status, _): status == 502 || status == 504
        case .unexpectedReply: true
        }
    }

    private static let neverSent: Set<URLError.Code> = [
        .notConnectedToInternet, .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost, .dataNotAllowed, .internationalRoamingOff,
        .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot,
        .serverCertificateNotYetValid, .appTransportSecurityRequiresSecureConnection, .badURL, .unsupportedURL,
    ]
}

extension APIError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .server(_, .some(let message)): message.capitalisedFirst
        case _ where isUnreachable: "Can’t reach your server"
        case .server(let status, nil): "Your server answered with an error (\(status))"
        case .connection, .unexpectedReply: "Your server sent an answer this app doesn’t understand"
        }
    }
}

nonisolated struct APIClient: Sendable {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    let baseURL: URL
    var transport: Transport = Self.network

    static let network: Transport = { try await session.data(for: $0) }

    private static let session = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = longTimeout
        return URLSession(configuration: config)
    }()

    static let timeout: TimeInterval = 15
    /// Sync and re-read answer only when they are done, which takes minutes when a language model reads the emails.
    static let longTimeout: TimeInterval = 900

    // MARK: Spends

    func summary(month: String) async throws -> Summary { try await get("summary", query: ["month": month]) }
    func months() async throws -> [MonthTotal] { try await get("months") }
    func transactions(_ filter: TxnFilter = TxnFilter()) async throws -> [Txn] { try await get("transactions", query: filter.query) }
    func transaction(_ id: Int) async throws -> Txn { try await get("transactions", String(id)) }
    func create(_ new: NewTxn) async throws -> Txn { try await reply("POST", ["transactions"], body: .object(new.body)) }
    func update(_ id: Int, _ changes: TxnChanges) async throws -> Txn { try await reply("PATCH", ["transactions", String(id)], body: .object(changes.body)) }
    func delete(_ id: Int) async throws { try await send("DELETE", ["transactions", String(id)]) }
    func restore(_ id: Int) async throws -> Txn { try await reply("POST", ["transactions", String(id), "restore"]) }

    func recategorise(_ id: Int, to categoryId: Int, learn: Bool) async throws -> CategoryChange {
        try await reply("POST", ["transactions", String(id), "category"], body: .object(["category_id": .int(categoryId), "learn": .bool(learn)]))
    }

    func undoRecategorise(_ undo: JSONValue) async throws { try await send("POST", ["transactions", "category", "undo"], body: undo) }

    func merchants(matching text: String) async throws -> [MerchantSuggestion] { try await get("merchants", query: ["q": text]) }

    // MARK: Orders

    /// The order behind a spend, if there is one.
    func order(ofTransaction id: Int) async throws -> Order? { try await get("transactions", String(id), "order") }
    func orders(status: String = "unmatched") async throws -> [Order] { try await get("orders", query: ["status": status]) }
    func candidates(forOrder id: Int) async throws -> [Candidate] { try await get("orders", String(id), "candidates") }
    func linkOrder(_ id: Int, toTransaction txnId: Int) async throws { try await send("POST", ["orders", String(id), "link"], body: .object(["txn_id": .int(txnId)])) }
    func dismissOrder(_ id: Int) async throws { try await send("POST", ["orders", String(id), "dismiss"]) }
    func unlinkOrder(_ id: Int) async throws { try await send("POST", ["orders", String(id), "unlink"]) }

    /// Files one item, and every other order's item of that product. Returns all items of its order.
    @discardableResult
    func refileItem(_ id: Int, to categoryId: Int) async throws -> [OrderItem] {
        struct Reply: Decodable { var items: [OrderItem] }
        let reply: Reply = try await reply("PATCH", ["order-items", String(id)], body: .object(["category_id": .int(categoryId)]))
        return reply.items
    }

    // MARK: Emails

    func emails(status: String = "unparsed") async throws -> [EmailSummary] { try await get("emails", query: ["status": status]) }
    func email(_ id: String) async throws -> Email { try await get("emails", id) }
    func dismissEmail(_ id: String) async throws { try await send("POST", ["emails", id, "dismiss"]) }

    // MARK: Categories and rules

    func categories() async throws -> [Category] { try await get("categories") }

    func addCategory(name: String, icon: String, color: String) async throws -> Category {
        try await reply("POST", ["categories"], body: .object(["name": .string(name), "icon": .string(icon), "color": .string(color)]))
    }

    func updateCategory(_ id: Int, name: String? = nil, icon: String? = nil, color: String? = nil, archived: Bool? = nil, sort: Int? = nil) async throws -> Category {
        let body: [String: JSONValue?] = [
            "name": name.map(JSONValue.string),
            "icon": icon.map(JSONValue.string),
            "color": color.map(JSONValue.string),
            "archived": archived.map(JSONValue.bool),
            "sort": sort.map(JSONValue.int),
        ]
        return try await reply("PATCH", ["categories", String(id)], body: .object(body.compactMapValues { $0 }))
    }

    func rules() async throws -> [Rule] { try await get("rules") }
    func forgetRule(_ merchantKey: String) async throws { try await send("DELETE", ["rules", merchantKey]) }

    // MARK: Server

    func status(timeout: TimeInterval = Self.timeout) async throws -> Status { try await reply("GET", ["status"], timeout: timeout) }
    func sync() async throws -> SyncResult { try await reply("POST", ["sync"], timeout: Self.longTimeout) }

    /// Reads stored emails again. Returns how many ended up as what, by name.
    func reread(onlyUnparsed: Bool = false) async throws -> [String: Int] {
        try await reply("POST", ["reparse"], body: .object(["scope": .string(onlyUnparsed ? "unparsed" : "all")]), timeout: Self.longTimeout)
    }

    private struct Settings: Decodable { var ownAccounts: [String] }

    func ownAccounts() async throws -> [String] {
        let settings: Settings = try await get("settings")
        return settings.ownAccounts
    }

    /// Returns the list as saved, trimmed and without empty lines.
    @discardableResult
    func setOwnAccounts(_ accounts: [String]) async throws -> [String] {
        let settings: Settings = try await reply("PUT", ["settings"], body: .object(["ownAccounts": .array(accounts.map(JSONValue.string))]))
        return settings.ownAccounts
    }

    // MARK: Plumbing

    private func get<Reply: Decodable & Sendable>(_ path: String..., query: [String: String] = [:]) async throws -> Reply {
        try await reply("GET", path, query: query)
    }

    @concurrent
    private func reply<Reply: Decodable & Sendable>(
        _ method: String, _ path: [String], query: [String: String] = [:], body: JSONValue? = nil, timeout: TimeInterval = Self.timeout
    ) async throws -> Reply {
        let data = try await send(method, path, query: query, body: body, timeout: timeout)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode(Reply.self, from: data)
        } catch {
            throw APIError.unexpectedReply
        }
    }

    @discardableResult
    private func send(
        _ method: String, _ path: [String], query: [String: String] = [:], body: JSONValue? = nil, timeout: TimeInterval = Self.timeout
    ) async throws -> Data {
        var request = URLRequest(url: url(path, query), timeoutInterval: timeout)
        request.httpMethod = method
        // Fastify rejects a POST that has a content type and no body, or a form's content type.
        if let body = body ?? (method == "POST" ? .object([:]) : nil) {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let data: Data, response: URLResponse
        do {
            (data, response) = try await transport(request)
        } catch let error as URLError {
            throw error.code == .cancelled ? CancellationError() : APIError.connection(error)
        }
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw APIError.unexpectedReply }
        guard (200..<300).contains(status) else {
            struct Refusal: Decodable { var error: String; var message: String? }
            let refusal = try? JSONDecoder().decode(Refusal.self, from: data)
            throw APIError.server(status: status, message: refusal?.message ?? refusal?.error)
        }
        return data
    }

    private func url(_ path: [String], _ query: [String: String]) -> URL {
        var url = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        let base = url.percentEncodedPath.hasSuffix("/") ? String(url.percentEncodedPath.dropLast()) : url.percentEncodedPath
        url.percentEncodedPath = base + (["api"] + path).map { "/" + escape($0) }.joined()
        if !query.isEmpty {
            url.percentEncodedQuery = query.sorted { $0.key < $1.key }.map { "\(escape($0.key))=\(escape($0.value))" }.joined(separator: "&")
        }
        return url.url!
    }

    private func escape(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: Self.unreserved)!
    }

    /// Email ids hold "/" and "+", which URLComponents leaves alone.
    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
