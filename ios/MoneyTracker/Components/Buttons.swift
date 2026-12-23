import SwiftUI

extension ButtonStyle where Self == PressStyle {
    /// Only the press effect, for cards and other buttons that draw themselves.
    static var press: PressStyle { PressStyle() }
}

extension ButtonStyle where Self == PillButtonStyle {
    static func pill(_ fill: PillFill = .accent, isLarge: Bool = false, fillsWidth: Bool = false) -> PillButtonStyle {
        PillButtonStyle(fill: fill, isLarge: isLarge, fillsWidth: fillsWidth)
    }
}

extension ButtonStyle where Self == TextButtonStyle {
    /// Words only, such as "See all".
    static func text(_ color: Color = .good) -> TextButtonStyle { TextButtonStyle(color: color) }
}

enum PillFill {
    /// The main action, or the option that is on.
    case accent
    /// On the page.
    case sunken
    /// On a sunken card.
    case page
    /// On a pastel card.
    case veil
    /// A filter that is on.
    case soft

    fileprivate var background: Color {
        switch self {
        case .accent: .accent
        case .sunken: .sunken
        case .page: .bg
        case .veil: .veil
        case .soft: .accentSoft
        }
    }

    fileprivate var text: Color {
        switch self {
        case .accent: .onAccent
        case .soft: .onAccentSoft
        case .sunken, .page, .veil: .ink
        }
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.pressEffect(configuration.isPressed) }
}

struct PillButtonStyle: ButtonStyle {
    let fill: PillFill
    let isLarge: Bool
    let fillsWidth: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(isLarge ? .body : .detail)
            .fontWeight(.semibold)
            .multilineTextAlignment(.center)
            .padding(.horizontal, isLarge ? 28 : 18)
            .padding(.vertical, Spacing.small)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: isLarge ? 50 : 44)
            .foregroundStyle(fill.text)
            .background(fill.background, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : 0.5)
            .pressEffect(configuration.isPressed)
    }
}

struct TextButtonStyle: ButtonStyle {
    let color: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.detail)
            .fontWeight(.semibold)
            .foregroundStyle(color)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            .opacity(isEnabled ? 1 : 0.5)
            .pressEffect(configuration.isPressed)
    }
}

extension View {
    /// Swaps a button's words for a spinner, at the same size.
    func spinner(_ isShown: Bool) -> some View { opacity(isShown ? 0 : 1).overlay { if isShown { ProgressView() } } }
}

/// Buttons side by side, or under each other when their words don't fit. Give them `fillsWidth: true`.
struct ButtonRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.small) { content }
            VStack(spacing: Spacing.small) { content }
        }
    }
}
