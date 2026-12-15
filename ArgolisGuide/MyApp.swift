import SwiftUI

@main struct MyApp: App {
    @State private var store = SiteStore()

    init() {
        Theme.registerFonts()
        AppLanguage.takeOverStringLookups()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
