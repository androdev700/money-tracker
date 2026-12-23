import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {}
            .navigationTitle("Settings")
    }
}
