import SwiftUI

extension View {
    /// Shrinks a little while pressed. For a custom `ButtonStyle`; plain buttons use `.buttonStyle(.press)`.
    func pressEffect(_ isPressed: Bool) -> some View { modifier(PressEffect(isPressed: isPressed)) }

    /// Rises into place, each `index` a little later than the one before. Not for long lazy lists: rows would rise again on every scroll.
    func riseIn(_ index: Int = 0) -> some View { modifier(Entrance(y: 8, animation: .glide.delay(Double(min(index, 8)) * 0.03))) }

    /// Pops into place, for drawings.
    func popIn() -> some View { modifier(Entrance(scale: 0.6, angle: .degrees(-8), animation: .pop)) }
}

extension Animation {
    /// Replaces every movement while Reduce Motion is on.
    static let fade = Animation.easeOut(duration: 0.2)

    /// Not for changes that push other things aside: those get no animation, and `.transition(.fade)` on what comes and goes.
    func orFade(_ reduceMotion: Bool) -> Animation { reduceMotion ? .fade : self }
}

extension AnyTransition {
    /// Fades by itself, also in a change that isn't animated.
    static let fade = AnyTransition.opacity.animation(.fade)
}

extension View {
    /// The digits of a `Text` roll to a new number.
    func rolls(to number: Double) -> some View { modifier(Rolling(transition: .numericText(value: number), value: number)) }

    /// The same for words with digits in them.
    func rolls(with text: String) -> some View { modifier(Rolling(transition: .numericText(), value: text)) }
}

private struct Rolling<Value: Equatable>: ViewModifier {
    let transition: ContentTransition
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .contentTransition(reduceMotion ? .opacity : transition)
            .animation(.smooth.orFade(reduceMotion), value: value)
    }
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
            .onAppear { withAnimation(animation.orFade(reduceMotion)) { hasEntered = true } }
    }
}

/// A total that rolls to its new value, on one line and set smaller when it doesn't fit.
struct AmountText: View {
    let paise: Int
    var style = TextStyle.display

    init(_ paise: Int, style: TextStyle = .display) {
        self.paise = paise
        self.style = style
    }

    var body: some View {
        Text(Money.signed(paise))
            .textStyle(style)
            .lineLimit(1)
            .minimumScaleFactor(0.3)
            .rolls(to: Double(paise))
    }
}
