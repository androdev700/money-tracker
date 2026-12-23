import Foundation

/// The sync or re-read in progress. Both can take minutes, so they go on when Settings is closed.
@Observable
final class MailJob {
    enum Kind { case sync, reread }

    struct Outcome: Equatable {
        var text: String
        var isFailure = false
    }

    private(set) var running: Kind?
    private(set) var outcome: Outcome?
    @ObservationIgnored private weak var app: AppModel?
    @ObservationIgnored private let server: URL?

    init(app: AppModel) {
        self.app = app
        server = app.serverURL
    }

    func start(_ kind: Kind) {
        guard running == nil, let app else { return }
        running = kind
        outcome = nil
        Task {
            outcome = await run(kind, app)
            running = nil
            app.refresh()
        }
    }

    /// Call it when the screen that showed the outcome closes.
    func forgetOutcome() { outcome = nil }

    private func run(_ kind: Kind, _ app: AppModel) async -> Outcome? {
        guard app.serverURL == server else { return nil }
        do {
            switch kind {
            case .sync:
                let result = try await app.request { try await $0.sync() }
                return result.ok ? Outcome(text: Self.summary(result.counts ?? [:])) : Outcome(text: result.error ?? "The sync failed", isFailure: true)
            case .reread:
                return Outcome(text: Self.summary(try await app.request { try await $0.reread() }))
            }
        } catch let error as APIError where error.mayHaveBeenDone {
            return Outcome(text: "Your server didn’t answer. It may still be reading your emails, so pull down in a minute to check.", isFailure: true)
        } catch is CancellationError {
            return nil
        } catch {
            return Outcome(text: error.localizedDescription, isFailure: true)
        }
    }

    /// The order the server counts in, which decoding loses.
    private static let order = ["parsed", "llm", "unparsed", "ignored", "kept", "orders", "linked to orders"]

    /// "Done: 3 parsed, 1 ignored"
    static func summary(_ counts: [String: Int]) -> String {
        let rank = { (name: String) in order.firstIndex(of: name) ?? order.count }
        let parts = counts
            .filter { $0.value > 0 && $0.key != "fetched" }
            .sorted { (rank($0.key), $0.key) < (rank($1.key), $1.key) }
            .map { "\($0.value) \($0.key)" }
        return "Done: " + (parts.isEmpty ? "nothing new" : parts.joined(separator: ", "))
    }
}
