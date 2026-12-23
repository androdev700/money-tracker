import SwiftUI

/// A drawing with a message, where there is nothing to list.
struct EmptyState: View {
    private let picture: Illustration
    private let title: String
    private let detail: String
    private let action: (label: String, run: () -> Void)?

    /// Pictures are `Illustration`s, about 112 wide.
    init(_ picture: Illustration, title: String, detail: String, action: (label: String, run: () -> Void)? = nil) {
        self.picture = picture
        self.title = title
        self.detail = detail
        self.action = action
    }

    var body: some View {
        VStack(spacing: 0) {
            picture
            Text(title)
                .textStyle(.heading)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Spacing.page)
            Text(detail)
                .textStyle(.detail)
                .foregroundStyle(.ink2)
                .frame(maxWidth: 320)
                .padding(.top, Spacing.tight)
            if let action {
                Button(action.label, action: action.run)
                    .buttonStyle(.pill(isLarge: true))
                    .padding(.top, 24)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, Spacing.medium)
        .frame(maxWidth: .infinity)
    }
}

/// A quiet line where a list has nothing to show.
struct Note: View {
    private let text: String
    private let padding: CGFloat

    init(_ text: String, padding: CGFloat = 40) {
        self.text = text
        self.padding = padding
    }

    var body: some View {
        Text(text)
            .textStyle(.detail)
            // Not muted: some stand on a glass sheet with dark buttons behind it.
            .foregroundStyle(.ink2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, padding)
    }
}

/// Where data should have been. "Try again" makes every screen load again.
struct LoadFailed: View {
    var title = "Couldn’t load this"
    @Environment(AppModel.self) private var app

    var body: some View {
        EmptyState(
            Illustration(icon: nil, width: 112), title: title, detail: "Check your connection and try again.",
            action: ("Try again", app.refresh)
        )
    }
}
