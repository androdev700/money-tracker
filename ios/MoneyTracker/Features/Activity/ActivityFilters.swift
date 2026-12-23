import SwiftUI

/// The filters as glass chips, which wrap onto as many lines as they need.
/// Not in a `GlassEffectContainer`: a menu opened from inside one ignores taps wherever it covers another of the container's glass controls.
struct ActivityFilters: View {
    /// Counts the picks, for the haptic.
    @Binding var picks: Int
    let showsClear: Bool
    let onClear: () -> Void
    @State private var isPickingMonth = false
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let filter = app.activityFilter
        FlowLayout(spacing: 6) {
            Button { isPickingMonth = true } label: {
                ChipLabel(filter.month.map(Labels.month) ?? "All time", isActive: filter.month != nil) { Image(systemName: "calendar") }
            }
            .chip()
            .accessibilityLabel("Time")
            .accessibilityValue(filter.month.map(Labels.month) ?? "All time")

            CategoryMenu(selected: pick(\.category))

            Menu {
                choices(TxnFilter.Kind.choices, pick(\.kind)) { ($0.title, $0.detail) }
            } label: {
                ChipLabel(filter.kind.title, isActive: filter.kind != .counted)
            }
            .chip()
            .accessibilityLabel("Type")
            .accessibilityValue(filter.kind.title)

            Menu {
                choices([nil, .email, .manual], pick(\.source)) { source in
                    guard let source else { return ("Email + You", "Everything") }
                    return (source.title, source.detail)
                }
            } label: {
                ChipLabel(filter.source.map { "Added by \($0.title)" } ?? "Email + You", isActive: filter.source != nil)
            }
            .chip()
            .accessibilityLabel("Added by")
            .accessibilityValue(filter.source?.title ?? "Email + You")

            if showsClear {
                Button(action: onClear) { ChipLabel("Clear all", isActive: false, opens: false) }
                    .chip()
                    .glassEffectTransition(.materialize)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .smooth, value: filter)
        .animation(reduceMotion ? nil : .smooth, value: showsClear)
        .sheet(isPresented: $isPickingMonth) {
            MonthSheet(selected: filter.month, allowsAll: true, title: "Time") { pick(\.month).wrappedValue = $0 }
        }
    }

    private func pick<Value: Equatable>(_ path: WritableKeyPath<TxnFilter, Value>) -> Binding<Value> {
        Binding {
            app.activityFilter[keyPath: path]
        } set: {
            guard $0 != app.activityFilter[keyPath: path] else { return }
            app.activityFilter[keyPath: path] = $0
            picks += 1
        }
    }

    private func choices<Value: Hashable>(_ values: [Value], _ selected: Binding<Value>, words: @escaping (Value) -> (title: String, detail: String)) -> some View {
        ForEach(values, id: \.self) { value in
            MenuChoice(value: value, selected: selected) {
                Text(words(value).title)
                Text(words(value).detail)
            }
        }
    }
}

/// A menu item with a checkmark when it is the one that is on. Tapping that one again keeps it on.
private struct MenuChoice<Value: Equatable, Words: View>: View {
    let value: Value
    @Binding var selected: Value
    @ViewBuilder let words: Words

    var body: some View {
        Toggle(isOn: Binding { selected == value } set: { _ in selected = value }) { words }
    }
}

private struct CategoryMenu: View {
    @Binding var selected: CategoryFilter?
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Menu {
            MenuChoice(value: nil, selected: $selected) { Label("All categories", systemImage: "square.grid.2x2") }
            ForEach(app.pickableCategories) { category in
                MenuChoice(value: .id(category.id), selected: $selected) { Label { Text(category.title) } icon: { MenuArt.image(category.icon, scheme) } }
            }
            MenuChoice(value: .uncategorised, selected: $selected) { Label { Text("Uncategorised") } icon: { MenuArt.image(nil, scheme) } }
        } label: {
            ChipLabel(title, isActive: selected != nil) {
                if selected != nil { Illustration(icon: icon, width: 24, sparkles: false) }
            }
        }
        .chip()
        .accessibilityLabel("Category")
        .accessibilityValue(title)
    }

    private var icon: String? {
        if case .id(let id) = selected { app.category(id)?.icon } else { nil }
    }

    private var title: String {
        switch selected {
        case nil: "All categories"
        case .uncategorised: "Uncategorised"
        case .id(let id): app.category(id)?.title ?? "Category"
        }
    }
}

/// A category's drawing or emoji at the size of a menu's icons. It has to be a bitmap: a menu shows a catalogue image at its full size,
/// and an item with an image drawn by SwiftUI can't be tapped or read by VoiceOver.
private enum MenuArt {
    private static let side: CGFloat = 26

    static func image(_ icon: String?, _ scheme: ColorScheme) -> Image {
        let box = CGRect(x: 0, y: 0, width: side, height: side)
        let image = UIGraphicsImageRenderer(size: box.size).image { _ in
            if let art = Art(icon: icon) {
                UIImage(named: art.asset(), in: nil, compatibleWith: UITraitCollection(userInterfaceStyle: UIUserInterfaceStyle(scheme)))?.draw(in: box)
            } else {
                let emoji = NSAttributedString(string: icon ?? "", attributes: [.font: UIFont.systemFont(ofSize: side * 0.8)])
                let size = emoji.size()
                emoji.draw(at: CGPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
            }
        }
        return Image(uiImage: image.withRenderingMode(.alwaysOriginal))
    }
}

private struct ChipLabel<Leading: View>: View {
    let text: String
    let isActive: Bool
    let opens: Bool
    let leading: Leading

    init(_ text: String, isActive: Bool, opens: Bool = true, @ViewBuilder leading: () -> Leading = { EmptyView() }) {
        self.text = text
        self.isActive = isActive
        self.opens = opens
        self.leading = leading()
    }

    var body: some View {
        HStack(spacing: 5) {
            leading
            Text(text).lineLimit(1).minimumScaleFactor(0.5)
            if opens { Image(systemName: "chevron.down").imageScale(.small).opacity(0.7) }
        }
        .textStyle(.detail)
        .fontWeight(.semibold)
        .foregroundStyle(isActive ? .onAccentSoft : .ink)
        .padding(.horizontal, 13)
        .frame(minHeight: 44)
        // Not the glass's own tint, which only changes a second after the menu has closed.
        .background(.accentSoft.opacity(isActive ? 0.85 : 0), in: .capsule)
        .contentShape(.capsule)
    }
}

private extension View {
    func chip() -> some View { buttonStyle(.plain).glassEffect(.regular.interactive(), in: .capsule) }
}
