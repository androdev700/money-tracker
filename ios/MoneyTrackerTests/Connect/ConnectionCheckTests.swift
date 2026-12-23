import Foundation
import Testing
@testable import MoneyTracker

struct ConnectionCheckTests {
    static let status = """
        {"lastSync":null,"syncing":false,"gmail":{"configured":false,"user":"","label":""},
         "ollama":{"enabled":false,"available":false,"model":""},"reviewCount":2,"unmatchedOrders":0,"unparsedCount":1}
        """

    private func problem(
        at typed: String = "mini.example.ts.net", vpn: Bool = true,
        load: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) async throws -> ConnectionProblem? {
        let address = try ServerAddress(typed)
        do {
            try await ConnectionCheck(load: load, isVPNOn: { vpn })(address)
            return nil
        } catch let problem as ConnectionProblem {
            return problem
        }
    }

    private func reply(_ code: Int, _ body: String) -> @Sendable (URLRequest) async throws -> (Data, URLResponse) {
        { request in
            (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        }
    }

    @Test func asksForTheStatusOfTheTypedServer() async throws {
        let found = try await problem(at: "localhost:4100") { request in
            #expect(request.url?.absoluteString == "http://localhost:4100/api/status")
            return try await reply(200, Self.status)(request)
        }
        #expect(found == nil)
    }

    @Test(arguments: [
        (200, "<html>Sign in</html>", ConnectionProblem.notMoneyTracker),
        (200, "{}", .notMoneyTracker),
        (200, #"{"status":"ok"}"#, .notMoneyTracker),
        (302, "", .notMoneyTracker),
        (401, "", .notMoneyTracker),
        (404, "", .notMoneyTracker),
        (502, "", .appNotRunning),
        (503, "", .appNotRunning),
        (504, "", .appNotRunning),
    ])
    func replies(_ code: Int, _ body: String, _ expected: ConnectionProblem) async throws {
        #expect(try await problem(load: reply(code, body)) == expected)
    }

    @Test(arguments: [
        (URLError.Code.cannotFindHost, "mini.example.ts.net", true, ConnectionProblem.nameNotFound),
        (.cannotFindHost, "mini.example.ts.net", false, .vpnLooksOff),
        (.timedOut, "mini.example.ts.net", true, .notAnswering),
        (.timedOut, "mini.example.ts.net", false, .vpnLooksOff),
        (.timedOut, "mini.local", false, .notAnswering),
        (.cannotConnectToHost, "localhost:4100", false, .notAnswering),
        (.networkConnectionLost, "mini.example.ts.net", true, .notAnswering),
        (.notConnectedToInternet, "mini.example.ts.net", false, .offline),
        (.dataNotAllowed, "mini.example.ts.net", false, .offline),
        (.secureConnectionFailed, "mini.example.ts.net", true, .notSecure),
        (.secureConnectionFailed, "mini", true, .needsFullName),
        (.serverCertificateUntrusted, "mini", true, .needsFullName),
        (.serverCertificateUntrusted, "100.64.0.1", true, .needsFullName),
        (.appTransportSecurityRequiresSecureConnection, "http://mini.example.ts.net", true, .plainHTTPBlocked),
        (.unsupportedURL, "mini.example.ts.net", true, .unknown),
    ])
    func failures(_ code: URLError.Code, _ typed: String, _ vpn: Bool, _ expected: ConnectionProblem) async throws {
        #expect(try await problem(at: typed, vpn: vpn) { _ in throw URLError(code) } == expected)
    }

    @Test func cancellingIsNotAProblem() async throws {
        let address = try ServerAddress("mini.example.ts.net")
        let check = ConnectionCheck(load: { _ in
            try await Task.sleep(for: .seconds(60))
            throw URLError(.timedOut)
        }, isVPNOn: { true })
        let task = Task { try await check(address) }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test func tailscaleAddressRange() {
        #expect(ConnectionCheck.isTailscale(0x6440_0000)) // 100.64.0.0
        #expect(ConnectionCheck.isTailscale(0x647F_FFFF)) // 100.127.255.255
        #expect(!ConnectionCheck.isTailscale(0x643F_FFFF)) // 100.63.255.255
        #expect(!ConnectionCheck.isTailscale(0x6480_0000)) // 100.128.0.0
        #expect(!ConnectionCheck.isTailscale(0xC0A8_0101)) // 192.168.1.1
    }
}
