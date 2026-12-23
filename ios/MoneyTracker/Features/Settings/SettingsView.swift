import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var ownAccounts: [String]?
    @State private var rules: [Rule]?
    @State private var loadFailed = false

    private var hasNothing: Bool { app.status == nil && app.categories.isEmpty && ownAccounts == nil && rules == nil }

    /// Lets the tab bar come back while this screen slides away.
    private var isOpen: Bool { app.paths.values.contains { $0.contains(.settings) } }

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
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        // Scrolling here would shrink it, and it would still be small on Home, which can't always scroll it back.
        .toolbarVisibility(isOpen ? .hidden : .automatic, for: .tabBar)
        .refreshable { await app.refreshAndWait() }
        .task(id: app.version) {
            do {
                let loaded = try await app.request { client in
                    async let ownAccounts = client.ownAccounts()
                    async let rules = client.rules()
                    return try await (ownAccounts: ownAccounts, rules: rules)
                }
                ownAccounts = loaded.ownAccounts
                withAnimation(.smooth) { rules = loaded.rules }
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

/// How the saves of a card went, for their haptics.
struct SaveOutcomes {
    fileprivate var saved = 0
    fileprivate var failed = 0

    mutating func add(_ isSaved: Bool) {
        if isSaved { saved += 1 } else { failed += 1 }
    }
}

extension View {
    func feedback(for outcomes: SaveOutcomes) -> some View {
        sensoryFeedback(.success, trigger: outcomes.saved).sensoryFeedback(.error, trigger: outcomes.failed)
    }

    /// The line above every row of a card but the first.
    func rowLine(_ isShown: Bool) -> some View {
        overlay(alignment: .top) { if isShown { Color.line.frame(height: 1) } }
    }
}
