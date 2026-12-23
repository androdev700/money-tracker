import SwiftUI

struct SpendCard: View {
    let txn: Txn
    let queue: ReviewQueue
    let focus: AccessibilityFocusState<ReviewFocus?>.Binding
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isChoosing = queue.isChoosing(txn)
        ReviewCard(item: .spend(txn.id), queue: queue) {
            Button { app.openReceipt(txn) } label: {
                CardHead(title: txn.merchant, detail: [Labels.day(txn.day, today: app.today), account], paise: txn.amountPaise, isRefund: txn.kind == .refund) {
                    Tile(txn)
                }
            }
            .buttonStyle(.press)
            .accessibilityFocused(focus, equals: .item(.spend(txn.id)))
            if isChoosing {
                CategoryChips(selected: txn.categoryId, isOnCard: true) { queue.file(txn, under: $0, in: app) }.transition(.fade)
            } else if let categoryId = txn.categoryId {
                question(guess: txn.categoryName?.capitalisedFirst ?? "", categoryId).transition(.fade)
            }
            if !txn.canLearn {
                Text("We don’t know the shop, so this files only this spend.").textStyle(.detail).foregroundStyle(.muted)
            }
        }
        .receiptSource(txn.id)
    }

    private func question(guess: String, _ categoryId: Int) -> some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            Text("We think this is \(guess). Is that right?").textStyle(.detail).foregroundStyle(.ink2)
            ButtonRow {
                Button("Yes, \(guess)") { queue.file(txn, under: categoryId, in: app) }.buttonStyle(.pill(fillsWidth: true))
                Button("Something else") { withAnimation(reduceMotion ? nil : .smooth) { queue.refuseGuess(txn) } }.buttonStyle(.pill(.page, fillsWidth: true))
            }
        }
    }

    /// "HDFC UPI"
    private var account: String { [txn.bank?.uppercased(), txn.instrument].compactMap(\.self).joined(separator: " ") }
}

/// An order whose payment we couldn't find.
struct OrderCard: View {
    let order: Order
    let queue: ReviewQueue
    let focus: AccessibilityFocusState<ReviewFocus?>.Binding
    let onLink: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize

    private static let itemsShown = 4

    var body: some View {
        // Adding a second spend of the same amount would count it twice, so linking leads when there is one. Until that is known neither does.
        let canLink = queue.candidates[order.id].map { !$0.isEmpty }
        ReviewCard(item: .order(order.id), queue: queue) {
            CardHead(title: order.suggested?.label ?? order.storeName, detail: [order.storeName, date], paise: order.totalPaise) {
                let category = app.category(order.suggested?.categoryId)
                Tile(icon: category?.icon, color: category?.color)
            }
            .accessibilityFocused(focus, equals: .item(.order(order.id)))
            VStack(alignment: .leading, spacing: Spacing.medium) {
                Color.line.frame(height: 1)
                items
            }
            VStack(spacing: Spacing.tight) {
                ButtonRow {
                    Button("Add as spend") { app.edit(EditorDraft(from: order)) }
                        .buttonStyle(.pill(canLink == false ? .accent : .page, fillsWidth: true))
                    Button("Link to a spend", action: onLink)
                        .buttonStyle(.pill(canLink == true ? .accent : .page, fillsWidth: true))
                }
                Button { queue.dismiss(order, in: app) } label: { Text("Not mine").frame(maxWidth: .infinity) }
                    .buttonStyle(.text(.ink2))
            }
            .padding(.bottom, -Spacing.small)
            .animation(.fade, value: canLink)
        }
        .task(id: app.version) { try? await queue.loadCandidates(for: order.id, from: app) }
    }

    private var date: String { "\(Labels.day(String(order.orderedAt.prefix(10)), today: app.today)) \(Labels.time(order.orderedAt))" }

    private var items: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(order.items.prefix(Self.itemsShown)) { item in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.medium) {
                    Text(item.name).lineLimit(textSize.isAccessibilitySize ? nil : 2).frame(maxWidth: .infinity, alignment: .leading)
                    if item.qty > 1 { Text("×\(item.qty)").layoutPriority(1) }
                }
                .foregroundStyle(.ink2)
                .accessibilityElement(children: .combine)
            }
            if order.items.count > Self.itemsShown { Text("+\(order.items.count - Self.itemsShown) more").foregroundStyle(.muted) }
        }
        .textStyle(.detail)
    }
}

struct EmailCard: View {
    let email: EmailSummary
    let queue: ReviewQueue
    let focus: AccessibilityFocusState<ReviewFocus?>.Binding
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ReviewCard(item: .email(email.id), queue: queue) {
            CardHead(
                title: email.subject.isEmpty ? "(no subject)" : email.subject,
                detail: [Labels.day(String(email.receivedAt.prefix(10)), today: app.today), email.fromAddr]
            ) { EmailTile() }
            .accessibilityFocused(focus, equals: .item(.email(email.id)))
            VStack(alignment: .leading, spacing: Spacing.medium) {
                Color.line.frame(height: 1)
                Text(email.snippet.split(whereSeparator: \.isWhitespace).joined(separator: " "))
                    .textStyle(.detail)
                    .foregroundStyle(.ink2)
                    .lineLimit(textSize.isAccessibilitySize ? 6 : 3)
            }
            ButtonRow {
                Button("Add as spend") { app.edit(EditorDraft(from: email)) }.buttonStyle(.pill(fillsWidth: true))
                Button("Not a spend") { queue.dismiss(email, in: app) }.buttonStyle(.pill(.page, fillsWidth: true))
            }
        }
    }
}

private struct EmailTile: View {
    var body: some View {
        Image(systemName: "envelope")
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(.chartBarStrong)
            .frame(width: 44, height: 44)
            .background(.pastelSky, in: .rect(cornerRadius: 44 * Radius.tileShare))
            .accessibilityHidden(true)
    }
}

/// The frame of every card. Says so when its last answer couldn't be saved: the toast may be replaced by the next card's.
private struct ReviewCard<Content: View>: View {
    let item: ReviewItem
    let queue: ReviewQueue
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.page) {
            content
            if queue.failed.contains(item) {
                Label("This couldn’t be saved. Try again.", systemImage: "exclamationmark.circle.fill")
                    .textStyle(.detail)
                    .fontWeight(.semibold)
                    .foregroundStyle(.danger)
            }
        }
        .card(radius: Radius.smallCard, padding: Spacing.page)
    }
}

private struct CardHead<Leading: View>: View {
    let title: String
    let detail: [String]
    var paise: Int?
    var isRefund = false
    @ViewBuilder let tile: Leading
    /// With less than this next to the amount, the amount goes under the words: long names would be a narrow column of broken words.
    @ScaledMetric(relativeTo: .body) private var wordsWidth = 130

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.medium) {
                tile
                words.frame(idealWidth: wordsWidth, maxWidth: .infinity, alignment: .leading)
                if let paise { VStack(alignment: .trailing, spacing: Spacing.tight) { amount(paise) } }
            }
            AdaptiveStack {
                tile
                VStack(alignment: .leading, spacing: Spacing.tight) {
                    words
                    if let paise { FlowLayout(lineSpacing: Spacing.tight) { amount(paise) } }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .multilineTextAlignment(.leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).textStyle(.body).fontWeight(.bold)
            Text(detail.filter { !$0.isEmpty }.joined(separator: " · ")).textStyle(.detail).foregroundStyle(.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func amount(_ paise: Int) -> some View {
        Text(Money.rupees(paise)).textStyle(.body).fontWeight(.bold).lineLimit(1).minimumScaleFactor(0.5).layoutPriority(1)
        if isRefund { Pill("refund") }
    }
}
