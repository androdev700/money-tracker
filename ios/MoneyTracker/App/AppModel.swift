import SwiftUI

/// Everything the screens share. Each screen loads its own data through `request` in a `.task(id:)` that includes `version`.
@Observable
final class AppModel {
    private(set) var serverURL: URL?
    private(set) var isReachable = true
    /// Goes up when anything on the server may have changed.
    private(set) var version = 0
    /// Hidden ones included, last.
    private(set) var categories: [Category] = []
    private(set) var status: Status?
    private(set) var toast: Toast?
    /// How the Undos went.
    var undos = SaveOutcomes()
    @ObservationIgnored private(set) lazy var spends = SpendStore(app: self)
    @ObservationIgnored private(set) lazy var mail = MailJob(app: self)

    var tab = AppTab.home
    var paths: [AppTab: [Screen]] = [:]
    /// The tabs with more on them than fits the screen.
    var scrollingTabs: Set<AppTab> = []
    /// Taps on Spending's tab while it was already showing.
    private(set) var spendingTaps = 0
    var editor: EditorDraft?
    var activityFilter = TxnFilter()
    var spendingCategory: CategoryFilter?
    /// YYYY-MM-DD, or nil for the day the chart picks itself.
    var spendingDay: String?
    /// Goes up when another screen opens Spending, even at what it already shows.
    private(set) var spendingVisits = 0
    /// The list whose row opened the latest receipt.
    private(set) var receiptList = ""
    private var pickedMonth: String?

    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private let transport: APIClient.Transport
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var sharedLoad: Task<Void, Never>?
    @ObservationIgnored private var toastTimer: Task<Void, Never>?
    @ObservationIgnored private var answers = 0

    static let serverKey = "savedServerURL"

    init(defaults: UserDefaults = .standard, transport: @escaping APIClient.Transport = APIClient.network, now: @escaping () -> Date = { .now }) {
        self.defaults = defaults
        self.transport = transport
        self.now = now
        serverURL = defaults.string(forKey: Self.serverKey).flatMap { URL(string: $0) }
    }

    var badge: Int { status?.waiting ?? 0 }

    func category(_ id: Int?) -> Category? { categories.first { $0.id == id } }

    // MARK: Server

    /// For trying an address before connecting to it.
    func client(for url: URL) -> APIClient { APIClient(baseURL: url, transport: transport) }

    /// Starts afresh with this server. `remember: false` keeps the saved address as it is.
    func connect(to url: URL, remember: Bool = true) {
        if remember { defaults.set(url.absoluteString, forKey: Self.serverKey) }
        reset(to: url)
        refresh()
    }

    /// Asks for an address without forgetting the saved one.
    func showConnect() { reset(to: nil) }

    private func reset(to url: URL?) {
        serverURL = url
        isReachable = true
        categories = []
        status = nil
        spends = SpendStore(app: self)
        mail = MailJob(app: self)
        tab = .home
        paths = [:]
        editor = nil
        activityFilter = TxnFilter()
        month = currentMonth
        spendingCategory = nil
        spendingDay = nil
        dismissToast()
    }

    /// Calls the server. Throws CancellationError when the answer is no longer wanted: the task was cancelled or the server changed.
    func request<Reply: Sendable>(_ call: (APIClient) async throws -> Reply) async throws -> Reply {
        guard let server = serverURL else { throw CancellationError() }
        let answersBefore = answers
        do {
            let reply = try await call(client(for: server))
            guard server == serverURL else { throw CancellationError() }
            answered()
            try Task.checkCancellation()
            return reply
        } catch {
            guard server == serverURL else { throw CancellationError() }
            if let error = error as? APIError {
                if !error.isUnreachable { answered() }
                // A request that hung can fail long after a newer one got through.
                else if answers == answersBefore { isReachable = false }
            }
            try Task.checkCancellation()
            throw error
        }
    }

    private func answered() {
        answers += 1
        if !isReachable { isReachable = true }
    }

    /// Makes every screen load again. Also call it when the app comes back to the foreground.
    func refresh() {
        guard serverURL != nil else { return }
        version += 1
        sharedLoad?.cancel()
        sharedLoad = Task {
            async let categories = try? request { try await $0.categories() }
            async let status = try? request { try await $0.status() }
            if let categories = await categories { self.categories = categories }
            if let status = await status { self.status = status }
        }
    }

    /// For pull to refresh, whose spinner should last as long as the loading.
    func refreshAndWait() async {
        refresh()
        await sharedLoad?.value
    }

    // MARK: Month

    /// YYYY-MM-DD
    var today: String { IST.today(now()) }
    var currentMonth: String { Months.current(today) }

    /// YYYY-MM, shared by Home and Spending. Follows the calendar until another month is picked.
    var month: String {
        get { pickedMonth ?? currentMonth }
        set {
            if newValue != month {
                spendingDay = nil
                spendingCategory = nil
            }
            pickedMonth = newValue == currentMonth ? nil : newValue
        }
    }

    // MARK: Navigation

    /// Pushes a spend's receipt on the current tab, showing `txn` while the latest version loads.
    func openReceipt(_ txn: Txn, from list: String = "") {
        spends.show(txn)
        openReceipt(id: txn.id, from: list)
    }

    func openReceipt(id: Int, from list: String = "") {
        guard paths[tab]?.last != .receipt(id) else { return }
        receiptList = list
        paths[tab, default: []].append(.receipt(id))
    }

    /// Closes this spend's receipt wherever it is open, and no other screen.
    func closeReceipt(_ id: Int) {
        for tab in paths.keys { paths[tab]?.removeAll { $0 == .receipt(id) } }
    }

    func isOpen(_ screen: Screen) -> Bool { paths.values.contains { $0.contains(screen) } }

    func edit(_ draft: EditorDraft = EditorDraft()) { editor = draft }

    /// Closes the editor only if it is still this one.
    func closeEditor(_ draft: EditorDraft) {
        if editor?.id == draft.id { editor = nil }
    }

    func showActivity(_ filter: TxnFilter = TxnFilter()) {
        activityFilter = filter
        show(.activity)
    }

    /// Shows the shared month, filtered to a category if there is one.
    func showSpending(_ category: CategoryFilter? = nil, day: String? = nil) {
        spendingCategory = category
        spendingDay = day
        spendingVisits += 1
        show(.spending)
    }

    func select(_ tab: AppTab) {
        if tab == .spending, self.tab == tab, (paths[tab] ?? []).isEmpty { spendingTaps += 1 }
        self.tab = tab
    }

    func showReview() { show(.review) }

    func showSettings() { show(.home, [.settings]) }

    private func show(_ tab: AppTab, _ path: [Screen] = []) {
        paths[tab] = path
        self.tab = tab
    }

    // MARK: Toast

    func showToast(_ message: String, tone: Toast.Tone = .normal, action: Toast.Action? = nil) {
        let toast = Toast(message: message, tone: tone, action: action)
        self.toast = toast
        announce(message)
        toastTimer?.cancel()
        toastTimer = Task {
            try? await Task.sleep(for: Self.time(for: toast))
            if self.toast?.id == toast.id { self.toast = nil }
        }
    }

    private static func time(for toast: Toast) -> Duration {
        guard toast.action != nil || toast.tone == .failure else { return .seconds(2.5) }
        // Reading it out and then finding its button takes longer than seeing it.
        return .seconds(UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning ? 20 : 5)
    }

    /// Says what went wrong, unless it was only cancelled.
    func showError(_ error: any Error) {
        if !(error is CancellationError) { showToast(error.localizedDescription, tone: .failure) }
    }

    func dismissToast() {
        toastTimer?.cancel()
        toast = nil
    }

    func runToastAction() {
        guard let action = toast?.action else { return }
        dismissToast()
        Task { await action.run() }
    }
}
