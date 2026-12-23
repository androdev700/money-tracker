import SwiftUI

/// Two cards side by side and equally tall, or under each other at the accessibility text sizes.
struct CardPair<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        AdaptiveStack(stackedSpacing: Spacing.medium) { content }
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Today's total or the month's daily average. Opens Spending.
struct SpendingCard: View {
    let summary: Summary
    @Environment(AppModel.self) private var app

    var body: some View {
        let figure = summary.dailyFigure(today: app.today)
        Button { app.showSpending() } label: {
            CardFace(title: "Spending", isLink: true, paise: Int(figure.paise), caption: figure.caption) {
                Sparkline(heights: Bars.sparkline(summary, today: app.today))
            }
            .card(.pastelSky, padding: CardFace<Sparkline>.padding)
        }
        .buttonStyle(.press)
    }
}

/// Where most of the month's money went. Opens that category in Spending, or Review when it has none yet.
struct TopCategoryCard: View {
    let summary: Summary
    let isNarrow: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        if let top = TopCategory(summary) {
            Button {
                switch top.destination {
                case .spending(let category): app.showSpending(category)
                case .review: app.showReview()
                }
            } label: {
                CardFace(title: top.title, isLink: true, paise: top.total, caption: top.caption) {
                    if let share = top.share {
                        Text(share)
                            .textStyle(.detail)
                            .fontWeight(.bold)
                            .padding(.horizontal, Spacing.medium)
                            .padding(.vertical, 6)
                            .background(.veil, in: .capsule)
                            .accessibilityLabel("\(share) of the month")
                    }
                }
                .modifier(PeachCard(icon: top.icon, artWidth: isNarrow ? 92 : 108, popsIn: true))
            }
            .buttonStyle(.press)
        } else {
            CardFace(title: "Top category", caption: TopCategory.missing(summary, isCurrentMonth: summary.month == app.currentMonth)) {}
                .modifier(PeachCard(icon: nil, artWidth: isNarrow ? 92 : 112))
                .accessibilityElement(children: .combine)
        }
    }
}

private struct PeachCard: ViewModifier {
    let icon: String?
    let artWidth: CGFloat
    var popsIn = false

    func body(content: Content) -> some View {
        let inset = CardFace<EmptyView>.padding + Spacing.page
        content
            .background(alignment: .bottomTrailing) {
                Illustration(icon: icon, width: artWidth, popsIn: popsIn)
                    .rotationEffect(.degrees(6))
                    .offset(x: inset, y: inset)
            }
            .card(.pastelPeach, padding: CardFace<EmptyView>.padding)
            .clipShape(.rect(cornerRadius: Radius.card))
    }
}

/// The words of a card, and below them what it draws.
private struct CardFace<Footer: View>: View {
    static var padding: CGFloat { 18 }

    let title: String
    var isLink = false
    var paise: Int?
    let caption: String
    @ViewBuilder let footer: Footer
    @Environment(\.dynamicTypeSize) private var textSize
    /// Keeps the captions of both cards level when a long amount is set smaller.
    @ScaledMetric(relativeTo: .title) private var amountHeight = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.tight) {
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(textSize > .large ? 0.6 : 0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isLink { Image(systemName: "arrow.up.right").imageScale(.small).accessibilityHidden(true) }
            }
            .textStyle(.body)
            .fontWeight(.bold)
            .padding(.bottom, Spacing.small)
            if let paise { AmountText(paise, style: .amount).frame(height: amountHeight) }
            Text(caption).textStyle(.detail).foregroundStyle(.onTint)
            Spacer(minLength: Spacing.small)
            ZStack(alignment: .bottomLeading) {
                // Keeps the words above the picture also when there is no footer.
                Color.clear.frame(height: 52)
                footer
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxHeight: .infinity)
        .contentShape(.rect)
    }
}
