import SwiftUI

struct ActivityView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {}
            .navigationTitle("Activity")
            .toolbarTitleDisplayMode(.inlineLarge)
    }
}
