import SwiftUI
import UIKit

/// Black-and-white typewriter look shared by every screen.
/// American Typewriter ships with iOS and covers Latin and Cyrillic with slab typewriter glyphs.
/// Its Greek glyphs are sans-serif, so Greek names use Courier New instead.
enum Theme {
    static let ink = Color.primary
    static let faded = Color.secondary
    static let paper = Color(uiColor: .systemBackground)

    /// Hairline used for rules and borders.
    static let hairline: CGFloat = 1

    enum Typeface {
        static let light = "AmericanTypewriter-Light"
        static let regular = "AmericanTypewriter"
        static let semibold = "AmericanTypewriter-Semibold"
        static let bold = "AmericanTypewriter-Bold"
        static let greek = "CourierNewPSMT"
    }

    /// Spring used for UI motion: critically damped, no overshoot.
    static let spring = Animation.spring(response: 0.35, dampingFraction: 1)
}

extension Font {
    /// Typewriter fonts scale with Dynamic Type through `relativeTo:`.
    static func typewriter(_ size: CGFloat, weight: String = Theme.Typeface.regular, relativeTo style: Font.TextStyle) -> Font {
        .custom(weight, size: size, relativeTo: style)
    }

    static let twLargeTitle = typewriter(32, weight: Theme.Typeface.semibold, relativeTo: .largeTitle)
    static let twTitle = typewriter(22, weight: Theme.Typeface.semibold, relativeTo: .title2)
    static let twHeadline = typewriter(17, weight: Theme.Typeface.semibold, relativeTo: .headline)
    static let twBody = typewriter(17, relativeTo: .body)
    static let twCallout = typewriter(15, relativeTo: .callout)
    static let twCaption = typewriter(12, relativeTo: .caption)
    static let twGreek = typewriter(16, weight: Theme.Typeface.greek, relativeTo: .callout)
}

extension View {
    /// Bar titles are drawn by the system in SF; a principal item keeps them in the typewriter face.
    func typewriterTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.twHeadline)
                        .lineLimit(1)
                }
            }
    }
}

extension Theme {
    /// Tab bar items are UIKit underneath, so their font is set through the appearance proxy.
    static func applyBarAppearance() {
        let tabItem = UIFont(name: Typeface.regular, size: 11) ?? .preferredFont(forTextStyle: .caption2)
        let item = UITabBarItem.appearance()
        item.setTitleTextAttributes([.font: tabItem], for: .normal)
        item.setTitleTextAttributes([.font: tabItem], for: .selected)
    }
}

/// Small upper-case label with wide tracking, like a typed file heading.
struct Eyebrow: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.twCaption)
            .tracking(1.5)
            .foregroundStyle(Theme.faded)
    }
}

/// Thin horizontal rule.
struct Rule: View {
    var body: some View {
        Rectangle()
            .fill(Theme.ink)
            .frame(height: Theme.hairline)
            .accessibilityHidden(true)
    }
}
