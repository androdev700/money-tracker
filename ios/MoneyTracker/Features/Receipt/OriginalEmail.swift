import SwiftUI

/// The email a spend came from, loaded when it is opened.
struct OriginalEmail: View {
    let id: String
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOpen = false
    @State private var email: Email?
    @State private var problem: String?

    private struct Wanted: Equatable {
        var isOpen: Bool
        var version: Int
    }

    var body: some View {
        VStack(spacing: Spacing.small) {
            Button { withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .glide) { isOpen.toggle() } } label: {
                HStack {
                    Text(isOpen ? "Hide original email" : "Show original email")
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down").imageScale(.small).rotationEffect(.degrees(isOpen ? 180 : 0))
                }
            }
            .buttonStyle(.pill(.sunken, fillsWidth: true))
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            if isOpen {
                VStack(alignment: .leading, spacing: Spacing.tight) {
                    if let email {
                        Text(email.subject).fontWeight(.semibold).foregroundStyle(.ink)
                        Text(email.excerpt)
                    } else {
                        Text(problem ?? "Loading…")
                    }
                }
                .textStyle(.detail)
                .foregroundStyle(.ink2)
                .textSelection(.enabled)
                .card(radius: Radius.smallCard)
                .transition(.opacity)
            }
        }
        .task(id: Wanted(isOpen: isOpen, version: app.version)) {
            guard isOpen, email == nil else { return }
            do {
                email = try await app.request { try await $0.email(id) }
            } catch is CancellationError {
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}

nonisolated extension Email {
    /// The start of its text.
    var excerpt: String { String(bodyText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1500)) }
}
