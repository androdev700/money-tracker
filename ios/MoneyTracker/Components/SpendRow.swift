import SwiftUI

/// A spend in a list. Opens its receipt.
struct SpendRow: View {
    let txn: Txn
    /// For lists without day headings: the day replaces the time and account.
    var showsDay = false
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.receiptList) private var list

    var body: some View {
        Button { app.openReceipt(txn, from: list) } label: {
            AdaptiveStack(spacing: 14) {
                Tile(txn)
                VStack(alignment: .leading, spacing: 2) {
                    ViewThatFits(in: .horizontal) {
                        // A long name is cut short before its pills wrap, but only down to this width.
                        HStack(spacing: 6) {
                            name.frame(idealWidth: textSize > .large ? nil : 130)
                            pills
                        }
                        FlowLayout(spacing: 6, lineSpacing: 2) {
                            name
                            pills
                        }
                    }
                    detailLine.textStyle(.detail).foregroundStyle(.muted)
                    if let note = txn.note, !note.isEmpty { Text(note).textStyle(.detail).foregroundStyle(.ink2) }
                }
                .lineLimit(textSize.isAccessibilitySize ? nil : 1)
                .frame(maxWidth: .infinity, alignment: .leading)
                Text((txn.kind == .refund ? "−" : "") + Money.rupees(txn.amountPaise))
                    .textStyle(.body)
                    .fontWeight(.bold)
                    .foregroundStyle(txn.kind == .refund ? .good : txn.isCounted ? .ink : .muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .layoutPriority(1)
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, Spacing.medium)
            .frame(minHeight: 68)
            .contentShape(.rect)
        }
        .buttonStyle(RowStyle())
        .receiptSource(txn.id)
    }

    private var name: some View {
        Text(txn.title)
            .textStyle(.body)
            .fontWeight(.bold)
            .strikethrough(!txn.isCounted)
            .foregroundStyle(txn.isCounted ? .ink : .muted)
            .lineLimit(textSize.isAccessibilitySize ? nil : textSize > .large ? 2 : 1)
    }

    @ViewBuilder private var pills: some View {
        if txn.kind == .refund { Pill("refund") }
        if txn.duplicateOf != nil { Pill("duplicate") }
        if txn.needsReview, txn.isCounted { Pill("review", isWarning: true) }
    }

    /// As many details as fit, so none is cut to "UPI ••1…". VoiceOver reads all of them.
    private var detailLine: some View {
        let shown = (1...details.count).reversed().map { details.prefix($0).joined(separator: " · ") }
        return ViewThatFits(in: textSize.isAccessibilitySize ? [] : .horizontal) {
            ForEach(shown, id: \.self) { Text($0) }
        }
        .accessibilityElement()
        .accessibilityLabel(shown[0])
    }

    private var details: [String] {
        let category = txn.kind == .excluded ? txn.excludeReason ?? "Not counted" : txn.categoryName?.capitalisedFirst ?? "Uncategorised"
        // With an order's label as the title, the shop moves down here.
        let shop = txn.label == nil ? nil : txn.orderStore ?? txn.merchant
        let account = txn.instrument.map { $0 + (txn.accountLast4.map { " ••\($0)" } ?? "") } ?? (txn.source == .manual ? "Added by you" : nil)
        let parts = showsDay ? [shop ?? category, Labels.day(txn.day, today: app.today)] : [shop, category, Labels.time(txn.txnAt), account]
        return parts.compactMap(\.self).filter { !$0.isEmpty }
    }
}

private struct RowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background {
            RoundedRectangle(cornerRadius: Radius.smallCard)
                .fill(.sunken)
                .padding(.horizontal, -10)
                .padding(.vertical, Spacing.tight)
                .opacity(configuration.isPressed ? 1 : 0)
                .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
        }
    }
}

/// Rows with lines between them. Put it in a `VStack` or, for long lists, a `LazyVStack`, with `spacing: 0`.
struct SpendRows: View {
    let txns: [Txn]
    var showsDay = false
    /// For short lists only.
    var risesIn = false

    var body: some View {
        ForEach(Array(txns.enumerated()), id: \.element.id) { index, txn in
            let row = SpendRow(txn: txn, showsDay: showsDay)
                .overlay(alignment: .top) { if index > 0 { Color.line.frame(height: 1) } }
            if risesIn { row.riseIn(index) } else { row }
        }
    }
}

/// Activity's heading above a day's rows.
struct DayHeading: View {
    let group: DayGroup
    @Environment(AppModel.self) private var app

    var body: some View {
        AdaptiveStack(stackedSpacing: 0) {
            Text(Labels.day(group.day, today: app.today)).frame(maxWidth: .infinity, alignment: .leading)
            if let total = group.total { Text(Money.signedExact(total)).layoutPriority(1) }
        }
        .textStyle(.detail)
        .fontWeight(.semibold)
        .foregroundStyle(.muted)
        .padding(.bottom, Spacing.tight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A small word that marks something.
struct Pill: View {
    let text: String
    var isWarning = false

    init(_ text: String, isWarning: Bool = false) {
        self.text = text
        self.isWarning = isWarning
    }

    var body: some View {
        Text(text)
            .textStyle(.tab)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(isWarning ? .ink : .ink2)
            .padding(.horizontal, Spacing.small)
            .padding(.vertical, 2)
            .background(isWarning ? .pastelButter : .line, in: .capsule)
    }
}
