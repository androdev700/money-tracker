import SwiftUI

/// Counts what the badge on Review counts, from every month, so the two always agree. Opens Review.
struct ReviewBanner: View {
    @Environment(AppModel.self) private var app

    var body: some View {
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
            .transition(.fade)
        }
    }

    private func row(_ status: Status, showsIcon: Bool) -> some View {
        HStack(spacing: Spacing.medium) {
            if showsIcon { CircleIcon(name: "checkmark.circle", size: 44) }
            VStack(alignment: .leading, spacing: 0) {
                Text("\(status.waiting) to review")
                    .textStyle(.body)
                    .fontWeight(.bold)
                    .rolls(to: Double(status.waiting))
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
