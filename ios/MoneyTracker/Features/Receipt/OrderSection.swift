import SwiftUI

/// "What you bought": the order behind a spend. Filing an item again teaches that product's category.
struct OrderSection: View {
    let txnId: Int
    let saving: ReceiptWrite?
    let save: (ReceiptWrite, @escaping () async -> Bool) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var order: Order?
    @State private var loadFailed = false
    @State private var editing: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            if let order {
                SectionHeading("What you bought") {
                    Text(order.store ?? order.source).textStyle(.detail).foregroundStyle(.muted).lineLimit(1)
                }
                VStack(spacing: 0) {
                    ForEach(order.items) { item in
                        OrderItemRow(item: item, isFood: order.kind == .food, isEditing: editing == item.id) {
                            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .glide) { editing = editing == item.id ? nil : item.id }
                        } onPick: { file(item, under: $0) }
                        Color.line.frame(height: 1)
                    }
                    AdaptiveStack(stackedSpacing: 0) {
                        Text("Order total").foregroundStyle(.ink2).frame(maxWidth: .infinity, alignment: .leading)
                        Text(Money.rupees(order.totalPaise)).fontWeight(.bold)
                    }
                    .textStyle(.detail)
                    .padding(.vertical, 14)
                    .accessibilityElement(children: .combine)
                }
                .padding(.horizontal, Spacing.page)
                .background(.sunken, in: .rect(cornerRadius: Radius.smallCard))
                Button { unlink(order) } label: {
                    Text("Not this order? Remove its details").underline(color: .muted).fontWeight(.regular).multilineTextAlignment(.leading)
                }
                .buttonStyle(.text(.ink2))
            } else if loadFailed {
                SectionHeading("What you bought", hint: "Couldn’t load this order")
            } else {
                SkeletonBlock(height: 150, radius: Radius.smallCard).loading()
            }
        }
        .disabled(saving != nil)
        .task(id: app.version) {
            do {
                order = try await app.request { try await $0.order(ofTransaction: txnId) }
                loadFailed = false
            } catch is CancellationError {
            } catch {
                loadFailed = true
            }
        }
    }

    private func file(_ item: OrderItem, under categoryId: Int) {
        save(.item(item.id)) {
            var items: [OrderItem] = []
            guard await app.spends.perform("\(item.name.prefix(28)) filed — remembered for next time", { items = try await $0.refileItem(item.id, to: categoryId) }) else { return false }
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .glide) {
                order?.items = items
                editing = nil
            }
            return true
        }
    }

    private func unlink(_ order: Order) {
        save(.unlink) {
            guard await app.spends.perform("Order details removed from this spend", { try await $0.unlinkOrder(order.id) }) else { return false }
            // The buttons stay disabled until the spend has let go of its order too.
            try? await app.spends.load(txnId)
            return true
        }
    }
}

private struct OrderItemRow: View {
    let item: OrderItem
    let isFood: Bool
    let isEditing: Bool
    let onToggle: () -> Void
    let onPick: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            AdaptiveStack {
                VStack(alignment: .leading, spacing: 2) {
                    let quantity = Text(item.qty > 1 ? " ×\(item.qty)" : "").fontWeight(.regular).foregroundStyle(.muted)
                    Text("\(Text(item.name).fontWeight(.semibold))\(quantity)")
                    if let price = item.pricePaise { Text(Money.rupees(price * item.qty)).foregroundStyle(.muted) }
                }
                .textStyle(.detail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                // What was in a meal is always food.
                if !isFood { category }
            }
            .frame(minHeight: 44)
            if isEditing { CategoryChips(selected: item.categoryId, isOnCard: true, onPick: onPick).transition(.opacity) }
        }
        .padding(.vertical, Spacing.medium)
    }

    private var category: some View {
        Button(action: onToggle) {
            HStack(spacing: 6) {
                Tile(icon: item.categoryIcon, color: item.categoryColor, size: .small)
                Text(item.categoryName?.capitalisedFirst ?? "Pick").textStyle(.detail).fontWeight(.semibold)
            }
            .padding(.leading, 6)
            .padding(.trailing, 14)
            .frame(minHeight: 44)
            .background(.bg, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.press)
        .layoutPriority(1)
        .accessibilityLabel("Category of \(item.name): \(item.categoryName?.capitalisedFirst ?? "none")")
        .accessibilityValue(isEditing ? "Expanded" : "Collapsed")
    }
}
