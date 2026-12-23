import SwiftUI

struct ReceiptView: View {
    let id: Int
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView { Text(app.spends[id]?.title ?? "") }
            .navigationTitle("Transaction")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: app.version) { try? await app.spends.load(id) }
    }
}
