import SwiftUI

struct ContentView: View {
    @Environment(SiteStore.self) private var store
    /// Changing it rebuilds the interface in the other language, without a restart.
    @State private var language = AppLanguage.code
    @State private var showsCover = ScreenshotScene.current == nil

    var body: some View {
        ZStack {
            if store.sites.isEmpty {
                // The bundled data should always load; if it does not, say so instead of an empty map.
                ContentUnavailableView {
                    Label(String(localized: "The guide could not load", bundle: .chosen), systemImage: "exclamationmark.triangle")
                } description: {
                    Text("Try reinstalling the app. If it happens again, please report it.")
                } actions: {
                    Link(String(localized: "Report an error", bundle: .chosen), destination: GuideLinks.issues)
                }
            } else {
                GuideView(language: $language)
                    .id(language)
                    .environment(\.locale, Locale(identifier: language))
                    // Every system text style below resolves to New York: the app has no San Francisco.
                    .fontDesign(.serif)
            }
            if showsCover {
                LaunchCover()
                    .transition(.opacity)
            }
        }
        .task {
            // The mark stays a moment over the map while its first tiles come in, then fades:
            // no waiting on top of the launch itself.
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.easeOut(duration: 0.4)) { showsCover = false }
        }
    }
}

/// The launch screen (UILaunchScreen in ArgolisGuide-Info.plist): the mark of the app icon, the sign
/// wa of Linear B, on a plain ground. Drawn again here in the same place, so the start does not cut
/// from the mark to a half-loaded map.
struct LaunchCover: View {
    var body: some View {
        ZStack {
            Color(.launchBackground)
            Image(.launchLogo)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

#Preview {
    ContentView()
        .environment(SiteStore())
}

#Preview("Launch") {
    LaunchCover()
}
