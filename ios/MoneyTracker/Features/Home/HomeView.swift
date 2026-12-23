import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {}
            .navigationTitle("Home")
            .toolbarTitleDisplayMode(.inlineLarge)
    }
}
