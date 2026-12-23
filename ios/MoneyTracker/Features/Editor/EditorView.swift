import SwiftUI

/// Presented as a sheet, in a navigation stack of its own.
struct EditorView: View {
    let draft: EditorDraft
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {}
            .navigationTitle(draft.txn == nil ? "Add spend" : "Edit spend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { app.closeEditor(draft) }
                }
            }
    }
}
