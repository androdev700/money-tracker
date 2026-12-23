import SwiftUI

/// The inside of a sheet: a title, a close button and content that scrolls. The system draws the glass.
struct SheetPage<Content: View>: View {
    private let title: String
    private let content: Content
    private let hasHeight: Bool
    @ScaledMetric private var height: CGFloat
    @Environment(\.dismiss) private var dismiss

    /// Opens at `height`, which grows with the text size, or at half the screen. Can always be pulled up to the full screen.
    init(_ title: String, height: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
        hasHeight = height != nil
        _height = ScaledMetric(wrappedValue: height ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.page) { content }
                    .padding(.horizontal, Spacing.page)
                    .padding(.vertical, Spacing.small)
                    .foregroundStyle(.ink)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        .presentationDetents(hasHeight ? [.height(height), .large] : [.medium, .large])
    }
}

/// One choice in a sheet.
struct OptionRow<Leading: View>: View {
    private let title: String
    private let detail: String?
    private let isSelected: Bool
    private let action: () -> Void
    private let leading: Leading

    init(
        _ title: String, detail: String? = nil, isSelected: Bool = false, action: @escaping () -> Void,
        @ViewBuilder leading: () -> Leading = { EmptyView() }
    ) {
        self.title = title
        self.detail = detail
        self.isSelected = isSelected
        self.action = action
        self.leading = leading()
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium) {
                leading
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).textStyle(.body).fontWeight(.semibold)
                    if let detail { Text(detail).textStyle(.detail).foregroundStyle(isSelected ? .onAccentSoft : .muted) }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isSelected { Image(systemName: "checkmark").fontWeight(.bold).accessibilityHidden(true) }
            }
            .padding(.horizontal, Spacing.medium)
            .padding(.vertical, Spacing.small)
            .frame(minHeight: 56)
            .foregroundStyle(isSelected ? .onAccentSoft : .ink)
            .background(isSelected ? .accentSoft : .clear, in: .rect(cornerRadius: Radius.input))
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
