import SwiftUI

/// The top of the receipt, in the category's tint.
struct ReceiptCard: View {
    let txn: Txn
    let isSaving: Bool
    let onPickCategory: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isSpend = txn.kind != .excluded
        VStack(spacing: 0) {
            Illustration(icon: isSpend ? txn.categoryIcon : "⇄", width: 144, popsIn: true)
            Text(txn.title)
                .textStyle(.heading)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Spacing.medium)
            Text((txn.kind == .refund ? "−" : "") + Money.rupees(txn.amountPaise))
                .textStyle(.display)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .foregroundStyle(txn.isCounted ? .ink : .onTint)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(txn.amountPaise)))
                .padding(.top, Spacing.small)
            category.padding(.top, Spacing.page)
        }
        .padding(.horizontal, Spacing.card)
        .padding(.top, 28)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity)
        .background(isSpend && txn.categoryColor != nil ? Color.tint(txn.categoryColor) : .line, in: ReceiptPaper())
        .animation(.smooth, value: txn)
    }

    @ViewBuilder private var category: some View {
        if txn.kind == .excluded {
            Text("Not counted")
                .textStyle(.body)
                .fontWeight(.semibold)
                .padding(.horizontal, Spacing.card)
                .frame(minHeight: 50)
                .background(.veil, in: .capsule)
        } else {
            let name = txn.categoryName?.capitalisedFirst
            Button(action: onPickCategory) {
                HStack(spacing: Spacing.small) {
                    Text(name ?? "Pick a category").lineLimit(1).minimumScaleFactor(0.5)
                    Image(systemName: "chevron.down")
                        .imageScale(.small)
                        .opacity(isSaving ? 0 : 1)
                        .overlay { if isSaving { ProgressView() } }
                        // Most saves are over before a spinner would help.
                        .animation(.easeOut(duration: 0.2).delay(isSaving ? 0.3 : 0), value: isSaving)
                }
            }
            .buttonStyle(.pill(.veil, isLarge: true))
            .accessibilityLabel(name.map { "Category: \($0). Change" } ?? "Pick a category")
        }
    }
}

/// A card whose bottom edge has bites taken out of it, like a torn-off receipt.
struct ReceiptPaper: Shape {
    static let biteRadius: CGFloat = 9

    nonisolated func path(in rect: CGRect) -> Path {
        let corners = RectangleCornerRadii(topLeading: Radius.card, topTrailing: Radius.card)
        let count = max(1, (rect.width / 24).rounded())
        let step = rect.width / count, radius = Self.biteRadius
        var bites = Path()
        for index in 0..<Int(count) {
            bites.addEllipse(in: CGRect(x: rect.minX + step * (CGFloat(index) + 0.5) - radius, y: rect.maxY - radius, width: radius * 2, height: radius * 2))
        }
        return Path(roundedRect: rect, cornerRadii: corners).subtracting(bites)
    }
}
