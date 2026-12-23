import Testing
@testable import MoneyTracker

struct ServerAddressTests {
    @Test(arguments: [
        ("mini.example.ts.net", "https://mini.example.ts.net"),
        ("  Mini.Example.TS.net \n", "https://mini.example.ts.net"),
        ("mini. example.ts.net", "https://mini.example.ts.net"),
        ("mini.example.ts.net.", "https://mini.example.ts.net"),
        ("mini.example.ts.net.:8443", "https://mini.example.ts.net:8443"),
        ("mini:4100", "https://mini:4100"),
        ("https://mini.example.ts.net/", "https://mini.example.ts.net"),
        ("HTTPS://mini.example.ts.net:8443/activity?month=2026-01#top", "https://mini.example.ts.net:8443"),
        ("mini.example.ts.net/login?next=https://example.com", "https://mini.example.ts.net"),
        ("mini.example.ts.net?tab=home", "https://mini.example.ts.net"),
        ("https:/mini.example.ts.net", "https://mini.example.ts.net"),
        ("https://user:secret@mini.example.ts.net", "https://mini.example.ts.net"),
        ("http://mini.example.ts.net", "http://mini.example.ts.net"),
        ("100.64.0.1", "https://100.64.0.1"),
        ("localhost:4100", "http://localhost:4100"),
        ("LOCALHOST", "http://localhost"),
        ("127.0.0.1:4100/", "http://127.0.0.1:4100"),
        ("mini.local", "http://mini.local"),
        ("https://mini.local", "https://mini.local"),
        ("notlocalhost", "https://notlocalhost"),
    ])
    func accepts(_ typed: String, _ url: String) throws {
        #expect(try ServerAddress(typed).url.absoluteString == url)
    }

    @Test(arguments: [
        "", "   ", "https://", "http:///", "ftp://mini.example.ts.net", "file:///etc/hosts", "tailscale://mini",
        "mini..ts.net", ".ts.net", ".", "/activity", "mini_1.ts.net", "mini.ts.net:0", "mini.ts.net:70000", "mini:port",
        "javascript:alert(1)", "what's this?", "[::1]",
    ])
    func rejects(_ typed: String) {
        #expect(throws: ServerAddress.Invalid.self) { try ServerAddress(typed) }
    }

    @Test(arguments: [
        ("https://mini.example.ts.net:8443/x", "mini.example.ts.net:8443"),
        ("http://mini.example.ts.net", "http://mini.example.ts.net"),
        ("localhost:4100", "http://localhost:4100"),
        ("https://mini.local", "https://mini.local"),
    ])
    func textReadsBackAsTheSameAddress(_ typed: String, _ text: String) throws {
        let address = try ServerAddress(typed)
        #expect(address.text == text)
        #expect(try ServerAddress(address.text) == address)
    }
}
