import SwiftUI

struct ContentView: View {
    @Environment(SiteStore.self) private var store
    @State private var showsCover = ScreenshotScene.current == nil
    /// Changing it rebuilds the interface in the other language, without a restart.
    @State private var language = AppLanguage.code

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
    /// The title page sets itself line by line: signs, name, rule, caption.
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 20) {
            // wa-na-ka: wanax, the king, as the Mycenaean tablets spell it.
            Text("\u{10037}\u{10019}\u{1000F}")
                .font(.system(size: 30))
                .tracking(step >= 1 ? 6 : 14)
                .opacity(step >= 1 ? 1 : 0)
                .accessibilityHidden(true)
            Text("Wanax")
                .font(.display(54, relativeTo: .largeTitle))
                .opacity(step >= 2 ? 1 : 0)
                .offset(y: step >= 2 ? 0 : 10)
            Rectangle()
                .frame(width: step >= 3 ? 40 : 0, height: 1)
            CaptionLabel(text: String(localized: "A guide to Mycenaean Greece", bundle: .chosen))
                .opacity(step >= 3 ? 1 : 0)
        }
        .task {
            if reduceMotion { step = 3; return }
            for next in 1...3 {
                withAnimation(Theme.spring) { step = next }
                try? await Task.sleep(for: .milliseconds(200))
            }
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
