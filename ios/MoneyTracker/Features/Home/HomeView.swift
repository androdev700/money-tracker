import SwiftUI

struct HomeView: View {
    private struct Load: Hashable {
        let month: String
        let version: Int
    }

    private static let recentCount = 5

    @State private var content = HomeContent()
    /// A small iPhone, or one with Display Zoom.
    @State private var isNarrow = false
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.section - Spacing.small) {
                VStack(spacing: Spacing.medium) {
                    cards
                    ReviewBanner()
                }
                recentActivity
            }
            .padding(.horizontal, Spacing.page)
            .padding(.top, Spacing.small)
            .padding(.bottom, Spacing.section)
            .animation(reduceMotion ? nil : .smooth, value: app.status?.waiting)
        }
        .onGeometryChange(for: Bool.self) { $0.size.width < 360 } action: { isNarrow = $0 }
        .refreshable { await app.refreshAndWait() }
        .navigationTitle("Money")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Settings", systemImage: "gearshape", action: app.showSettings)
            }
        }
        .task(id: Load(month: app.month, version: app.version)) { await load() }
    }

    @ViewBuilder private var cards: some View {
        if content.hasFailed(app.month) {
            MonthLoadFailed(month: app.month)
        } else if let page = content.page {
            if let summary = page.summary {
                MonthCard(summary: summary, isNarrow: isNarrow)
                CardPair {
                    SpendingCard(summary: summary)
                    TopCategoryCard(summary: summary, isNarrow: isNarrow)
                }
            } else {
                MonthLoadFailed(month: page.month)
            }
        } else {
            VStack(spacing: Spacing.medium) {
                SkeletonBlock(height: 248, radius: Radius.card, color: .pastelMint)
                HStack(spacing: Spacing.medium) {
                    SkeletonBlock(height: 176, radius: Radius.card, color: .pastelSky)
                    SkeletonBlock(height: 176, radius: Radius.card, color: .pastelPeach)
                }
            }
            .loading()
        }
    }

    private var recentActivity: some View {
        VStack(spacing: 0) {
            SectionHeading("Recent activity") {
                Button("See all") { app.showActivity(TxnFilter(month: app.month)) }
                    .buttonStyle(.text())
                    .accessibilityLabel("See all activity")
            }
            if content.hasFailed(app.month) {
                Note("Couldn’t load recent activity.")
            } else if let page = content.page {
                if let recent = page.recent {
                    if recent.isEmpty {
                        Note(page.month == app.currentMonth ? "No spends yet this month." : "No spends in \(Labels.monthName(page.month)).")
                    } else {
                        SpendRows(txns: recent, showsDay: true, risesIn: true)
                    }
                } else {
                    Note("Couldn’t load recent activity.")
                }
            } else {
                // The cards above already say "Loading".
                SkeletonRows(count: Self.recentCount).accessibilityHidden(true)
            }
        }
    }

    private func load() async {
        let month = app.month, server = app.serverURL
        async let summaryReply = try? app.request { try await $0.summary(month: month) }
        async let recentReply = try? app.request { try await $0.transactions(TxnFilter(month: month, limit: Self.recentCount)) }
        let (summary, recent) = await (summaryReply, recentReply)
        guard !Task.isCancelled, app.serverURL == server else { return }
        withAnimation(.smooth.orFade(reduceMotion)) {
            content.receive(month, summary: summary, recent: recent)
        }
    }
}

/// Stands where the cards would, and still lets you pick another month.
private struct MonthLoadFailed: View {
    let month: String
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.page) {
            Text("Couldn’t load \(Labels.monthName(month)). Check your connection and try again.")
                .textStyle(.body)
                .fontWeight(.semibold)
                .fixedSize(horizontal: false, vertical: true)
            FlowLayout {
                Button("Try again", action: app.refresh).buttonStyle(.pill())
                CardMonthPill(month: month)
            }
        }
        .card(.pastelMint)
    }
}
