import SwiftUI

/// Goes above the tab bar. Shows `app.toast` in a glass capsule, which a swipe down dismisses.
struct ToastHost: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            if let toast = app.toast {
                ToastView(toast: toast)
                    // Any larger and it would cover the screen.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                    .id(toast.id)
                    .transition(reduceMotion ? AnyTransition.opacity : .opacity.combined(with: .offset(y: 24)).combined(with: .scale(scale: 0.96)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Spacing.page)
        .animation(.pop.orFade(reduceMotion), value: app.toast?.id)
        .feedback(for: app.undos)
    }
}

private struct ToastView: View {
    let toast: Toast
    @State private var drag: CGFloat = 0
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dynamicTypeSize) private var textSize

    /// A capsule while the message is on one line.
    private let shape = RoundedRectangle(cornerRadius: 26)

    var body: some View {
        AdaptiveStack {
            HStack(spacing: Spacing.small) {
                if toast.tone == .failure { Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.danger).accessibilityLabel("Error") }
                Text(toast.message).fixedSize(horizontal: false, vertical: true)
            }
            if let action = toast.action {
                Button(action.label, action: app.runToastAction)
                    .buttonStyle(ToastButtonStyle())
            }
        }
        .textStyle(.detail)
        .fontWeight(.medium)
        .foregroundStyle(.ink)
        .padding(.leading, 20)
        .padding(.trailing, toast.action == nil || textSize.isAccessibilitySize ? 20 : 4)
        .padding(.vertical, textSize.isAccessibilitySize ? Spacing.medium : 4)
        .frame(minHeight: 52)
        .modifier(ToastBackground(shape: shape, isSolid: reduceTransparency))
        .frame(maxWidth: 420)
        .offset(y: drag)
        .gesture(
            DragGesture()
                .onChanged { drag = max($0.translation.height, $0.translation.height / 6) }
                .onEnded { value in
                    if value.translation.height > 20 || value.predictedEndTranslation.height > 60 { app.dismissToast() } else { withAnimation(.pop) { drag = 0 } }
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { app.dismissToast() }
    }
}

private struct ToastBackground: ViewModifier {
    let shape: RoundedRectangle
    let isSolid: Bool

    func body(content: Content) -> some View {
        if isSolid { content.background(.card, in: shape).floating(in: shape) } else { content.glassEffect(.regular, in: shape) }
    }
}

private struct ToastButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .padding(.horizontal, Spacing.card)
            .frame(minHeight: 44)
            .background(.pastelMint, in: .capsule)
            .contentShape(.capsule)
            .pressEffect(configuration.isPressed)
    }
}
