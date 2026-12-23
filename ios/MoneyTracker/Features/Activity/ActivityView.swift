import SwiftUI

struct ActivityView: View {
    private struct Load: Hashable {
        let filter: TxnFilter
        let version: Int
    }

    @State private var loader = ActivityLoader()
    @State private var position = ScrollPosition(edge: .top)
    @State private var isSearching = false
    @State private var picks = 0
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var app = app
        let filter = app.activityFilter
        let isStale = loader.isStale(filter) && !loader.hasFailed(filter)
        ScrollView {
            VStack(spacing: Spacing.medium) {
                // At the largest text sizes the chips would cover half the screen if they stayed on it.
                if textSize.isAccessibilitySize { filters }
                LazyVStack(alignment: .leading, spacing: 0) { content(filter) }
                    // Another list just replaces this one: while a long one shrinks, a lazy stack stays blank.
                    .animation(reduceMotion || loader.isOtherList ? nil : .smooth, value: loader.changes)
                    .overlay { Color.bg.opacity(isStale ? 0.5 : 0).allowsHitTesting(false) }
                    .animation(.easeOut(duration: 0.15).delay(isStale ? 0.2 : 0), value: isStale)
            }
            .padding(.horizontal, Spacing.page)
            .padding(.bottom, Spacing.section)
        }
        .scrollPosition($position)
        .scrollDismissesKeyboard(.immediately)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .safeAreaBar(edge: .top) {
            if !textSize.isAccessibilitySize { filters.padding(.horizontal, Spacing.page).padding(.bottom, Spacing.small) }
        }
        .refreshable { await app.refreshAndWait() }
        .navigationTitle("Activity")
        .toolbarTitleDisplayMode(.inlineLarge)
        .searchable(text: $app.activityFilter.search, isPresented: $isSearching, prompt: "Search merchant or note")
        // A button beside the title. It stays there while the list scrolls, where a search field would scroll away.
        .searchToolbarBehavior(.minimize)
        .sensoryFeedback(.selection, trigger: picks)
        .task(id: Load(filter: filter, version: app.version)) { await loader.load(filter, from: app) }
        .onChange(of: loader.page?.filter) { old, _ in
            guard old != nil, let page = loader.page else { return }
            position.scrollTo(edge: .top)
            announce(page.title)
        }
    }

    private var filters: some View {
        ActivityFilters(picks: $picks, showsClear: app.activityFilter.isActive && loader.page?.count != 0, onClear: clearAll)
    }

    @ViewBuilder private func content(_ filter: TxnFilter) -> some View {
        if loader.hasFailed(filter) {
            LoadFailed().padding(.top, Spacing.section)
        } else if let page = loader.page {
            countLine(page)
                .textStyle(.detail)
                .foregroundStyle(.ink2)
                .rolls(with: page.title)
            if page.count > 0 {
                ForEach(page.groups) { group in
                    DayHeading(group: group).padding(.top, 24)
                    SpendRows(txns: group.txns)
                }
            } else {
                empty(page.filter).padding(.top, Spacing.page)
            }
        } else {
            SkeletonRows()
        }
    }

    @ViewBuilder private func countLine(_ page: ActivityPage) -> some View {
        if let total = page.total {
            let count = Labels.plural(page.count, "transaction")
            let amount = Text(Money.signedExact(total)).fontWeight(.semibold).foregroundStyle(.ink)
            ViewThatFits(in: .horizontal) {
                Text("\(count) · \(amount)")
                // On its own line, an amount can shrink instead of breaking between two digits.
                VStack(alignment: .leading, spacing: 0) {
                    Text(count)
                    amount.lineLimit(1).minimumScaleFactor(0.5)
                }
                .accessibilityElement(children: .combine)
            }
        } else {
            Text(page.title)
        }
    }

    @ViewBuilder private func empty(_ filter: TxnFilter) -> some View {
        if filter.isActive {
            EmptyState(
                Illustration(icon: icon(filter.category), width: 112, popsIn: true), title: "Nothing matches",
                detail: "Try another word, or clear the filters to see every spend.", action: ("Clear all", clearAll)
            )
        } else {
            EmptyState(
                Illustration(icon: "🛍", width: 112, popsIn: true), title: "No transactions yet",
                detail: "Spends read from your emails show up here. You can add one by hand too.", action: ("Add a spend", { app.edit() })
            )
        }
    }

    private func icon(_ category: CategoryFilter?) -> String? {
        if case .id(let id) = category { app.category(id)?.icon } else { nil }
    }

    private func clearAll() {
        app.activityFilter = TxnFilter()
        isSearching = false
        picks += 1
    }
}
