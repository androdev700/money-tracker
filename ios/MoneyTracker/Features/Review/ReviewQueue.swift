import Foundation

/// Something that waits for an answer.
nonisolated enum ReviewItem: Hashable, Sendable {
    case spend(Int)
    case order(Int)
    case email(String)
}

nonisolated struct ReviewPage: Equatable, Sendable {
    var spends: [Txn] = []
    var orders: [Order] = []
    var emails: [EmailSummary] = []

    var items: [ReviewItem] { spends.map { .spend($0.id) } + orders.map { .order($0.id) } + emails.map { .email($0.id) } }
}

/// What Review shows. An answer takes its card away at once; the card comes back if saving fails.
@Observable
final class ReviewQueue {
    private enum Answer {
        case saving
        /// Lists asked for from this version of the app's data on know about the answer. Older ones still have the card.
        case saved(version: Int)
    }

    private var page: ReviewPage?
    private var answers: [ReviewItem: Answer] = [:]
    /// Those whose last answer couldn't be saved.
    private(set) var failed: Set<ReviewItem> = []
    /// Guessed spends that are something else.
    private var refused: Set<Int> = []
    /// By order. Missing while nobody knows.
    private(set) var candidates: [Int: [Candidate]] = [:]
    private(set) var loadFailed = false
    private(set) var outcomes = SaveOutcomes()

    var isLoaded: Bool { page != nil }
    var isSaving: Bool { answers.values.contains { if case .saving = $0 { true } else { false } } }

    /// What still needs an answer.
    var waiting: ReviewPage {
        guard let page else { return ReviewPage() }
        guard !answers.isEmpty else { return page }
        return ReviewPage(
            spends: page.spends.filter { answers[.spend($0.id)] == nil },
            orders: page.orders.filter { answers[.order($0.id)] == nil },
            emails: page.emails.filter { answers[.email($0.id)] == nil }
        )
    }

    // MARK: Loading

    func load(from app: AppModel) async {
        let version = app.version
        do {
            page = try await app.request { client in
                async let spends = client.transactions(.waitingForReview)
                async let orders = client.orders()
                async let emails = client.emails()
                return try await ReviewPage(spends: spends, orders: orders, emails: emails)
            }
            answers = answers.filter { if case .saved(let since) = $0.value { since > version } else { true } }
            loadFailed = false
        } catch is CancellationError {
        } catch {
            loadFailed = true
        }
    }

    func loadCandidates(for orderId: Int, from app: AppModel) async throws {
        candidates[orderId] = try await app.request { try await $0.candidates(forOrder: orderId) }
    }

    // MARK: Answering

    func isChoosing(_ txn: Txn) -> Bool { txn.categoryId == nil || refused.contains(txn.id) }

    func refuseGuess(_ txn: Txn) { refused.insert(txn.id) }

    /// Files a spend and teaches its shop: every other spend there follows, past and future.
    func file(_ txn: Txn, under categoryId: Int, in app: AppModel) {
        let name = app.category(categoryId)?.title ?? ""
        answer(.spend(txn.id), in: app) {
            let isFiled = await app.spends.recategorise(
                txn, to: categoryId, learn: txn.canLearn, toast: txn.canLearn ? "\(txn.merchant) → \(name), now and in future" : "Filed under \(name)"
            )
            if isFiled { self.refused.remove(txn.id) }
            return isFiled
        }
    }

    func link(_ order: Order, to candidate: Candidate, in app: AppModel) {
        answer(order, toast: "Linked to \(candidate.title)", in: app) { try await $0.linkOrder(order.id, toTransaction: candidate.id) }
    }

    func dismiss(_ order: Order, in app: AppModel) {
        answer(order, toast: "Order ignored", in: app) { try await $0.dismissOrder(order.id) }
    }

    func dismiss(_ email: EmailSummary, in app: AppModel) {
        answer(.email(email.id), in: app) { await app.spends.perform { try await $0.dismissEmail(email.id) } }
    }

    private func answer(_ order: Order, toast: String, in app: AppModel, _ write: @escaping (APIClient) async throws -> Void) {
        answer(.order(order.id), in: app) {
            let isSaved = await app.spends.perform(toast) { client in
                // The server doesn't check: it would take an order that got its spend on another device away from that spend.
                guard try await client.orders().contains(where: { $0.id == order.id }) else {
                    throw APIError.server(status: 409, message: "this order isn’t waiting any more")
                }
                try await write(client)
            }
            if !isSaved { app.refresh() }
            return isSaved
        }
    }

    private func answer(_ item: ReviewItem, in app: AppModel, _ write: @escaping () async -> Bool) {
        // A second tap while the card leaves.
        guard answers[item] == nil else { return }
        answers[item] = .saving
        failed.remove(item)
        Task {
            let isSaved = await write()
            outcomes.add(isSaved)
            if isSaved || isDeleted(item, in: app) {
                answers[item] = .saved(version: app.version)
            } else {
                answers[item] = nil
                failed.insert(item)
            }
        }
    }

    private func isDeleted(_ item: ReviewItem, in app: AppModel) -> Bool {
        if case .spend(let id) = item { app.spends.isDeleted(id) } else { false }
    }
}
