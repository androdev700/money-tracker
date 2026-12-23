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
                .containerBackground(.bg, for: .navigation)
                .navigationDestination(for: Screen.self) { screen in
                    switch screen {
                    case .receipt(let id):
                        ReceiptView(id: id)
                            .containerBackground(.bg, for: .navigation)
                            .navigationTransition(.zoom(sourceID: ReceiptRow(id: id, list: app.receiptList), in: receipts))
                    case .settings:
                        SettingsView().containerBackground(.bg, for: .navigation)
                    }
                }
        }
        .environment(\.receiptNamespace, receipts)
    }
}

extension EnvironmentValues {
    /// Names a list of spends. Needed where one screen can show the same spend twice, so its receipt zooms out of the row that was tapped.
    @Entry var receiptList = ""
    @Entry fileprivate var receiptNamespace: Namespace.ID?
}

private struct ReceiptRow: Hashable {
    let id: Int
    let list: String
}

private struct ReceiptSource: ViewModifier {
    let id: Int
    @Environment(\.receiptNamespace) private var namespace
    @Environment(\.receiptList) private var list

    func body(content: Content) -> some View {
        if let namespace { content.matchedTransitionSource(id: ReceiptRow(id: id, list: list), in: namespace) } else { content }
    }
}

extension View {
    /// Put this on a spend's row: its receipt zooms out of it.
    func receiptSource(_ id: Int) -> some View { modifier(ReceiptSource(id: id)) }
}
