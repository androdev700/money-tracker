import SwiftUI

/// Goes above the screens. Shows itself while the server can't be reached.
struct OfflineBanner: View {
    @State private var isRetrying = false
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if !app.isReachable {
                HStack(spacing: Spacing.medium) {
                    Label("Can’t reach your server", systemImage: "wifi.slash")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        Task {
                            isRetrying = true
                            await app.refreshAndWait()
                            isRetrying = false
                        }
                    } label: {
                        Text("Retry").opacity(isRetrying ? 0 : 1).overlay { if isRetrying { ProgressView() } }
                    }
                    .buttonStyle(.text(.ink))
                    .disabled(isRetrying)
                    .accessibilityLabel(isRetrying ? "Retrying" : "Retry")
                }
                .textStyle(.detail)
                .fontWeight(.semibold)
                .foregroundStyle(.ink)
                .padding(.horizontal, Spacing.page)
                .background(.pastelButter)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .glide, value: app.isReachable)
    }
}
