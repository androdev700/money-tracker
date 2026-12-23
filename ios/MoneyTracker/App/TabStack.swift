import SwiftUI

/// A tab's own navigation, with every screen that can be pushed on it.
struct TabStack<Root: View>: View {
    let tab: AppTab
    @ViewBuilder let root: Root
    @Environment(AppModel.self) private var app
    @Namespace private var receipts

    var body: some View {
        NavigationStack(path: Binding { app.paths[tab] ?? [] } set: { app.paths[tab] = $0 }) {
            root.navigationDestination(for: Screen.self) { screen in
                switch screen {
                case .receipt(let id): ReceiptView(id: id).navigationTransition(.zoom(sourceID: id, in: receipts))
                case .settings: SettingsView()
                }
            }
        }
        .environment(\.receiptNamespace, receipts)
    }
}

private extension EnvironmentValues {
    @Entry var receiptNamespace: Namespace.ID?
}

private struct ReceiptSource: ViewModifier {
    let id: Int
    @Environment(\.receiptNamespace) private var namespace

    func body(content: Content) -> some View {
        if let namespace { content.matchedTransitionSource(id: id, in: namespace) } else { content }
    }
}

extension View {
    /// Put this on a spend's row: its receipt zooms out of it.
    func receiptSource(_ id: Int) -> some View { modifier(ReceiptSource(id: id)) }
}
