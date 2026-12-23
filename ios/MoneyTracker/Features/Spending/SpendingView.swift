import SwiftUI

struct SpendingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var data: SpendingMonth?
    @State private var failedMonth: String?
    /// The day to keep on screen while another month loads.
    @State private var heldDay: String?
    @State private var held = HeldHeight()
    @State private var picks = 0
    /// The category that has been scrolled to.
    @State private var shownCategory: CategoryFilter?
    @AccessibilityFocusState private var isPictureFocused: Bool

    private struct Load: Hashable {
        let version: Int
        let month: String
    }

    private nonisolated struct Placement: Equatable, Sendable {
        let category: CategoryFilter
        let isLow: Bool
    }

    private enum Place { case top, picture, category }

    /// Low enough to keep the pills in view.
    private static let categoryAnchor = UnitPoint(x: 0.5, y: 0.4)

    private var isStale: Bool { data?.month != app.month }
    private var hasFailed: Bool { isStale && failedMonth == app.month }

    var body: some View {
        ScrollViewReader { scroller in
            ScrollView {
                Group {
                    if hasFailed {
                        LoadFailed(title: "Couldn’t load this month").padding(.top, 40)
                    } else if let data {
                        content(data, scroller)
                            // Not `opacity`, which fades every layer by itself and makes the chart's selection disappear.
                            .overlay { Color.bg.opacity(isStale ? 0.5 : 0).allowsHitTesting(false) }
                            .animation(.easeOut(duration: 0.15).delay(isStale ? 0.2 : 0), value: isStale)
                    } else {
                        SpendingSkeleton()
                    }
                }
                .padding(.horizontal, Spacing.page)
                .padding(.top, Spacing.small)
                .padding(.bottom, Spacing.section)
                .holdsHeight(held)
                .id(Place.top)
            }
            .measuresHeight(for: held)
            .refreshable { await app.refreshAndWait() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    MonthPill(month: hasFailed ? app.month : data?.month ?? app.month, fill: nil) { pickMonth($0, scroller) }
                }
            }
            .onChange(of: app.spendingVisits) { arrive(scroller) }
            // The system does this on the other screens, but not on one with a chart that scrolls too.
            .onChange(of: app.spendingTaps) { withAnimation(reduceMotion ? nil : .smooth) { scroller.scrollTo(Place.top, anchor: .top) } }
        }
        .navigationTitle("Spending")
        .toolbarTitleDisplayMode(.inlineLarge)
        .sensoryFeedback(.selection, trigger: picks)
        .task(id: Load(version: app.version, month: app.month)) { await load(app.month) }
    }

    private func content(_ data: SpendingMonth, _ scroller: ScrollViewProxy) -> some View {
        let day = shownDay(data)
        return VStack(alignment: .leading, spacing: Spacing.section) {
            VStack(spacing: 24) {
                DailyRhythm(month: data, day: day, onPick: pickDay)
                MonthlySpending(summary: data.summary)
            }
            DayPurchases(day: day, txns: data.purchases(on: day), today: data.today)
            picture(data)
            if let category = app.spendingCategory {
                CategorySpends(category: category, month: data) { clear(scroller) }
                    .riseIn()
                    .id(category)
                    .background(alignment: .top) { Color.clear.frame(height: 0).id(Place.category) }
                    .onGeometryChange(for: Placement.self) { geometry in
                        let screen = geometry.bounds(of: .scrollView)?.height ?? .infinity
                        return Placement(category: category, isLow: geometry.frame(in: .scrollView).minY > screen / 2)
                    } action: { placement in
                        guard placement.category != shownCategory else { return }
                        let isFirst = shownCategory == nil && picks == 0
                        shownCategory = placement.category
                        guard placement.isLow else { return }
                        withAnimation(isFirst || reduceMotion ? nil : .smooth) { scroller.scrollTo(Place.category, anchor: Self.categoryAnchor) }
                    }
                    .onDisappear { shownCategory = nil }
            }
        }
    }

    private func picture(_ data: SpendingMonth) -> some View {
        let summary = data.summary
        return VStack(alignment: .leading, spacing: Spacing.medium) {
            SectionHeading("The bigger picture") {
                Text(data.isCurrent ? "This month" : Labels.monthName(data.month)).textStyle(.detail).foregroundStyle(.muted)
            }
            .id(Place.picture)
            .accessibilityFocused($isPictureFocused)
            if summary.byCategory.isEmpty {
                Text("Nothing spent in \(Labels.monthName(data.month)).").textStyle(.detail).foregroundStyle(.muted)
            } else {
                CategoryPills(rows: summary.byCategory, selected: Binding { app.spendingCategory } set: { pickCategory($0) })
            }
            if summary.excludedCount > 0 {
                Button("\(summary.excludedCount) not counted (card bills, own transfers) ›") {
                    app.showActivity(TxnFilter(month: data.month, kind: .excluded))
                }
                .buttonStyle(.text(.muted))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: Picking

    private func shownDay(_ data: SpendingMonth) -> String { data.resolve(isStale ? heldDay : app.spendingDay) }

    private func pickDay(_ day: String) {
        // A finger sliding over the chart reports the same day many times.
        guard let data, day != shownDay(data) else { return }
        held.hold()
        if isStale { heldDay = day } else { app.spendingDay = day }
        picks += 1
    }

    private func pickCategory(_ category: CategoryFilter?) {
        held.hold()
        app.spendingCategory = category
        picks += 1
    }

    private func clear(_ scroller: ScrollViewProxy) {
        pickCategory(nil)
        isPictureFocused = true
        withAnimation(reduceMotion ? nil : .smooth) { scroller.scrollTo(Place.picture) }
    }

    private func pickMonth(_ month: String, _ scroller: ScrollViewProxy) {
        guard month != app.month else { return }
        heldDay = data.map(shownDay)
        held.release()
        app.month = month
        withAnimation(reduceMotion ? nil : .smooth) { scroller.scrollTo(Place.top, anchor: .top) }
    }

    /// Another screen chose what to show, so it has to be in view.
    private func arrive(_ scroller: ScrollViewProxy) {
        held.release()
        if app.spendingCategory == nil {
            scroller.scrollTo(Place.top, anchor: .top)
        } else {
            scroller.scrollTo(Place.category, anchor: Self.categoryAnchor)
        }
    }

    // MARK: Loading

    private func load(_ month: String) async {
        do {
            let (summary, txns) = try await app.request { client in
                async let summary = client.summary(month: month)
                async let txns = client.transactions(TxnFilter(month: month, limit: 2000))
                return try await (summary, txns)
            }
            data = SpendingMonth(summary: summary, txns: txns, today: app.today)
            failedMonth = nil
        } catch is CancellationError {
        } catch {
            failedMonth = month
        }
    }
}
