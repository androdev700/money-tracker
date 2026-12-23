import SwiftUI

/// Counts what the badge on Review counts, from every month, so the two always agree. Opens Review.
struct ReviewBanner: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The stack keeps the animation alive when the banner comes and goes.
        VStack(spacing: 0) {
            if let status = app.status, status.waiting > 0 {
                Button(action: app.showReview) {
                    ViewThatFits(in: .horizontal) {
                        row(status, showsIcon: true)
                        row(status, showsIcon: false)
                    }
                    .frame(minHeight: 72)
                    .card(.pastelButter, radius: Radius.smallCard, padding: 0)
                    .contentShape(.rect)
                }
                .buttonStyle(.press)
                .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .smooth, value: app.status?.waiting)
    }

    private func row(_ status: Status, showsIcon: Bool) -> some View {
        HStack(spacing: Spacing.medium) {
            if showsIcon { CircleIcon(name: "checkmark.circle", size: 44) }
            VStack(alignment: .leading, spacing: 0) {
                Text("\(status.waiting) to review")
                    .textStyle(.body)
                    .fontWeight(.bold)
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(status.waiting)))
                Text(status.waitingLabel).textStyle(.detail).foregroundStyle(.onTint)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").fontWeight(.semibold).accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.page)
        .padding(.vertical, Spacing.medium)
    }
}
