import SwiftUI

/// The month's total and how it compares.
struct MonthlySpending: View {
    let summary: Summary
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let change = MonthChange(summary)
        VStack(alignment: .leading, spacing: 6) {
            AdaptiveStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Monthly spending")
                        .textStyle(.overline)
                        .foregroundStyle(.muted)
                        .accessibilityAddTraits(.isHeader)
                    AmountText(summary.total, style: .title).foregroundStyle(summary.total < 0 ? .good : .ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let pill = change.pill {
                    Text(pill)
                        .textStyle(.detail)
                        .fontWeight(.semibold)
                        .foregroundStyle(.ink2)
                        .contentTransition(reduceMotion ? .opacity : .numericText())
                        .animation(.smooth, value: pill)
                        .padding(.horizontal, Spacing.page)
                        .padding(.vertical, Spacing.small)
                        .background(.sunken, in: .capsule)
                        .layoutPriority(1)
                }
            }
            Text(change.detail).textStyle(.detail).foregroundStyle(.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What was bought on the selected day.
struct DayPurchases: View {
    let day: String
    let txns: [Txn]
    let today: String

    var body: some View {
        let label = Labels.day(day, today: today)
        let isToday = label == "Today", isNamed = isToday || label == "Yesterday"
        VStack(alignment: .leading, spacing: Spacing.tight) {
            SectionHeading("\(isNamed ? "\(label)’s" : Labels.shortDay(day)) purchases")
            VStack(spacing: 0) {
                if txns.isEmpty {
                    AdaptiveStack(spacing: Spacing.page) {
                        Illustration(.wallet, width: 80)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isToday ? "Nothing spent yet" : "A no-spend day").textStyle(.body).fontWeight(.bold)
                            Text(isToday ? "Today’s purchases will show up here." : "Nothing went out \(isNamed ? "yesterday" : "on \(Labels.shortDay(day))").")
                                .textStyle(.detail)
                                .foregroundStyle(.muted)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
                    .riseIn()
                } else {
                    SpendRows(txns: txns, risesIn: true)
                }
            }
            .environment(\.receiptList, "day")
            .id(day)
        }
    }
}

/// The month's spends in the picked category.
struct CategorySpends: View {
    let category: CategoryFilter
    let month: SpendingMonth
    let onClear: () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        let row = month.total(of: category)
        let known = app.category(category.categoryId)
        let name = category == .uncategorised ? "Uncategorised" : (row?.name ?? known?.name)?.capitalisedFirst ?? "This category"
        let txns = month.spends(in: category)

        VStack(alignment: .leading, spacing: Spacing.small) {
            AdaptiveStack(spacing: 14) {
                Tile(icon: row?.icon ?? known?.icon, color: row?.color ?? known?.color)
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).textStyle(.heading).accessibilityAddTraits(.isHeader)
                    Text("\(Text(Money.signed(row?.total ?? 0)).fontWeight(.semibold).foregroundStyle(.ink)) in \(Labels.monthName(month.month))")
                        .textStyle(.detail)
                        .foregroundStyle(.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button("Clear", action: onClear)
                    .buttonStyle(.pill(.sunken))
                    .accessibilityLabel("Clear \(name) filter")
            }
            if txns.isEmpty {
                Text("Nothing in this category in \(Labels.monthName(month.month)).")
                    .textStyle(.detail)
                    .foregroundStyle(.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else {
                LazyVStack(spacing: 0) { SpendRows(txns: txns, showsDay: true) }
                    .environment(\.receiptList, "category")
            }
        }
    }
}

struct SpendingSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SkeletonBlock(height: 390, radius: Radius.card)
            SkeletonBlock(width: 128, height: 16).padding(.top, 24)
            SkeletonBlock(width: 160, height: 32).padding(.top, Spacing.small)
            SkeletonBlock(width: 176, height: 24).padding(.top, Spacing.section).padding(.bottom, Spacing.small)
            SkeletonRows(count: 3)
        }
        .loading()
    }
}
