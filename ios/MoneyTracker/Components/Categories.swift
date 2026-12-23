import SwiftUI

extension AppModel {
    /// The categories a spend can be filed under.
    var pickableCategories: [Category] { categories.filter { !$0.archived } }
}

/// Every category as a chip.
struct CategoryChips: View {
    let selected: Int?
    /// On a sunken card the chips are white, and a little smaller.
    var isOnCard = false
    let onPick: (Int) -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        FlowLayout(spacing: 6, lineSpacing: isOnCard ? 0 : 2) {
            ForEach(app.pickableCategories) { category in
                let isSelected = category.id == selected
                Button { onPick(category.id) } label: {
                    HStack(spacing: 6) {
                        Tile(icon: category.icon, color: category.color, size: .small, isRound: true)
                        Text(category.title).textStyle(.detail).fontWeight(.semibold)
                    }
                    .padding(.leading, 3)
                    .padding(.trailing, 14)
                    .frame(minHeight: isOnCard ? 36 : 40)
                    .foregroundStyle(isSelected ? .onAccent : .ink)
                    .background(isSelected ? .accent : isOnCard ? .bg : .sunken, in: .capsule)
                    // Up to a 44 point target.
                    .padding(.vertical, isOnCard ? 4 : 2)
                    .contentShape(.rect)
                }
                .buttonStyle(.press)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

/// A month's categories with their totals, two to a line. Tapping the selected one clears it.
struct CategoryPills: View {
    let rows: [Summary.CategoryTotal]
    @Binding var selected: CategoryFilter?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        // Over a third each, so a third one never fits.
        FlowLayout(minimumShare: textSize.isAccessibilitySize ? 1 : 0.34) {
            ForEach(rows) { row in
                let filter = row.categoryId.map(CategoryFilter.id) ?? .uncategorised
                let isSelected = filter == selected
                Button { selected = isSelected ? nil : filter } label: {
                    AdaptiveStack(spacing: Spacing.small, stackedSpacing: 0) {
                        HStack(spacing: Spacing.small) {
                            Circle()
                                .fill(row.color.flatMap(Color.init(hex:)) ?? .muted)
                                .frame(width: 8, height: 8)
                                .padding(2)
                                .background(.bg, in: .circle)
                            Text(row.name?.capitalisedFirst ?? "Uncategorised")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Text(Money.signed(row.total))
                            .fontWeight(.semibold)
                            .foregroundStyle(isSelected ? .onAccent : row.total < 0 ? .good : .ink)
                            .layoutPriority(1)
                            .accessibilityLabel(Money.signed(row.total) + (row.total < 0 ? " net refund" : ""))
                    }
                    .textStyle(.detail)
                    .lineLimit(1)
                    .minimumScaleFactor(textSize.isAccessibilitySize ? 0.5 : 1)
                    .padding(.horizontal, textSize.isAccessibilitySize ? Spacing.card : 14)
                    .padding(.vertical, textSize.isAccessibilitySize ? Spacing.small : 0)
                    .frame(minHeight: 48)
                    .foregroundStyle(isSelected ? .onAccent : .ink)
                    .background(isSelected ? .accent : .sunken, in: .rect(cornerRadius: 24))
                    .contentShape(.rect(cornerRadius: 24))
                }
                .buttonStyle(.press)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter by category")
    }
}

/// Picks a category for a spend, then closes. Show it with `.sheet`.
struct CategorySheet: View {
    let selected: Int?
    /// The shop to offer "Always use for", or nil not to offer it.
    var merchant: String?
    let onPick: (_ categoryId: Int, _ learn: Bool) -> Void
    @State private var learn = false
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetPage("Category") {
            if let merchant { LearnToggle(merchant: merchant, isOn: $learn) }
            VStack(spacing: Spacing.tight) {
                ForEach(app.pickableCategories) { category in
                    OptionRow(category.title, isSelected: category.id == selected) {
                        dismiss()
                        onPick(category.id, learn)
                    } leading: {
                        Tile(icon: category.icon, color: category.color, size: .small)
                    }
                }
            }
        }
    }
}

/// Whether a category also goes for everything else at this shop.
struct LearnToggle: View {
    let merchant: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Always use for “\(merchant)”").fontWeight(.semibold).foregroundStyle(.ink)
                Text(isOn ? "Past and future spends move too" : "Off: only this spend changes").foregroundStyle(.muted)
            }
            .textStyle(.detail)
        }
        .tint(.good)
        .card(radius: Radius.input, padding: Spacing.page)
    }
}
