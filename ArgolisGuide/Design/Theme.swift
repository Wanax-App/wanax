import CoreText
import SwiftUI

/// Shared look: black and white, Didone display type, a 19th-century book face for reading.
enum Theme {
    /// Default UI spring: critically damped, no overshoot (apple-design skill).
    static let spring = Animation.spring(response: 0.35, dampingFraction: 1)

    /// Bundled OFL fonts. Playfair Display (a Didone in the Bodoni and Didot line) sets titles;
    /// Old Standard sets text. Both cover Latin and Cyrillic; the iOS Bodoni and Didot do not.
    enum Typeface {
        static let display = "PlayfairDisplay-Regular"
        static let displaySemibold = "PlayfairDisplayRoman-SemiBold"
        static let text = "OldStandardTT-Regular"
        static let textItalic = "OldStandardTT-Italic"
        static let textBold = "OldStandardTT-Bold"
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

    static func text(_ size: CGFloat, relativeTo style: TextStyle) -> Font {
        .custom(Theme.Typeface.text, size: size, relativeTo: style)
    }

    static let siteTitle = display(36, relativeTo: .largeTitle)
    static let sectionTitle = display(24, relativeTo: .title2)
    static let rowTitle = display(19, semibold: true, relativeTo: .headline)
    static let barTitle = display(18, semibold: true, relativeTo: .headline)
    static let reading = text(18, relativeTo: .body)
    static let detail = text(15, relativeTo: .subheadline)
    static let label = text(12, relativeTo: .caption)
    static let italicDetail = Font.custom(Theme.Typeface.textItalic, size: 16, relativeTo: .subheadline)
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
