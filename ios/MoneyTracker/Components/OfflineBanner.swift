import SwiftUI

/// Goes above the screens. Shows itself while the server can't be reached.
struct OfflineBanner: View {
    private static let message = "Can’t reach your server"
    @State private var isRetrying = false
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if !app.isReachable {
                HStack(spacing: Spacing.medium) {
                    Label(Self.message, systemImage: "wifi.slash")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        Task {
                            isRetrying = true
                            await app.refreshAndWait()
                            isRetrying = false
                        }
                    } label: {
                        Text("Retry").spinner(isRetrying)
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
                .transition(reduceMotion ? .fade : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .glide, value: app.isReachable)
        .onChange(of: app.isReachable) { if !app.isReachable { announce(Self.message) } }
    }
}
