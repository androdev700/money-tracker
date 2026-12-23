import SwiftUI

@main
struct MoneyTrackerApp: App {
    @State private var app = AppModel.launched()

    var body: some Scene {
        WindowGroup {
            RootView().environment(app)
        }
    }
}
