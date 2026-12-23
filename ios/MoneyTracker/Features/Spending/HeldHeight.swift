import SwiftUI

/// Keeps a page long enough to stay where it is when a list on it gets shorter. The extra room goes away as you scroll up.
@Observable
final class HeldHeight {
    fileprivate private(set) var height: CGFloat = 0
    @ObservationIgnored private var visibleBottom: CGFloat = 0

    /// Call before the change.
    func hold() { height = visibleBottom }

    func release() { height = 0 }

    fileprivate func scrolled(to bottom: CGFloat) {
        visibleBottom = bottom
        if height > bottom { height = max(0, bottom) }
    }
}

extension View {
    /// For the content of a scroll view.
    func holdsHeight(_ held: HeldHeight) -> some View { modifier(HeldContent(held: held)) }

    /// For the scroll view itself.
    func measuresHeight(for held: HeldHeight) -> some View {
        onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top + $0.containerSize.height } action: { held.scrolled(to: $1) }
    }
}

private struct HeldContent: ViewModifier {
    let held: HeldHeight

    func body(content: Content) -> some View { content.frame(minHeight: held.height, alignment: .top) }
}
