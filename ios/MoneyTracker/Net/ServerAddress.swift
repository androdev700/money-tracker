import Foundation

/// The server's base URL, made from whatever was typed or pasted. Never ends in a slash.
nonisolated struct ServerAddress: Hashable, Sendable {
    struct Invalid: LocalizedError {
        var errorDescription: String? { "That doesn’t look like a server name. It should look like mini.your-tailnet.ts.net." }
    }

    let url: URL
    let host: String

    /// Reached without Tailscale: this device, or a name on the home network.
    var isLocal: Bool { Self.isLocal(host) }

    /// For showing and editing: `https://` is left out because it is the default.
    var text: String {
        let full = url.absoluteString
        return full.hasPrefix("https://") && !isLocal ? String(full.dropFirst(8)) : full
    }

    init(_ typed: String) throws(Invalid) {
        var rest = typed.filter { !$0.isWhitespace }
        var scheme: String?
        // URLComponents would read the host in "mini:4100" as a scheme, so the scheme is split off by hand.
        if let match = rest.prefixMatch(of: /([A-Za-z][A-Za-z0-9+.\-]*):\/+/) {
            scheme = match.1.lowercased()
            rest.removeSubrange(match.range)
        }
        guard scheme == nil || scheme == "https" || scheme == "http",
              let typedURL = URLComponents(string: "https://" + rest),
              var host = typedURL.host?.lowercased()
        else { throw Invalid() }

        if host.hasSuffix(".") { host.removeLast() }
        guard host.wholeMatch(of: /[a-z0-9\-]+(\.[a-z0-9\-]+)*/) != nil,
              (1...65535).contains(typedURL.port ?? 443)
        else { throw Invalid() }

        var base = URLComponents()
        base.scheme = scheme ?? (Self.isLocal(host) ? "http" : "https")
        base.host = host
        base.port = typedURL.port
        guard let url = base.url else { throw Invalid() }
        self.url = url
        self.host = host
    }

    private static func isLocal(_ host: String) -> Bool {
        host == "localhost" || host == "127.0.0.1" || host.hasSuffix(".local")
    }
}
