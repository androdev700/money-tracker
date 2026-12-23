import SwiftUI

struct ReceiptView: View {
    let id: Int
    @Environment(AppModel.self) private var app
    @State private var saving: ReceiptWrite?
    @State private var loadFailed = false
    @State private var isPicking = false
    @State private var saved = 0
    @State private var failed = 0

    /// Deleting it here closes the receipt, so it stays as it was while it zooms away.
    private var isGone: Bool { app.spends.isDeleted(id) && saving != .delete }

    /// Lets the tab bar come back while the receipt zooms away. By itself it comes back a second after that.
    private var isOpen: Bool { app.paths.values.contains { $0.contains(.receipt(id)) } }

    var body: some View {
        ScrollView {
            Group {
                if isGone {
                    EmptyState(Illustration(icon: nil, width: 112), title: "This spend was deleted", detail: "It’s no longer in your spends.")
                } else if let txn = app.spends[id] {
                    receipt(txn)
                } else if loadFailed {
                    LoadFailed()
                } else {
                    ReceiptSkeleton()
                }
            }
            .padding(.horizontal, Spacing.page)
            .padding(.top, Spacing.tight)
            .padding(.bottom, Spacing.section)
        }
        .navigationTitle("Transaction")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(isOpen ? .hidden : .automatic, for: .tabBar)
        .toolbar {
            if let txn = app.spends[id], !isGone { toolbar(txn) }
        }
        .sensoryFeedback(.success, trigger: saved)
        .sensoryFeedback(.error, trigger: failed)
        .task(id: app.version) {
            do {
                try await app.spends.load(id)
                loadFailed = false
            } catch is CancellationError {
            } catch {
                loadFailed = true
            }
        }
    }

    private func receipt(_ txn: Txn) -> some View {
        VStack(spacing: 0) {
            ReceiptCard(txn: txn, isSaving: saving == .category) { isPicking = true }
                .disabled(saving != nil)
            notice(txn)
            ReceiptDetails(txn: txn).padding(.top, Spacing.small)
            VStack(alignment: .leading, spacing: Spacing.section) {
                if let orderId = txn.orderId { OrderSection(txnId: id, saving: saving, save: save).id(orderId) }
                if let emailId = txn.emailId { OriginalEmail(id: emailId) }
            }
            .padding(.top, Spacing.section)
        }
        .sheet(isPresented: $isPicking) {
            CategorySheet(selected: txn.categoryId, merchant: txn.canLearn ? txn.merchant : nil) { categoryId, learn in
                save(.category) { await app.spends.recategorise(txn, to: categoryId, learn: learn) }
            }
        }
    }

    @ViewBuilder private func notice(_ txn: Txn) -> some View {
        if txn.duplicateOf != nil {
            ReceiptNotice("Hidden as a duplicate of another alert for the same spend.", action: "Not a duplicate") {
                save(.notDuplicate) { await app.spends.markNotDuplicate(txn) }
            }
            .disabled(saving != nil)
        } else if txn.isWaitingForReview, txn.categoryId != nil {
            ReceiptNotice("\(txn.categoryName?.capitalisedFirst ?? "") is a guess. Is it right?", action: "Yes, it’s right") {
                save(.confirm) { await app.spends.confirmCategory(txn) }
            }
            .disabled(saving != nil)
        }
    }

    @ToolbarContentBuilder private func toolbar(_ txn: Txn) -> some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Edit") { app.edit(EditorDraft(editing: txn)) }.disabled(saving != nil)
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button("Delete spend", systemImage: "trash", role: .destructive) { delete(txn) }
            } label: {
                if saving == .delete { ProgressView() } else { Label("More", systemImage: "ellipsis") }
            }
            .disabled(saving != nil)
        }
    }

    /// One at a time: the buttons are disabled meanwhile, and a second tap that comes before that does nothing.
    private func save(_ write: ReceiptWrite, _ work: @escaping () async -> Bool) {
        guard saving == nil else { return }
        saving = write
        Task {
            if await work() { saved += 1 } else { failed += 1 }
            saving = nil
        }
    }

    private func delete(_ txn: Txn) {
        guard saving == nil else { return }
        saving = .delete
        Task {
            do {
                try await app.spends.delete(txn)
                app.closeReceipt(id)
            } catch {
                app.showError(error)
                failed += 1
                saving = nil
            }
        }
    }
}

enum ReceiptWrite: Equatable {
    case category, confirm, notDuplicate, delete, unlink
    case item(Int)
}

private struct ReceiptSkeleton: View {
    var body: some View {
        VStack(spacing: Spacing.small) {
            Color.sunken.frame(height: 340).clipShape(ReceiptPaper())
            ForEach(0..<4, id: \.self) { index in
                HStack {
                    SkeletonBlock(width: 80, height: 16)
                    Spacer()
                    SkeletonBlock(width: [130, 100, 70, 120][index], height: 16)
                }
                .frame(height: 60)
            }
        }
        .loading()
    }
}
