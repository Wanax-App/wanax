import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Map", systemImage: "map") {
                SiteMapView()
            }
            Tab("Sites", systemImage: "list.bullet") {
                SiteListView()
            }
        }
        .tint(Theme.ink)
    }
}

#Preview {
    ContentView()
        .environment(SiteStore())
}
