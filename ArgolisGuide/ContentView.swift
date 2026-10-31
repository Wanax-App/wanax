import SwiftUI

struct ContentView: View {
    @State private var showsCover = true

    var body: some View {
        ZStack {
            GuideView()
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
            // a-ka-wi-ja: Achaea, as the Mycenaean tablets spell it.
            Text("\u{10000}\u{1000F}\u{10039}\u{1000A}")
                .font(.system(size: 30))
                .tracking(6)
                .accessibilityHidden(true)
            Text("Argolid")
                .font(.display(54, relativeTo: .largeTitle))
            Rectangle()
                .frame(width: 40, height: 1)
            CaptionLabel(text: String(localized: "Archaeological guide"))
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
