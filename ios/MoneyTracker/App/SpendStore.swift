import Foundation

/// A write that didn't happen, or may not have. `localizedDescription` is what to show.
struct WriteError: LocalizedError {
    var errorDescription: String?
    /// The spend, or whatever was being changed, is no longer there.
    var isMissing = false
}

/// Every write of the app, and the latest known version of each spend with an open receipt.
///
/// Writes go to the server one at a time, in the order they were asked for: "always use" and Undo touch many spends at once.
/// Nothing here opens or closes a screen. Whoever asked for the write does that when it returns.
@Observable
final class SpendStore {
    private var known: [Int: Txn] = [:]
    private var deleted: Set<Int> = []
    @ObservationIgnored private var writes = 0
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    @ObservationIgnored private unowned let app: AppModel

    init(app: AppModel) { self.app = app }

    // MARK: Reading

    subscript(id: Int) -> Txn? { known[id] }

    func isDeleted(_ id: Int) -> Bool { deleted.contains(id) }

    func show(_ txn: Txn) { known[txn.id] = txn }

    /// Loads the latest version of a spend into the store. A spend that is gone is marked deleted, which isn't an error.
    func load(_ id: Int) async throws {
        let writesBefore = writes
        do {
            let txn = try await app.request { try await $0.transaction(id) }
            // A write that finished meanwhile is newer than this reply, and its refresh loads the spend again.
            guard writes == writesBefore else { return }
            known[id] = txn
            deleted.remove(id)
        } catch let error as APIError where error.isNotFound {
            if writes == writesBefore { deleted.insert(id) }
        }
    }

    // MARK: Used by the editor, which shows errors itself

    @discardableResult
    func create(_ new: NewTxn) async throws -> Txn {
        let saved = try await write({ try await $0.create(new) }) { self.known[$0.id] = $0 }
        app.showToast("Added \(Money.rupees(saved.amountPaise)) · \(saved.merchant)")
        return saved
    }

    @discardableResult
    func save(_ txn: Txn, _ changes: TxnChanges) async throws -> Txn {
        let saved = try await write(to: txn.id, { try await $0.update(txn.id, changes) }) { self.known[$0.id] = $0 }
        app.showToast(changes.learn ? "Saved · \(txn.merchant) is now \(saved.categoryName?.capitalisedFirst ?? "uncategorised")" : "Saved")
        return saved
    }

    func delete(_ txn: Txn) async throws {
        try await write({ client in
            // Already deleted is what was asked for.
            do { try await client.delete(txn.id) } catch let error as APIError where error.isNotFound {}
        }) { self.deleted.insert(txn.id) }
        app.showToast("Deleted \(txn.title)", action: .init(label: "Undo") { await self.restore(txn.id) })
    }

    // MARK: Used everywhere else. Failures become a toast and return false

    func restore(_ id: Int) async {
        await undo {
            try await self.write({ client -> Txn in
                // A restore whose answer got lost has already brought it back.
                do { return try await client.restore(id) } catch let error as APIError where error.isNotFound { return try await client.transaction(id) }
            }) {
                self.known[id] = $0
                self.deleted.remove(id)
            }
        }
    }

    /// Files a spend, and with `learn` everything else at that merchant. The toast offers Undo.
    @discardableResult
    func recategorise(_ txn: Txn, to categoryId: Int, learn: Bool = false, toast: String? = nil) async -> Bool {
        await reportingFailure {
            let change = try await self.write(to: txn.id, { client -> CategoryChange? in
                // Both copies have to agree, because either can be behind.
                let unchanged = [txn, self.known[txn.id] ?? txn].allSatisfy { $0.categoryId == categoryId && !$0.needsReview }
                return unchanged && !learn ? nil : try await client.recategorise(txn.id, to: categoryId, learn: learn)
            }) { if let saved = $0?.txn { self.known[saved.id] = saved } }
            guard let change else { return }
            let name = change.txn.categoryName?.capitalisedFirst ?? ""
            self.app.showToast(toast ?? (learn ? "\(txn.merchant) is now \(name)" : "Filed under \(name)"), action: .init(label: "Undo") {
                await self.performUndo { try await $0.undoRecategorise(change.undo) }
            })
        }
    }

    /// The guessed category is right.
    @discardableResult
    func confirmCategory(_ txn: Txn) async -> Bool {
        await reportingFailure {
            guard let categoryId = txn.categoryId else { return }
            let saved = try await self.write(to: txn.id, { try await $0.update(txn.id, TxnChanges(categoryId: .set(categoryId))) }) { self.known[$0.id] = $0 }
            self.app.showToast("Filed under \(saved.categoryName?.capitalisedFirst ?? "")")
        }
    }

    @discardableResult
    func markNotDuplicate(_ txn: Txn) async -> Bool {
        await reportingFailure {
            try await self.write(to: txn.id, { try await $0.update(txn.id, TxnChanges(notDuplicate: true)) }) { self.known[$0.id] = $0 }
            self.app.showToast("Counted as its own spend")
        }
    }

    /// Any other write, such as linking an order, dismissing an email or renaming a category. Not for sync and re-read: they'd hold up every write.
    @discardableResult
    func perform(_ toast: String? = nil, action: Toast.Action? = nil, _ call: @escaping (APIClient) async throws -> Void) async -> Bool {
        await reportingFailure {
            try await self.write(call) { _ in }
            if let toast { self.app.showToast(toast, action: action) }
        }
    }

    /// For the Undo of a `perform`. If it fails, the toast offers to try again.
    func performUndo(_ call: @escaping (APIClient) async throws -> Void) async {
        await undo { try await self.write(call) { _ in } }
    }

    // MARK: Plumbing

    private func reportingFailure(_ work: () async throws -> Void) async -> Bool {
        do {
            try await work()
            return true
        } catch {
            app.showError(error)
            return false
        }
    }

    private func undo(_ work: @escaping () async throws -> Void) async {
        do {
            try await work()
            app.undos.add(true)
        } catch is CancellationError {
        } catch {
            app.undos.add(false)
            app.showToast(error.localizedDescription, tone: .failure, action: .init(label: "Try again") { await self.undo(work) })
        }
    }

    /// Waits its turn, writes, puts the reply in the store with `commit` and makes every screen load again.
    /// Runs to the end even if the screen that asked is closed.
    @discardableResult
    private func write<Reply: Sendable>(
        to id: Int? = nil, _ call: @escaping (APIClient) async throws -> Reply, commit: @escaping (Reply) -> Void
    ) async throws -> Reply {
        let server = app.serverURL
        let previous = lastWrite
        let task = Task {
            await previous?.value
            guard self.app.serverURL == server else { throw CancellationError() }
            do {
                let reply = try await self.app.request(call)
                self.writes += 1
                commit(reply)
                self.app.refresh()
                return reply
            } catch let error as APIError {
                throw self.failure(error, writing: id)
            }
        }
        lastWrite = Task { _ = await task.result }
        return try await task.value
    }

    private func failure(_ error: APIError, writing id: Int?) -> WriteError {
        if error.isNotFound, let id {
            deleted.insert(id)
            writes += 1
            app.refresh()
            return WriteError(errorDescription: "This spend was deleted", isMissing: true)
        }
        if error.mayHaveBeenDone {
            writes += 1
            app.refresh()
            return WriteError(errorDescription: "Your server didn’t answer. Check whether this was saved before you try again.")
        }
        return WriteError(errorDescription: error.isUnreachable ? "Can’t reach your server. Nothing was changed." : error.localizedDescription)
    }
}
