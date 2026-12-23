import SwiftUI

/// The selected day's figures over a chart of its week.
struct DailyRhythm: View {
    let month: SpendingMonth
    /// One that `month.resolve` returned.
    let day: String
    let onPick: (String) -> Void
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .largeTitle) private var amountHeight = 40

    private var total: Int { month.summary.byDay.total(on: day) }
    private var weekIndex: Int { month.weekIndex(of: day) }

    var body: some View {
        VStack(spacing: 0) {
            header
            WeekPager(month: month, day: day, onPick: onPick).padding(.top, Spacing.medium)
            footer
        }
        .foregroundStyle(.ink)
        .background(.pastelSky)
        .clipShape(.rect(cornerRadius: Radius.card))
    }

    private var header: some View {
        let top = DayActivity(day: day, txns: month.txns).top
        let detail = Days.detail(day, summary: month.summary, txns: month.txns, today: month.today)
        // At the largest sizes the text needs the whole width, so only the small title stays beside the drawing.
        let isStacked = textSize.isAccessibilitySize
        let artWidth: CGFloat = isStacked ? 64 : 96

        return VStack(alignment: .leading, spacing: 0) {
            Text("Your daily rhythm")
                .textStyle(.overline)
                .foregroundStyle(.onTint)
                .accessibilityAddTraits(.isHeader)
                .padding(.trailing, artWidth)
                .frame(minHeight: isStacked ? artWidth : 0, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    Text(Labels.longDay(day, today: month.today)).textStyle(.detail).foregroundStyle(.onTint)
                    AmountText(total, style: Money.signed(total).count > 10 ? .amount : .title)
                        .foregroundStyle(total < 0 ? .good : .ink)
                        .frame(height: amountHeight)
                }
                .padding(.trailing, isStacked ? 0 : artWidth)
                Text(detail.isEmpty ? " " : detail).textStyle(.detail).foregroundStyle(.onTint)
            }
            .padding(.top, Spacing.small)
            .accessibilityElement()
            .accessibilityLabel("Selected day")
            // After a swipe up or down VoiceOver only reads the value.
            .accessibilityValue([Labels.longDay(day, today: month.today), Money.signed(total), detail].filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(by: 1)
                case .decrement: step(by: -1)
                @unknown default: break
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.card)
        .padding(.top, Spacing.card)
        .overlay(alignment: .topTrailing) {
            if let top {
                Illustration(icon: top.icon, width: artWidth, popsIn: true)
                    .padding(Spacing.page)
                    .allowsHitTesting(false)
            }
        }
    }

    private var footer: some View {
        HStack {
            pageButton("Previous week", icon: "chevron.left", to: weekIndex - 1)
            Text(range)
                .textStyle(.detail)
                .fontWeight(.semibold)
                .foregroundStyle(.onTint)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .rolls(with: range)
                .frame(maxWidth: .infinity)
            pageButton("Next week", icon: "chevron.right", to: weekIndex + 1)
        }
        .padding(.horizontal, Spacing.page)
        .padding(.top, Spacing.small)
        .padding(.bottom, Spacing.page)
    }

    private var range: String { Weeks.range(month.weeks[weekIndex].bars.map(\.day)) }

    private func pageButton(_ label: String, icon: String, to index: Int) -> some View {
        let target = month.day(inWeek: index, from: day)
        return Button { target.map(onPick) } label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(.veil, in: .circle)
        }
        .buttonStyle(.press)
        .disabled(target == nil)
        .opacity(target == nil ? 0.4 : 1)
        .accessibilityLabel(label)
        .accessibilityValue(range)
    }

    private func step(by days: Int) {
        let next = IST.shiftDay(day, by: days)
        if month.resolve(next) == next { onPick(next) }
    }
}
