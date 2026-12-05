import SwiftUI

struct ContentView: View {
    @Environment(SiteStore.self) private var store
    @State private var showsCover = ScreenshotScene.current == nil

    var body: some View {
        ZStack {
            if store.sites.isEmpty {
                // The bundled data should always load; if it does not, say so instead of an empty map.
                ContentUnavailableView {
                    Label(String(localized: "The guide could not load"), systemImage: "exclamationmark.triangle")
                } description: {
                    Text("Try reinstalling the app. If it happens again, please report it.")
                } actions: {
                    Link(String(localized: "Report an error"), destination: GuideLinks.issues)
                }
            } else {
                GuideView()
            }
            if showsCover {
                CoverView()
                    .transition(.opacity)
                    .onTapGesture(perform: hideCover)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.8))
            hideCover()
        }
    }

    private func hideCover() {
        withAnimation(.easeOut(duration: 0.6)) { showsCover = false }
    }
}

/// Title page shown for a moment at launch, like the first page of a printed guide.
struct CoverView: View {
    var body: some View {
        VStack(spacing: 20) {
            // wa-na-ka: wanax, the king, as the Mycenaean tablets spell it.
            Text("\u{10037}\u{10019}\u{1000F}")
                .font(.system(size: 30))
                .tracking(6)
                .accessibilityHidden(true)
            Text("Wanax")
                .font(.display(54, relativeTo: .largeTitle))
            Rectangle()
                .frame(width: 40, height: 1)
            CaptionLabel(text: String(localized: "A guide to Mycenaean Greece"))
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ContentView()
        .environment(SiteStore())
}

#Preview("Cover") {
    CoverView()
}
