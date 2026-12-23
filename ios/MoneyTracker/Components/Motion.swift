import SwiftUI

extension View {
    /// Shrinks a little while pressed. For a custom `ButtonStyle`; plain buttons use `.buttonStyle(.press)`.
    func pressEffect(_ isPressed: Bool) -> some View { modifier(PressEffect(isPressed: isPressed)) }

    /// Rises into place, each `index` a little later than the one before. Not for long lazy lists: rows would rise again on every scroll.
    func riseIn(_ index: Int = 0) -> some View { modifier(Entrance(y: 8, animation: .glide.delay(Double(min(index, 8)) * 0.03))) }

    /// Pops into place, for drawings.
    func popIn() -> some View { modifier(Entrance(scale: 0.6, angle: .degrees(-8), animation: .pop)) }
}

private struct PressEffect: ViewModifier {
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(isPressed && reduceMotion ? 0.7 : 1)
            .animation(.easeOut(duration: 0.12), value: isPressed)
    }
}

private struct Entrance: ViewModifier {
    var y: CGFloat = 0
    var scale: CGFloat = 1
    var angle = Angle.zero
    let animation: Animation
    @State private var hasEntered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let isInPlace = hasEntered || reduceMotion
        content
            .offset(y: isInPlace ? 0 : y)
            .scaleEffect(isInPlace ? 1 : scale)
            .rotationEffect(isInPlace ? .zero : angle)
            .opacity(hasEntered ? 1 : 0)
            .onAppear { withAnimation(reduceMotion ? .easeOut(duration: 0.2) : animation) { hasEntered = true } }
    }
}

/// A total that rolls to its new value, on one line and set smaller when it doesn't fit.
struct AmountText: View {
    let paise: Int
    var style = TextStyle.display
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ paise: Int, style: TextStyle = .display) {
        self.paise = paise
        self.style = style
    }

    var body: some View {
        Text(Money.signed(paise))
            .textStyle(style)
            .lineLimit(1)
            .minimumScaleFactor(0.3)
            .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(paise)))
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .smooth, value: paise)
    }
}
