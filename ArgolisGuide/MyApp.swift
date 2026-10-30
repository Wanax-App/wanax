import SwiftUI

@main struct MyApp: App {
    @State private var store = SiteStore()

    init() {
        Theme.applyBarAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
