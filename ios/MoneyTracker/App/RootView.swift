import SwiftUI

enum AppTab: Hashable {
    case home, spending, activity, review, add
}

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var hasSwitchControl
    @State private var addTaps = 0
    @State private var isKeyboardUp = false

    var body: some View {
        @Bindable var app = app
        Group {
            if app.serverURL == nil {
                ConnectView()
            } else {
                VStack(spacing: 0) {
                    OfflineBanner()
                    // The screens keep what they loaded, and none of it is true of another server.
                    tabs.id(app.serverURL)
                }
            }
        }
        .foregroundStyle(.ink)
        .tint(.accent)
        .sheet(item: $app.editor) { draft in
            NavigationStack { EditorView(draft: draft) }.foregroundStyle(.ink).tint(.accent)
        }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { app.refresh() }
        }
    }

    /// Add is a button that looks like a tab. Opening the editor straight from the setter shows Add's empty screen for
    /// a few frames, so the setter only counts the tap, which puts the selection back, and `onChange` opens the editor.
    private var selection: Binding<AppTab> {
        Binding {
            app.tab
        } set: { tab in
            if tab == .add {
                addTaps += 1
            } else {
                app.select(tab)
            }
        }
    }

    /// The small bar has no accessibility elements at all. And it only grows back by scrolling up, which a short list can't.
    private var canMinimize: Bool { !hasVoiceOver && !hasSwitchControl && app.scrollingTabs.contains(app.tab) }

    private var isTabBarShown: Bool { !isKeyboardUp && (app.paths[app.tab] ?? []).isEmpty }

    private var tabs: some View {
        TabView(selection: selection) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                TabStack(tab: .home) { HomeView() }
            }
            Tab("Spending", systemImage: "chart.bar", value: AppTab.spending) {
                TabStack(tab: .spending) { SpendingView() }
            }
            Tab("Activity", systemImage: "list.bullet", value: AppTab.activity) {
                TabStack(tab: .activity) { ActivityView() }
            }
            Tab("Review", systemImage: "tray", value: AppTab.review) {
                TabStack(tab: .review) { ReviewView() }
            }
            .badge(app.badge)
            Tab("Add", systemImage: "plus", value: AppTab.add, role: .prominent) {
                Color.clear
            }
        }
        .tabBarMinimizeBehavior(canMinimize ? .onScrollDown : .never)
        .onChange(of: addTaps) { app.edit() }
        .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.bottom > 100 } action: { isKeyboardUp = $0 }
        .overlay(alignment: .bottom) {
            ToastHost().padding(.bottom, isTabBarShown ? 64 : Spacing.small)
        }
    }
}
