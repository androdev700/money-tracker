import SwiftUI

extension View {
    /// A content card: `.sunken`, a pastel or `.tint(category.color)`. On a pastel or tint, quiet text is `.onTint`, because `.muted` is too faint.
    func card(_ color: Color = .sunken, radius: CGFloat = Radius.card, padding: CGFloat = Spacing.card) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color, in: .rect(cornerRadius: radius))
    }

    /// The box around a text field. `.bg` on a sunken card.
    func fieldBox(_ color: Color = .sunken) -> some View {
        self
            .textStyle(.body)
            .foregroundStyle(.ink)
            .padding(.horizontal, Spacing.page)
            .padding(.vertical, Spacing.medium)
            .frame(minHeight: 52)
            .background(color, in: .rect(cornerRadius: Radius.input))
    }
}

extension View {
    /// The line above every row of a list but the first.
    func rowLine(_ isShown: Bool) -> some View {
        overlay(alignment: .top) { if isShown { Color.line.frame(height: 1) } }
    }
}

/// A section's title, with what goes on the right of it: a `.text()` button, a detail or a count.
struct SectionHeading<Trailing: View>: View {
    let title: String
    let hint: String?
    let trailing: Trailing

    init(_ title: String, hint: String? = nil, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.hint = hint
        self.trailing = trailing()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            AdaptiveStack(stackedSpacing: 0) {
                Text(title)
                    .textStyle(.heading)
                    .foregroundStyle(.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                trailing.layoutPriority(1)
            }
            if let hint { Text(hint).textStyle(.detail).foregroundStyle(.muted) }
        }
    }
}
