import SwiftUI

// The colours of web/src/styles.css are colour sets in Assets.xcassets/Colors. Xcode generates `Color.ink`, `Color.pastelMint` and so on;
// `Color.accent` is AccentColor.

nonisolated extension Color {
    /// "#e8590c", as the server sends a category's colour.
    init?(hex: String) {
        guard hex.count == 7, hex.hasPrefix("#"), let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        self.init(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}

extension Color {
    /// The background of a category's tile or card. nil is a spend without a category.
    static func tint(_ hex: String?) -> Color {
        let base = UIColor.bg, full = hex.flatMap { Color(hex: $0) }.map { UIColor($0) } ?? .muted
        // Not on the main actor: SwiftUI may resolve colours on another thread.
        return Color(uiColor: UIColor { @Sendable traits in
            let page = Color(uiColor: base.resolvedColor(with: traits)), colour = Color(uiColor: full.resolvedColor(with: traits))
            // .perceptual is OKLab, like the web's color-mix.
            return UIColor(page.mix(with: colour, by: traits.userInterfaceStyle == .dark ? 0.3 : 0.22, in: .perceptual))
        })
    }
}

nonisolated enum Radius {
    static let card: CGFloat = 28
    static let smallCard: CGFloat = 24
    static let input: CGFloat = 18
    static let sheet: CGFloat = 32
    static let skeleton: CGFloat = 12
    /// Of a tile's side.
    static let tileShare: CGFloat = 0.36
}

nonisolated enum Spacing {
    /// Between lines of one thing.
    static let tight: CGFloat = 4
    static let small: CGFloat = 8
    /// Between a row's tile and its text, and between cards.
    static let medium: CGFloat = 12
    /// From the screen's edge, and inside small cards.
    static let page: CGFloat = 16
    /// Inside cards.
    static let card: CGFloat = 20
    static let section: CGFloat = 32
}

enum TextStyle {
    /// The one big amount of a screen.
    case display
    case title, heading
    /// An amount on a card.
    case amount
    case body, detail, tab
    /// Small capitals above a heading.
    case overline

    fileprivate var font: Font {
        switch self {
        case .display, .title: .largeTitle.weight(.heavy)
        case .heading: .title2.weight(.bold)
        case .amount: .title.weight(.heavy)
        case .body: .body.weight(.medium)
        case .detail: .subheadline
        case .tab, .overline: .caption2.weight(.semibold)
        }
    }
}

private struct TextStyleModifier: ViewModifier {
    let style: TextStyle
    @ScaledMetric(relativeTo: .largeTitle) private var displaySize = 44

    func body(content: Content) -> some View {
        content
            .font((style == .display ? .system(size: displaySize, weight: .heavy) : style.font).monospacedDigit())
            .kerning(style == .overline ? 1.3 : 0)
            .textCase(style == .overline ? .uppercase : nil)
    }
}

extension View {
    /// Digits are monospaced in every style. For another weight, add `.fontWeight` after it.
    func textStyle(_ style: TextStyle) -> some View { modifier(TextStyleModifier(style: style)) }

    /// For things that float above the page without glass: a shadow in light, a hairline in dark.
    func floating(in shape: some InsettableShape) -> some View { modifier(Floating(shape: shape)) }
}

private struct Floating<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .overlay { if scheme == .dark { shape.strokeBorder(Color.line) } }
            .shadow(color: scheme == .dark ? .clear : Color(red: 16 / 255, green: 38 / 255, blue: 31 / 255, opacity: 0.12), radius: 15, y: 8)
    }
}

extension Animation {
    /// The web's --ease-out: things that slide in or grow.
    static let glide = Animation.timingCurve(0.2, 0.9, 0.3, 1, duration: 0.32)
    /// The web's --spring: things that pop in.
    static let pop = Animation.spring(duration: 0.5, bounce: 0.35)
}
