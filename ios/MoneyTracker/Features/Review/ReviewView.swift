import SwiftUI

enum ReviewFocus: Hashable {
    case item(ReviewItem)
    case caughtUp
}

struct ReviewView: View {
    @State private var queue = ReviewQueue()
    @State private var linking: Order?
    /// The first cards fade in together. Later ones slide, one at a time.
    @State private var hasCards = false
    @AccessibilityFocusState private var focus: ReviewFocus?
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let waiting = queue.waiting
        ScrollView {
            // Lazy, because the first import of a mailbox can leave hundreds of spends to file.
            LazyVStack(alignment: .leading, spacing: Spacing.medium) { content(waiting) }
                .padding(.horizontal, Spacing.page)
                .padding(.top, Spacing.small)
                .padding(.bottom, Spacing.section)
                .animation(reduceMotion ? nil : .smooth, value: waiting)
        }
        .refreshable { await app.refreshAndWait() }
        .navigationTitle("Review")
        .toolbarTitleDisplayMode(.inlineLarge)
        .sheet(item: $linking) { order in
            LinkSheet(order: order, queue: queue).foregroundStyle(.ink).tint(.accent)
        }
        .feedback(for: queue.outcomes)
        .onChange(of: queue.isLoaded) { hasCards = true }
        .task(id: app.version) { await queue.load(from: app) }
        // VoiceOver was on the card that left.
        .onChange(of: waiting.items) { old, new in
            guard isInFront, let index = old.firstIndex(where: { !new.contains($0) }), let last = new.indices.last else { return }
            focus = .item(new[min(index, last)])
        }
        .onChange(of: isCaughtUp) { if isCaughtUp, isInFront, queue.outcomes.saved > 0 { focus = .caughtUp } }
    }

    private static let slide = AnyTransition.move(edge: .trailing).combined(with: .opacity)

    private var isInFront: Bool { app.tab == .review && (app.paths[.review] ?? []).isEmpty }

    /// Not until the last answer is saved.
    private var isCaughtUp: Bool { queue.isLoaded && queue.waiting == ReviewPage() && !queue.isSaving }

    @ViewBuilder private func content(_ waiting: ReviewPage) -> some View {
        if !queue.isLoaded {
            if queue.loadFailed { LoadFailed().padding(.top, Spacing.section) } else { ReviewSkeleton() }
        } else if waiting == ReviewPage() {
            if isCaughtUp { AllCaughtUp(focus: $focus) } else { SavingLast() }
        } else {
            section("Needs a category", hint: "Pick once and every future spend there gets it automatically.", waiting.spends, isFirst: true) {
                SpendCard(txn: $0, queue: queue, focus: $focus)
            }
            section(
                "Orders without a payment", hint: "Paid by cash, a wallet, or a card whose alerts don’t reach Gmail.",
                waiting.orders, isFirst: waiting.spends.isEmpty
            ) { order in
                OrderCard(order: order, queue: queue, focus: $focus) { linking = order }
            }
            section(
                "Emails we couldn’t read", hint: "Add the spend yourself, or tell us it isn’t one.",
                waiting.emails, isFirst: waiting.spends.isEmpty && waiting.orders.isEmpty
            ) {
                EmailCard(email: $0, queue: queue, focus: $focus)
            }
        }
    }

    @ViewBuilder private func section<Row: Identifiable>(
        _ title: String, hint: String, _ rows: [Row], isFirst: Bool, @ViewBuilder card: @escaping (Row) -> some View
    ) -> some View {
        if !rows.isEmpty {
            SectionHeading(title, hint: hint) { CountBadge(count: rows.count) }
                .padding(.top, isFirst ? 0 : Spacing.card)
                .transition(.fade)
            ForEach(rows) { card($0).transition(reduceMotion ? .fade : .asymmetric(insertion: hasCards ? Self.slide : .fade, removal: Self.slide)) }
        }
    }
}

private struct CountBadge: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .textStyle(.detail)
            .fontWeight(.bold)
            .rolls(to: Double(count))
            .foregroundStyle(.onAccentSoft)
            .padding(.horizontal, 10)
            .padding(.vertical, Spacing.tight)
            .frame(minWidth: 32)
            .background(.accentSoft, in: .capsule)
    }
}

private struct AllCaughtUp: View {
    let focus: AccessibilityFocusState<ReviewFocus?>.Binding

    var body: some View {
        VStack(spacing: 0) {
            Illustration(.wallet, width: 176, popsIn: true)
            Text("All caught up")
                .textStyle(.heading)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused(focus, equals: .caughtUp)
                .padding(.top, Spacing.card)
            Text("Every spend has a category. Anything new that needs you will show up here.")
                .textStyle(.detail)
                .foregroundStyle(.onTint)
                .frame(maxWidth: 288)
                .padding(.top, Spacing.tight)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, Spacing.medium)
        .frame(maxWidth: .infinity)
        .card(.pastelMint)
        .riseIn()
    }
}

/// Only seen when the server is slow.
private struct SavingLast: View {
    @State private var isSlow = false

    var body: some View {
        ProgressView("Saving…")
            .textStyle(.detail)
            .foregroundStyle(.muted)
            .frame(maxWidth: .infinity)
            .padding(.top, 80)
            .opacity(isSlow ? 1 : 0)
            .task {
                try? await Task.sleep(for: .milliseconds(600))
                withAnimation { isSlow = true }
            }
    }
}

private struct ReviewSkeleton: View {
    var body: some View {
        VStack(spacing: Spacing.medium) {
            ForEach(0..<3, id: \.self) { _ in SkeletonBlock(height: 224, radius: Radius.smallCard) }
        }
        .loading()
    }
}
