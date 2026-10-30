import SwiftUI

@main struct MyApp: App {
    @State private var store = SiteStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
