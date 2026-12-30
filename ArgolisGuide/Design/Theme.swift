import CoreText
import SwiftUI
import UIKit

/// Shared look, black and white. Two faces, no San Francisco:
/// - New York, the system serif, for everything: reading text, lists, controls, bars;
/// - Playfair Display for headlines: a page's name and the large titles of the tabs. It has no
///   Greek, so in Greek the headlines are in New York too.
/// Character comes from the Linear B signs and the photographs, not from ornament.
enum Theme {
    /// Default UI spring: critically damped, no overshoot.
    static let spring = Animation.spring(response: 0.35, dampingFraction: 1)

    /// Side margin of a page.
    static let margin: CGFloat = 20

    /// Continuous corner radii.
    enum Radius {
        /// Maps inside a page. Photos have square corners.
        static let map: CGFloat = 12
        /// Grouped blocks of facts, such as the visiting hours.
        static let group: CGFloat = 16
    }

    /// Playfair Display (OFL, with Cyrillic) for page headlines.
    enum Typeface {
        static let display = "PlayfairDisplay-Regular"
    }

    /// Named coordinate space of a page's content, used to bring its name into the bar on scroll.
    static let pageSpace = "page"

    /// Registers the bundled fonts for this process; call once at launch.
    static func registerFonts() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Bars and controls drawn by UIKit do not see SwiftUI's font design, so they get the serif
    /// here: bar titles (large ones in Playfair), segmented controls, the search field.
    /// The Liquid Glass tab bar ignores fonts set by the app (iOS 27), and alerts, menus and
    /// Apple Maps labels are drawn by the system: those stay in its face.
    static func styleSystemBars() {
        // As whole appearances, not as the bar's own attributes: those are lost after going back from a
        // page with an inline title, and the large titles turned into bold San Francisco.
        let look = UINavigationBarAppearance()
        look.configureWithDefaultBackground()
        let large = AppLanguage.isGreek ? nil : UIFont(name: Typeface.display, size: 34)
        look.largeTitleTextAttributes = [.font: large.map { UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: $0) } ?? .serif(.largeTitle)]
        look.titleTextAttributes = [.font: UIFont.serif(.headline, weight: .semibold)]
        look.subtitleTextAttributes = [.font: UIFont.serif(.footnote)]
        look.largeSubtitleTextAttributes = [.font: UIFont.serif(.subheadline)]
        let edge = UINavigationBarAppearance(barAppearance: look)
        edge.configureWithTransparentBackground()
        edge.largeTitleTextAttributes = look.largeTitleTextAttributes
        edge.titleTextAttributes = look.titleTextAttributes
        edge.subtitleTextAttributes = look.subtitleTextAttributes
        edge.largeSubtitleTextAttributes = look.largeSubtitleTextAttributes
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = look
        bar.compactAppearance = look
        bar.scrollEdgeAppearance = edge
        let segments = UISegmentedControl.appearance()
        segments.apportionsSegmentWidthsByContent = true // “Mycenaean” is far longer than “All”
        segments.setTitleTextAttributes([.font: UIFont.serif(.subheadline)], for: .normal)
        segments.setTitleTextAttributes([.font: UIFont.serif(.subheadline, weight: .semibold)], for: .selected)
        UITextField.appearance(whenContainedInInstancesOf: [UISearchBar.self]).font = UIFont.serif(.body)
    }
}

extension UIFont {
    /// New York at a text style's current size.
    static func serif(_ style: TextStyle, weight: Weight = .regular) -> UIFont {
        let base = UIFont.preferredFont(forTextStyle: style).fontDescriptor
            .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
        return UIFont(descriptor: base.withDesign(.serif) ?? base, size: 0)
    }
}

extension Font {
    /// The headline of a page; scales with Dynamic Type through `relativeTo:`.
    static var siteTitle: Font {
        AppLanguage.isGreek ? .system(.largeTitle, design: .serif) : .custom(Theme.Typeface.display, size: 34, relativeTo: .largeTitle)
    }
    /// A heading inside a page or a list: «Plan», «Visiting», a period or a region.
    static let sectionTitle = Font.system(.title2, design: .serif, weight: .semibold)
    /// Name in a row of a list.
    static let rowTitle = Font.system(.headline, design: .serif)
    /// Reading text of descriptions.
    static let reading = Font.system(.body, design: .serif)
    /// Secondary line: dating, summary, a fact.
    static let detail = Font.system(.subheadline, design: .serif)
    /// Small print: sources, notes, counts.
    static let label = Font.system(.footnote, design: .serif)
    /// Greek names and the state of the remains.
    static let italicDetail = Font.system(.subheadline, design: .serif).italic()
}

extension View {
    /// Places a block of a page at the page margin.
    func pageMargin() -> some View { padding(.horizontal, Theme.margin) }

    /// Rounded block of facts inside a page, on the grouped background.
    func groupBox() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: Theme.Radius.group, style: .continuous))
    }
}

/// A sign in a black disc, used where the map shows a site.
struct SignBadge: View {
    let sign: LinearBSign
    var size: CGFloat = 44
    var filled = true

    var body: some View {
        SignGlyph(sign: sign, size: size * 0.5)
            .foregroundStyle(filled ? Color(uiColor: .systemBackground) : .primary)
            .frame(width: size, height: size)
            .background(Circle().fill(filled ? Color.primary : Color.clear))
            .overlay(Circle().strokeBorder(Color.primary, lineWidth: filled ? 0 : 1))
            .accessibilityHidden(true)
    }
}

/// The sign of a site, as type or as a drawing that matches it in size.
struct SignGlyph: View {
    let sign: LinearBSign
    /// Point size of the type.
    let size: CGFloat

    var body: some View {
        if let image = sign.image {
            // A little larger than a line of type of this size, whose letters do not fill it.
            Image(image)
                .resizable()
                .scaledToFit()
                .frame(height: size * 1.3)
        } else {
            Text(sign.glyph)
                .font(.system(size: size))
        }
    }
}

/// A link inside a page that opens another page: its text and a chevron, as in system lists.
struct PageLink<Value: Hashable>: View {
    let value: Value
    let text: Text

    var body: some View {
        NavigationLink(value: value) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                text
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .font(.detail.weight(.medium))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Page title

/// A page shows its name in the bar whenever its own headline is out of sight: scrolled under the
/// bar, as in Apple's own apps, or still below the screen under a tall photo.
private struct PageTitle: ViewModifier {
    let title: String
    let headlineBottom: CGFloat
    @State private var window = Window()
    @State private var shown = false

    /// The part of the page now on screen. Kept outside SwiftUI's state, so scrolling redraws nothing.
    private final class Window {
        var top: CGFloat = 0
        var bottom: CGFloat = .infinity
    }

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: [CGFloat].self) { geometry in
                let top = geometry.contentOffset.y + geometry.contentInsets.top
                // The container's height already leaves out the bars above and below.
                return [top, top + geometry.containerSize.height]
            } action: { _, edges in
                window.top = edges[0]
                window.bottom = edges[1]
                update()
            }
            // The headline's place is known only after the first layout, which does not count as scrolling.
            .onChange(of: headlineBottom) { update() }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.rowTitle)
                        .lineLimit(1)
                        .opacity(shown ? 1 : 0)
                        .accessibilityHidden(!shown)
                }
            }
    }

    private func update() {
        // Until the headline has been laid out, its place is not known.
        let outOfSight = headlineBottom.isFinite && (headlineBottom < window.top || headlineBottom > window.bottom)
        guard outOfSight != shown else { return }
        withAnimation(.easeOut(duration: 0.2)) { shown = outOfSight }
    }
}

extension View {
    /// On a scrolling page: the bar shows `title` while the headline (see `headline(bottom:)`) is
    /// out of sight. The page's content needs `.coordinateSpace(.named(Theme.pageSpace))`.
    func pageTitle(_ title: String, headlineBottom: CGFloat) -> some View {
        modifier(PageTitle(title: title, headlineBottom: headlineBottom))
    }

    /// On a page's headline: reports where its bottom edge lies in the page.
    func headline(bottom: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .named(Theme.pageSpace)).maxY
        } action: { value in
            bottom.wrappedValue = value
        }
    }
}
