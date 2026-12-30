import Observation
import SwiftUI

/// Carries a place from its page, in whatever tab, to the map of the guide.
@Observable final class MapFinder {
    /// Numbered, so that asking for the same place again is a new request.
    struct Request: Equatable {
        let site: Site
        let number: Int
    }

    private(set) var request: Request?

    func show(_ site: Site) {
        request = Request(site: site, number: (request?.number ?? 0) + 1)
    }
}

/// «See on the map» under the name of a site or museum: opens the Map tab at the place, with its card.
struct ShowOnMapButton: View {
    @Environment(MapFinder.self) private var finder
    let site: Site

    var body: some View {
        Button { finder.show(site) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "map")
                    .foregroundStyle(.secondary)
                    .lineIcon()
                    .accessibilityHidden(true)
                Text("See on the map")
                    .fontWeight(.medium)
            }
            .font(.detail)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Icons of different widths before the lines under a name: one column, so the texts start together.
private struct LineIcon: ViewModifier {
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 18

    func body(content: Content) -> some View {
        content.frame(width: width)
    }
}

extension View {
    func lineIcon() -> some View { modifier(LineIcon()) }
}
