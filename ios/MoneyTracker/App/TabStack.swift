import SwiftUI

/// A tab's own navigation, with every screen that can be pushed on it.
struct TabStack<Root: View>: View {
    let tab: AppTab
    @ViewBuilder let root: Root
    @Environment(AppModel.self) private var app
    @Namespace private var receipts

    var body: some View {
        NavigationStack(path: Binding { app.paths[tab] ?? [] } set: { app.paths[tab] = $0 }) {
            root
                .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height > $0.containerSize.height } action: { _, scrolls in
                    if scrolls { app.scrollingTabs.insert(tab) } else { app.scrollingTabs.remove(tab) }
                }
                .containerBackground(.bg, for: .navigation)
                .navigationDestination(for: Screen.self) { screen in
                    Group {
                        switch screen {
                        case .receipt(let id):
                            ReceiptView(id: id).navigationTransition(.zoom(sourceID: ReceiptRow(id: id, list: app.receiptList), in: receipts))
                        case .settings:
                            SettingsView()
                        }
                    }
                    .containerBackground(.bg, for: .navigation)
                    // Not simply hidden: then the bar would only come back a second after the screen has gone.
                    .toolbarVisibility(app.isOpen(screen) ? .hidden : .automatic, for: .tabBar)
                }
        }
        .environment(\.receiptNamespace, receipts)
        .environment(\.receiptTab, tab)
    }
}

extension EnvironmentValues {
    /// Names a list of spends. Needed where one screen can show the same spend twice, so its receipt zooms out of the row that was tapped.
    @Entry var receiptList = ""
    @Entry fileprivate var receiptNamespace: Namespace.ID?
    @Entry fileprivate var receiptTab: AppTab?
}

private struct ReceiptRow: Hashable {
    let id: Int
    let list: String
}

private struct ReceiptSource: ViewModifier {
    let id: Int
    @Environment(\.receiptNamespace) private var namespace
    @Environment(\.receiptTab) private var tab
    @Environment(\.receiptList) private var list
    @Environment(AppModel.self) private var app
    @AccessibilityFocusState private var isFocused: Bool

    private var isOpen: Bool { tab.flatMap { app.paths[$0]?.last } == .receipt(id) && app.receiptList == list }

    func body(content: Content) -> some View {
        if let namespace {
            content
                .matchedTransitionSource(id: ReceiptRow(id: id, list: list), in: namespace)
                .accessibilityFocused($isFocused)
                // Otherwise VoiceOver goes back to the top of the screen.
                .onChange(of: isOpen) { if !isOpen, app.tab == tab { isFocused = true } }
        } else {
            content
        }
    }
}

extension View {
    /// Put this on a spend's row: its receipt zooms out of it.
    func receiptSource(_ id: Int) -> some View { modifier(ReceiptSource(id: id)) }
}
