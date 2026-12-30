import SwiftData
import SwiftUI

@main struct MyApp: App {
    @State private var store = SiteStore()
    /// The reader's marks and folders, kept on the device.
    private let container = ScreenshotScene.current?.container() ?? MyPlaces.makeContainer()
    @State private var places: MyPlaces

    init() {
        Theme.registerFonts()
        Theme.styleSystemBars()
        AppLanguage.takeOverStringLookups()
        _places = State(initialValue: MyPlaces(context: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(places)
                .modelContainer(container)
        }
    }
}
