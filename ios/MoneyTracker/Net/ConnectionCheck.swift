import Foundation

nonisolated enum ConnectionProblem: LocalizedError, Equatable {
    case vpnLooksOff, nameNotFound, notAnswering, offline
    case needsFullName, notSecure, plainHTTPBlocked
    case notMoneyTracker, appNotRunning, unknown

    var errorDescription: String? {
        switch self {
        case .vpnLooksOff: "Tailscale looks off. Open the Tailscale app and connect, then try again."
        case .nameNotFound: "No server has that name. Check it against the name shown in Tailscale."
        case .notAnswering: "Your Mac mini isn’t answering. Check that it’s awake and connected to Tailscale."
        case .offline: "Your iPhone is offline. Turn on Wi-Fi or mobile data, then try again."
        case .needsFullName: "Couldn’t connect securely. Use the full name, which ends in .ts.net."
        case .notSecure: "Couldn’t connect securely. Turn on HTTPS Certificates in Tailscale’s DNS settings."
        case .plainHTTPBlocked: "iPhone apps can’t use http:// for this address. Use https:// instead."
        case .notMoneyTracker: "That isn’t a Money Tracker server. Check the name and port."
        case .appNotRunning: "Your Mac mini is on, but Money Tracker isn’t running properly. Restart it there, then try again."
        case .unknown: "Couldn’t connect. Try again in a moment."
        }
    }
}

nonisolated struct ConnectionCheck: Sendable {
    var load: @Sendable (URLRequest) async throws -> (Data, URLResponse) = Self.loadFromNetwork
    var isVPNOn: @Sendable () -> Bool = Self.hasTailscaleAddress

    /// Returns if a Money Tracker server answers at `address`; otherwise throws a `ConnectionProblem`, or `CancellationError`.
    func callAsFunction(_ address: ServerAddress) async throws {
        let data: Data, response: URLResponse
        do {
            (data, response) = try await load(URLRequest(url: address.url.appending(path: "api/status")))
        } catch {
            try Task.checkCancellation()
            throw problem(for: error, at: address)
        }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200?:
            guard (try? JSONDecoder().decode(Status.self, from: data)) != nil else { throw ConnectionProblem.notMoneyTracker }
        case (500...599)?: throw ConnectionProblem.appNotRunning
        default: throw ConnectionProblem.notMoneyTracker
        }
    }

    private func problem(for error: any Error, at address: ServerAddress) -> ConnectionProblem {
        switch (error as? URLError)?.code {
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff: .offline
        case .cannotFindHost, .dnsLookupFailed: vpnLooksOff(for: address) ? .vpnLooksOff : .nameNotFound
        case .timedOut, .cannotConnectToHost, .networkConnectionLost: vpnLooksOff(for: address) ? .vpnLooksOff : .notAnswering
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
             .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
            // Certificates are never issued for short names or number addresses.
            address.host.contains(/[a-z]/) && address.host.contains(".") ? .notSecure : .needsFullName
        case .appTransportSecurityRequiresSecureConnection: .plainHTTPBlocked
        case .cannotParseResponse, .badServerResponse: .notMoneyTracker
        default: .unknown
        }
    }

    private func vpnLooksOff(for address: ServerAddress) -> Bool {
        !address.isLocal && !isVPNOn()
    }
}

extension ConnectionCheck {
    private nonisolated static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 8
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration, delegate: RefuseRedirects(), delegateQueue: nil)
    }()

    @Sendable private nonisolated static func loadFromNetwork(_ request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }

    /// iOS doesn't say whether a VPN is on. Tailscale gives the phone an address in 100.64.0.0/10 on a tunnel interface.
    @Sendable nonisolated static func hasTailscaleAddress() -> Bool {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return false }
        defer { freeifaddrs(first) }
        return sequence(first: first, next: { $0?.pointee.ifa_next }).contains { interface in
            guard let interface = interface?.pointee,
                  String(cString: interface.ifa_name).hasPrefix("utun"),
                  let address = interface.ifa_addr, address.pointee.sa_family == UInt8(AF_INET)
            else { return false }
            let ip = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
            }
            return isTailscale(ip)
        }
    }

    nonisolated static func isTailscale(_ ip: UInt32) -> Bool {
        ip & 0xFFC0_0000 == 0x6440_0000
    }
}

/// This server never redirects, so a redirect is another site's, such as a login page.
private nonisolated final class RefuseRedirects: NSObject, URLSessionTaskDelegate {
    // The async form of this method crashes the Swift 6.4 compiler.
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
