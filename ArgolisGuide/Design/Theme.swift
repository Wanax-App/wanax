import CoreText
import SwiftUI

/// Shared look: black and white, Didone display type, the system serif for reading.
enum Theme {
    /// Default UI spring: critically damped, no overshoot (apple-design skill).
    static let spring = Animation.spring(response: 0.35, dampingFraction: 1)

    /// Playfair Display (OFL, a Didone in the Bodoni and Didot line, with Cyrillic) sets titles;
    /// text is set in New York, the system serif.
    enum Typeface {
        static let display = "PlayfairDisplay-Regular"
        static let displaySemibold = "PlayfairDisplayRoman-SemiBold"
    }

    /// Registers the bundled fonts for this process; call once at launch.
    static func registerFonts() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Font {
    /// Custom faces scale with Dynamic Type through `relativeTo:` (typography skill).
    static func display(_ size: CGFloat, semibold: Bool = false, relativeTo style: TextStyle) -> Font {
        .custom(semibold ? Theme.Typeface.displaySemibold : Theme.Typeface.display, size: size, relativeTo: style)
    }

    /// Reading text in New York, the system serif: sturdier and more open than a Didone at small sizes.
    static func text(_ size: CGFloat, relativeTo style: TextStyle) -> Font {
        .system(style, design: .serif)
    }

    static let siteTitle = display(36, relativeTo: .largeTitle)
    static let sectionTitle = display(24, relativeTo: .title2)
    static let rowTitle = display(19, semibold: true, relativeTo: .headline)
    static let barTitle = display(18, semibold: true, relativeTo: .headline)
    static let reading = text(18, relativeTo: .body)
    static let detail = text(15, relativeTo: .subheadline)
    static let label = text(12, relativeTo: .caption)
    static let italicDetail = Font.system(.subheadline, design: .serif).italic()
}

extension View {
    /// Navigation bar title in the display face; the system bar would draw it in SF.
    func displayTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.barTitle)
                        .lineLimit(1)
                }
            }
    }
}

/// Small label set in widely spaced capitals, as on a museum caption.
struct CaptionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.label)
            .tracking(1.6)
            .foregroundStyle(.secondary)
    }
}

/// A Linear B sign in a black disc, used where the map shows a site.
struct SignBadge: View {
    let kind: SiteKind
    var size: CGFloat = 44
    var filled = true

    var body: some View {
        Text(kind.sign.glyph)
            .font(.system(size: size * 0.5))
            .foregroundStyle(filled ? Color(uiColor: .systemBackground) : .primary)
            .frame(width: size, height: size)
            .background(Circle().fill(filled ? Color.primary : Color.clear))
            .overlay(Circle().strokeBorder(Color.primary, lineWidth: filled ? 0 : 1))
            .accessibilityHidden(true)
    }
}

/// Fades content in and lifts it a few points the first time it appears, like ink settling on a
/// page. Under Reduce Motion it simply appears.
struct Reveal: ViewModifier {
    var delay: Double = 0
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 8)
            .onAppear {
                guard !shown, !reduceMotion else { return }
                withAnimation(Theme.spring.delay(delay)) { shown = true }
            }
    }
}

/// Items ease back slightly as they scroll in or out at the edges; still under Reduce Motion.
struct EdgeFade: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let still = reduceMotion
        return content.scrollTransition(.animated(Theme.spring)) { view, phase in
            view
                .opacity(phase.isIdentity || still ? 1 : 0.55)
                .scaleEffect(phase.isIdentity || still ? 1 : 0.96)
        }
    }
}

extension View {
    func reveal(delay: Double = 0) -> some View { modifier(Reveal(delay: delay)) }
    func edgeFade() -> some View { modifier(EdgeFade()) }
}
