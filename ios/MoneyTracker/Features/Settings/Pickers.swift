import SwiftUI

/// Picks a category's icon from drawings and emoji, or takes any emoji from the keyboard, then closes.
struct IconSheet: View {
    let selected: String
    let color: String
    let onPick: (String) -> Void
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetPage("Pick an icon") {
            TextField("Search icons, or type an emoji", text: $text, prompt: Text("Search, or type an emoji").foregroundStyle(.muted))
                .autocorrectionDisabled()
                .accessibilityLabel("Search icons, or type an emoji")
                .submitLabel(.done)
                .onSubmit { if let typed = Icons.emoji(in: text), !Icons.isTooLong(typed) { pick(typed) } }
                .fieldBox()
            if let typed = Icons.emoji(in: text) {
                if Icons.isTooLong(typed) { note("\(typed) can’t be used as an icon. Try another emoji.") } else { use(typed) }
            } else {
                suggestions
            }
        }
    }

    private func use(_ typed: String) -> some View {
        Button { pick(typed) } label: {
            HStack(spacing: Spacing.page) {
                Tile(icon: typed, color: color, size: .large)
                Text("Use this icon").textStyle(.body).fontWeight(.semibold)
            }
            .card(radius: Radius.smallCard, padding: Spacing.medium)
        }
        .buttonStyle(.press)
    }

    @ViewBuilder private var suggestions: some View {
        let icons = Icons.matching(text)
        if icons.isEmpty { note("No icon for “\(text)”. Type or paste an emoji instead.") }
        grid("Drawings", icons.filter { Art(icon: $0.emoji) != nil }, width: 40)
        grid("Emoji", icons.filter { Art(icon: $0.emoji) == nil }, width: 44)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .textStyle(.detail)
            .foregroundStyle(.ink2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }

    @ViewBuilder private func grid(_ title: String, _ icons: [(emoji: String, words: String)], width: CGFloat) -> some View {
        if !icons.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.small) {
                Text(title).textStyle(.overline).foregroundStyle(.ink2).accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: Spacing.tight)], spacing: Spacing.tight) {
                    ForEach(icons, id: \.emoji) { icon in
                        let isSelected = icon.emoji == selected
                        Button { pick(icon.emoji) } label: {
                            Illustration(icon: icon.emoji, width: width, sparkles: false)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(isSelected ? Color.tint(color) : .clear, in: .rect(cornerRadius: Radius.input))
                                .overlay { if isSelected { RoundedRectangle(cornerRadius: Radius.input).strokeBorder(.accent, lineWidth: 2) } }
                                .contentShape(.rect)
                        }
                        .buttonStyle(.press)
                        .accessibilityLabel(String(icon.words.prefix { $0 != " " }))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func pick(_ emoji: String) {
        dismiss()
        onPick(emoji)
    }
}

/// Picks a category's colour, then closes.
struct ColourSheet: View {
    let category: Category
    let onPick: (String) -> Void
    @ScaledMetric(relativeTo: .caption2) private var cellWidth = 76
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetPage("\(category.title) colour", height: 420) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cellWidth), spacing: Spacing.tight)], spacing: Spacing.tight) {
                ForEach(Palette.options(current: category.color), id: \.hex) { colour in
                    let isSelected = colour.hex == category.color
                    Button { pick(colour.hex) } label: {
                        VStack(spacing: Spacing.small) {
                            Tile(icon: category.icon, color: colour.hex)
                            HStack(spacing: 6) {
                                Circle().fill(Color(hex: colour.hex) ?? .muted).frame(width: 10, height: 10)
                                Text(colour.name).textStyle(.tab)
                            }
                        }
                        .foregroundStyle(isSelected ? .onAccentSoft : .ink2)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.medium)
                        .background(isSelected ? .accentSoft : .clear, in: .rect(cornerRadius: Radius.smallCard))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.press)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    private func pick(_ hex: String) {
        dismiss()
        if hex != category.color { onPick(hex) }
    }
}
