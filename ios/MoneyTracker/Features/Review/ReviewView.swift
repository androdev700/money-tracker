import SwiftUI

struct ReviewView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {}
            .navigationTitle("Review")
            .toolbarTitleDisplayMode(.inlineLarge)
    }
}
