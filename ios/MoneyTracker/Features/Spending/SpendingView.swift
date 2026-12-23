import SwiftUI

struct SpendingView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {}
            .navigationTitle("Spending")
            .toolbarTitleDisplayMode(.inlineLarge)
    }
}
