import SwiftUI

struct ContentView: View {
    var body: some View {
        GuideView()
    }
}

#Preview {
    ContentView()
        .environment(SiteStore())
}
