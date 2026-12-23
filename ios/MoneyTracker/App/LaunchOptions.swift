import Foundation

/// Launch arguments for tests and screenshots, such as `-serverURL http://localhost:4100 -screen receipt -txn 12`. Ignored in release builds.
struct LaunchOptions: Equatable {
    enum Start: String { case home, spending, activity, review, settings, receipt, editor, connect }

    var serverURL: URL?
    var screen: Start?
    var txn: Int?
    var month: String?
    var day: String?
    var now: Date?
    var resetState = false

    static var current: LaunchOptions {
        #if DEBUG
        LaunchOptions(arguments: ProcessInfo.processInfo.arguments)
        #else
        LaunchOptions()
        #endif
    }

    init() {}

    init(arguments: [String]) {
        func value(_ name: String) -> String? {
            guard let i = arguments.firstIndex(of: "-" + name), i + 1 < arguments.count else { return nil }
            return arguments[i + 1]
        }
        serverURL = value("serverURL").flatMap { URL(string: $0) }
        screen = value("screen").flatMap(Start.init)
        txn = value("txn").flatMap { Int($0) }
        month = value("month")
        day = value("day")
        now = value("now").flatMap { try? Date($0, strategy: .iso8601) }
        resetState = value("resetState") == "YES"
    }
}

extension AppModel {
    /// The app's model as the launch arguments ask for it.
    static func launched(_ options: LaunchOptions = .current, defaults: UserDefaults = .standard, transport: @escaping APIClient.Transport = APIClient.network) -> AppModel {
        if options.resetState { defaults.removeObject(forKey: serverKey) }
        let app = AppModel(defaults: defaults, transport: transport, now: options.now.map { now in { now } } ?? { .now })
        if options.screen == .connect {
            app.showConnect()
            return app
        }
        if let url = options.serverURL { app.connect(to: url, remember: false) }
        if let month = options.month { app.month = month }

        switch options.screen {
        case .spending: app.showSpending(day: options.day)
        case .activity: app.showActivity(TxnFilter(month: options.month))
        case .review: app.showReview()
        case .settings: app.showSettings()
        case .receipt: if let id = options.txn { app.openReceipt(id: id) }
        case .editor:
            guard let id = options.txn else { app.edit(); break }
            Task {
                if let txn = try? await app.request({ try await $0.transaction(id) }) { app.edit(EditorDraft(editing: txn)) }
            }
        case .home, .connect, nil: break
        }
        return app
    }
}
