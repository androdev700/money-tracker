import Foundation
import SwiftUI
import Testing
@testable import MoneyTracker

@MainActor
struct AppModelTests {
    private let status = """
    {"lastSync":null,"syncing":false,"gmail":{"configured":true,"user":"","label":""},"ollama":{"enabled":false,"available":false,"model":""},"reviewCount":2,"unmatchedOrders":1,"unparsedCount":1}
    """

    @Test func loadsWhatEveryScreenShares() async {
        let server = FakeServer { route, _ in (200, route == "GET /api/status" ? status : ##"[{"id":4,"name":"fuel","icon":"⛽","color":"#c92a2a","sort":1,"archived":0}]"##) }
        let app = server.app()
        await app.refreshAndWait()
        #expect(app.badge == 4 && app.category(4)?.title == "Fuel" && app.category(nil) == nil)
    }

    @Test func aHungRequestDoesNotHideANewerAnswer() async {
        let slow = Gate()
        let server = FakeServer { route, _ in
            if route == "GET /api/months" {
                await slow.wait()
                throw URLError(.timedOut)
            }
            return (200, "[]")
        }
        let app = server.app()
        async let hung = try? app.request { try await $0.months() }
        #expect(await eventually { server.calls.contains { $0.route == "GET /api/months" } })
        _ = try? await app.request { try await $0.rules() }
        slow.open()
        _ = await hung
        #expect(app.isReachable)
        _ = try? await app.request { try await $0.months() }
        #expect(!app.isReachable)
        _ = try? await app.request { try await $0.rules() }
        #expect(app.isReachable)
    }

    @Test func aCancelledLoadIsNeverDelivered() async {
        let slow = Gate()
        let server = FakeServer { route, _ in
            if route == "GET /api/months" { await slow.wait() }
            return (200, "[]")
        }
        let app = server.app()
        let load = Task { try await app.request { try await $0.months() } }
        #expect(await eventually { server.calls.contains { $0.route == "GET /api/months" } })
        load.cancel()
        slow.open()
        await #expect(throws: CancellationError.self) { try await load.value }
    }

    @Test func monthFollowsTheCalendarInIndia() {
        let app = FakeServer().app(now: "2026-12-31T20:00:00Z")
        #expect(app.currentMonth == "2027-01" && app.month == "2027-01")
        app.showSpending(.id(3), day: "2027-01-01")
        app.month = "2026-11"
        #expect(app.month == "2026-11" && app.spendingDay == nil && app.spendingCategory == .id(3))
    }

    @Test func linksBetweenTabs() {
        let app = FakeServer().app()
        app.openReceipt(id: 1)
        app.openReceipt(id: 1)
        #expect(app.paths[.home] == [.receipt(1)])
        app.showActivity(TxnFilter(month: "2026-12", kind: .excluded))
        #expect(app.tab == .activity && app.activityFilter.kind == .excluded)
        app.showSettings()
        #expect(app.tab == .home && app.paths[.home] == [.settings])
        app.showReview()
        #expect(app.tab == .review)
    }

    @Test func onlyItsOwnEditorIsClosed() {
        let app = FakeServer().app()
        let old = EditorDraft(), new = EditorDraft()
        app.edit(new)
        app.closeEditor(old)
        #expect(app.editor == new)
        app.closeEditor(new)
        #expect(app.editor == nil)
    }

    @Test func draftsFromReview() {
        let email = EmailSummary(id: "e1", fromAddr: "", subject: "", receivedAt: "2026-12-20T20:00:00", parseStatus: "unparsed", snippet: "")
        #expect(EditorDraft(from: email).txnAt == "2026-12-20T20:00:00" && EditorDraft(from: email).emailId == "e1")
        let order = Order(id: 4, source: "example", orderedAt: "2026-12-20T10:00:00", totalPaise: 100, kind: .food, status: "unmatched", extractedBy: "parser", items: [], suggested: .init(categoryId: 1))
        let draft = EditorDraft(from: order)
        #expect(draft.merchant == "Example" && draft.amountPaise == 100 && draft.categoryId == 1 && draft.orderId == 4 && draft.txn == nil)
    }

    @Test func remembersTheServer() {
        let name = "test-\(UUID())"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let url = URL(string: "https://money.example.com")!
        let transport = FakeServer().transport
        AppModel(defaults: defaults, transport: transport).connect(to: url)
        #expect(AppModel(defaults: defaults, transport: transport).serverURL == url)
        #expect(AppModel.launched(LaunchOptions(arguments: ["app", "-screen", "connect"]), defaults: defaults, transport: transport).serverURL == nil)
        #expect(AppModel(defaults: defaults, transport: transport).serverURL == url)
        #expect(AppModel.launched(LaunchOptions(arguments: ["app", "-resetState", "YES"]), defaults: defaults, transport: transport).serverURL == nil)
    }

    @Test func launchOptions() {
        let options = LaunchOptions(arguments: ["app", "-serverURL", "http://localhost:4100", "-screen", "receipt", "-txn", "12", "-month", "2026-11", "-now", "2026-12-20T10:30:00+05:30"])
        let app = AppModel.launched(options, defaults: UserDefaults(suiteName: "test-launch")!, transport: FakeServer().transport)
        #expect(app.paths[.home] == [.receipt(12)] && app.month == "2026-11" && app.currentMonth == "2026-12")
        #expect(app.serverURL?.absoluteString == "http://localhost:4100")
        #expect(app.now() == Date(timeIntervalSince1970: 1_797_742_800))
    }

    /// The expected values are what color-mix(in oklab) gives in a browser.
    @Test func tintsMatchTheWeb() {
        func rgb(_ style: UIUserInterfaceStyle, _ hex: String?) -> [Int] {
            var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
            UIColor(Color.tint(hex)).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&red, green: &green, blue: &blue, alpha: nil)
            return [red, green, blue].map { Int(($0 * 255).rounded()) }
        }
        #expect(rgb(.light, "#2f9e44") == [213, 234, 214])
        #expect(rgb(.dark, "#2f9e44") == [25, 54, 31])
        #expect(rgb(.light, nil) == [218, 221, 220])
        #expect(Color(hex: "red") == nil)
    }
}
