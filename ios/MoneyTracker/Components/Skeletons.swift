import SwiftUI

/// A grey block where something is loading. Without a width it fills what it is given.
struct SkeletonBlock: View {
    var width: CGFloat?
    let height: CGFloat
    var radius = Radius.skeleton
    var color = Color.sunken

    var body: some View {
        color
            .frame(width: width, height: height)
            .clipShape(.rect(cornerRadius: radius))
    }
}

/// Stands in for spend rows.
struct SkeletonRows: View {
    var count = 5

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                HStack(spacing: 14) {
                    SkeletonBlock(width: 44, height: 44, radius: 44 * Radius.tileShare)
                    VStack(alignment: .leading, spacing: Spacing.small) {
                        SkeletonBlock(width: [150, 110, 170, 125, 160][index % 5], height: 16)
                        SkeletonBlock(width: 100, height: 12)
                    }
                    Spacer()
                    SkeletonBlock(width: 56, height: 16)
                }
                .frame(height: 68)
            }
        }
        .loading()
    }
}

extension View {
    /// Pulses, and is one element that says "Loading" to VoiceOver. Put it around all of a screen's skeletons.
    func loading() -> some View { modifier(Loading()) }
}

private struct Loading: ViewModifier {
    @State private var isDim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isDim ? 0.5 : 1)
            .animation(.easeInOut(duration: 0.7).repeatForever(), value: isDim)
            .onAppear { isDim = !reduceMotion }
            .accessibilityElement()
            .accessibilityLabel("Loading")
    }
}
