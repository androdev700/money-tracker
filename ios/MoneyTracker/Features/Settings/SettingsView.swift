import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ownAccounts: [String]?
    @State private var rules: [Rule]?
    @State private var loadFailed = false

    private var hasNothing: Bool { app.status == nil && app.categories.isEmpty && ownAccounts == nil && rules == nil }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.medium) {
                ServerCard()
                if loadFailed, hasNothing {
                    LoadFailed().padding(.top, Spacing.section)
                } else {
                    MailCard(job: app.mail)
                    OwnAccountsCard(accounts: $ownAccounts, loadFailed: loadFailed)
                    CategoriesCard(loadFailed: loadFailed)
                    LearnedMerchantsCard(rules: rules, loadFailed: loadFailed)
                }
            }
            .padding(.horizontal, Spacing.page)
            .padding(.top, Spacing.small)
            .padding(.bottom, Spacing.section)
            // Here rather than on the cards, so that the cards below move along.
            .animation(reduceMotion ? nil : .smooth, value: app.categories)
            .animation(reduceMotion ? nil : .smooth, value: app.mail.outcome)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await app.refreshAndWait() }
        .task(id: app.version) {
            do {
                let loaded = try await app.request { client in
                    async let ownAccounts = client.ownAccounts()
                    async let rules = client.rules()
                    return try await (ownAccounts: ownAccounts, rules: rules)
                }
                ownAccounts = loaded.ownAccounts
                withAnimation(reduceMotion ? nil : .smooth) { rules = loaded.rules }
                loadFailed = false
            } catch is CancellationError {
            } catch {
                loadFailed = true
            }
        }
    }
}

private struct ServerCard: View {
    @Environment(AppModel.self) private var app
    @State private var isChanging = false

    var body: some View {
        Button { isChanging = true } label: {
            HStack(spacing: Spacing.medium) {
                VStack(alignment: .leading, spacing: Spacing.tight) {
                    Text("Server").textStyle(.heading).foregroundStyle(.ink)
                    Text(address).textStyle(.detail).foregroundStyle(.muted)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").fontWeight(.semibold).foregroundStyle(.muted).accessibilityHidden(true)
            }
            .card()
        }
        .buttonStyle(.press)
        .accessibilityHint("Changes the server")
        .sheet(isPresented: $isChanging) {
            NavigationStack { ConnectView() }.foregroundStyle(.ink).tint(.accent)
        }
    }

    private var address: String {
        let url = app.serverURL?.absoluteString ?? ""
        return (try? ServerAddress(url))?.text ?? url
    }
}

/// Stands in for a card's rows until they are loaded.
struct CardPlaceholder: View {
    let loadFailed: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        if loadFailed {
            AdaptiveStack(stackedSpacing: 0) {
                Text("Couldn’t load this").textStyle(.detail).foregroundStyle(.muted).frame(maxWidth: .infinity, alignment: .leading)
                Button("Try again", action: app.refresh).buttonStyle(.text())
            }
        } else {
            VStack(alignment: .leading, spacing: Spacing.page) {
                ForEach([180, 130, 160], id: \.self) { SkeletonBlock(width: $0, height: 20, color: .line) }
            }
            .loading()
        }
    }
}
