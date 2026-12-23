import SwiftUI

/// A line of the receipt.
nonisolated struct ReceiptLine: Equatable, Sendable {
    /// `text` is nil for the type, which is shown as chips.
    let name: String
    var text: String?
    var detail: String?

    static func of(_ txn: Txn) -> [ReceiptLine] {
        var lines = [ReceiptLine(name: "Date", text: Labels.fullDate(txn.day), detail: Labels.time(txn.txnAt).nonEmpty)]
        if let instrument = txn.instrument?.nonEmpty {
            let account = [txn.bank?.uppercased(), txn.accountLast4.map { "••\($0)" }].compactMap { $0?.nonEmpty }.joined(separator: " ")
            lines.append(ReceiptLine(name: "Paid with", text: instruments[instrument] ?? instrument, detail: account.nonEmpty))
        }
        if txn.label != nil {
            let shop = txn.orderStore ?? txn.merchant
            lines.append(ReceiptLine(name: "Shop", text: shop, detail: shop.lowercased() == txn.merchant.lowercased() ? nil : "Billed as \(txn.merchant)"))
        }
        lines.append(ReceiptLine(name: "Type", detail: txn.excludeReason?.capitalisedFirst))
        if let note = txn.note?.nonEmpty { lines.append(ReceiptLine(name: "Note", text: note)) }
        if let reference = txn.refNo?.nonEmpty { lines.append(ReceiptLine(name: "Reference", text: reference)) }
        if txn.source == .manual {
            lines.append(ReceiptLine(name: "Added by", text: "You"))
        } else if let by = txn.categorisedBy?.nonEmpty {
            lines.append(ReceiptLine(name: "Category from", text: categorisedBy[by] ?? by.capitalisedFirst))
        }
        return lines
    }

    private static let instruments = ["UPI": "UPI", "CC": "Credit card", "DC": "Debit card", "WALLET": "Wallet", "ACCOUNT": "Bank account"]
    private static let categorisedBy = [
        "user": "You",
        "rule": "Your pick for this merchant",
        "history": "Your past spends here",
        "seed": "The merchant’s name",
        "order": "What you bought",
        "llm": "A guess",
    ]
}

nonisolated extension Txn {
    var isWaitingForReview: Bool { needsReview && isCounted }
}

private nonisolated extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

struct ReceiptDetails: View {
    let txn: Txn
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let isStacked = textSize.isAccessibilitySize
        let lines = ReceiptLine.of(txn)
        VStack(spacing: 0) {
            ForEach(lines, id: \.name) { line in
                AdaptiveStack(spacing: 24, stackedSpacing: Spacing.tight) {
                    Text(line.name).textStyle(.body).fontWeight(.regular).foregroundStyle(.ink2).layoutPriority(1)
                    VStack(alignment: isStacked ? .leading : .trailing, spacing: Spacing.tight) {
                        if let text = line.text { Text(text).textStyle(.body).fontWeight(.bold) } else { TypeChips(txn: txn) }
                        if let detail = line.detail { Text(detail).textStyle(.detail).foregroundStyle(.muted) }
                    }
                    .multilineTextAlignment(isStacked ? .leading : .trailing)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .trailing)
                }
                .padding(.vertical, 14)
                .frame(minHeight: 60)
                .overlay(alignment: .top) { if line != lines.first { Color.line.frame(height: 1) } }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct TypeChips: View {
    let txn: Txn

    var body: some View {
        FlowLayout {
            if txn.kind == .excluded {
                chip("Not spend", .ink2, .sunken)
            } else if txn.duplicateOf != nil {
                chip("Duplicate", .ink2, .sunken)
            } else {
                if txn.isWaitingForReview { chip("Needs review", .ink, .pastelButter) }
                chip(txn.kind.rawValue.capitalisedFirst, .onAccentSoft, .accentSoft)
            }
        }
    }

    private func chip(_ text: String, _ color: Color, _ background: Color) -> some View {
        Text(text)
            .textStyle(.detail)
            .fontWeight(.semibold)
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, Spacing.tight)
            .frame(minHeight: 32)
            .background(background, in: .capsule)
    }
}

/// Something about the spend to settle.
struct ReceiptNotice: View {
    let text: String
    let action: String
    let onAction: () -> Void

    init(_ text: String, action: String, onAction: @escaping () -> Void) {
        self.text = text
        self.action = action
        self.onAction = onAction
    }

    var body: some View {
        AdaptiveStack(spacing: Spacing.page, stackedSpacing: Spacing.medium) {
            Text(text)
                .textStyle(.detail)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action, action: onAction).buttonStyle(.pill(.veil)).layoutPriority(1)
        }
        .card(.pastelButter, radius: Radius.smallCard, padding: Spacing.page)
        .padding(.top, Spacing.page)
    }
}
