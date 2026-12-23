import SwiftUI

@main
struct MoneyTrackerApp: App {
    @State private var app = AppModel.launched()

    init() {
        // SwiftUI has no way to colour a navigation title.
        UINavigationBar.appearance().largeTitleTextAttributes = [.foregroundColor: UIColor.ink]
        UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: UIColor.ink]
    }

    var body: some Scene {
        WindowGroup {
            RootView().environment(app)
        }
    }
}
