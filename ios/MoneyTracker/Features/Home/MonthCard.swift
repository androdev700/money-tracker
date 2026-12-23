import SwiftUI

/// The month's total, with how it compares and how many transactions it has.
struct MonthCard: View {
    let summary: Summary
    let isNarrow: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize
    /// Keeps the card's height when a long total is set smaller.
    @ScaledMetric(relativeTo: .largeTitle) private var totalHeight = 48

    var body: some View {
        let isLarge = textSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Spacing.tight) {
                Text(summary.month == app.currentMonth ? "Spent this month" : "Spent in \(Labels.monthName(summary.month))")
                    .textStyle(.body)
                    .fontWeight(.semibold)
                    .lineLimit(textSize > .large ? nil : 1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                AmountText(summary.total).frame(height: totalHeight)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Clear of the wallet: beside it, or below it when the text is too large for that.
            .padding(.trailing, isLarge ? 0 : isNarrow ? 112 : 140)
            .padding(.top, isLarge ? 96 : 0)

            CardMonthPill(month: summary.month)
                .padding(.top, Spacing.medium)

            line.frame(height: 1).padding(.vertical, Spacing.page)
            stats
        }
        .background(alignment: .topTrailing) {
            Illustration(.wallet, width: isNarrow || isLarge ? 148 : 184, popsIn: true)
                .rotationEffect(.degrees(8))
                .offset(x: Spacing.card + (isNarrow ? 20 : 24), y: -Spacing.card - Spacing.small)
        }
        .card(.pastelMint)
        .clipShape(.rect(cornerRadius: Radius.card))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Month total")
    }

    private var line: some View { Color.ink.opacity(0.12) }

    private var stats: some View {
        let compared = Comparison(summary, today: app.today)
        let first = Stat(label: compared.label, value: compared.value, icon: compared.trend.symbol)
        let second = Stat(label: "Transactions", value: String(summary.transactionCount), icon: "receipt")
        return ViewThatFits(in: .horizontal) {
            row(first, second)
            row(first.with(iconSize: 36), second.with(iconSize: 36))
            row(first.with(iconSize: nil), second.with(iconSize: nil))
            column(first, second)
            column(first.with(iconSize: nil), second.with(iconSize: nil))
        }
    }

    private func column(_ first: Stat, _ second: Stat) -> some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            first
            second
        }
    }

    private func row(_ first: Stat, _ second: Stat) -> some View {
        HStack(spacing: Spacing.medium) {
            first.frame(maxWidth: .infinity, alignment: .leading)
            line.frame(width: 1)
            second
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Picks the month both Home and Spending show.
struct CardMonthPill: View {
    let month: String
    @Environment(AppModel.self) private var app

    var body: some View {
        MonthPill(month: month, fill: .veil) { app.month = $0 }
    }
}

private struct Stat: View {
    let label: String
    let value: String
    let icon: String
    var iconSize: CGFloat? = 40

    func with(iconSize: CGFloat?) -> Stat { Stat(label: label, value: value, icon: icon, iconSize: iconSize) }

    var body: some View {
        HStack(spacing: iconSize == 40 ? 10 : Spacing.small) {
            if let iconSize { CircleIcon(name: icon, size: iconSize) }
            VStack(alignment: .leading, spacing: 0) {
                Text(label).textStyle(.detail).foregroundStyle(.onTint)
                Text(value).textStyle(.body).fontWeight(.bold)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

/// A symbol on a light circle, for pastel cards.
struct CircleIcon: View {
    let name: String
    let size: CGFloat

    var body: some View {
        Image(systemName: name)
            .font(.system(size: size * 0.42, weight: .semibold))
            .frame(width: size, height: size)
            .background(.veil, in: .circle)
            .accessibilityHidden(true)
    }
}

private extension Comparison.Trend {
    var symbol: String {
        switch self {
        case .up: "arrow.up.right"
        case .down: "arrow.down.right"
        case .level: "equal"
        }
    }
}
