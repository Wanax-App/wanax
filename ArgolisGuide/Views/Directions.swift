import MapKit
import SwiftUI

/// Hands navigation over to a maps app. The guide shows where things are; turn-by-turn driving
/// is left to Google Maps or Apple Maps, which do it far better.
enum Directions {
    /// Google Maps takes at most nine stops between start and destination in a link.
    static let googleStopLimit = 10

    /// A Google Maps link: directions from the person's location through every stop in order.
    /// It opens the Google Maps app when installed, otherwise the website.
    static func googleMaps(_ stops: [Site]) -> URL {
        let points = stops.prefix(googleStopLimit).map { String(format: "%.6f,%.6f", $0.latitude, $0.longitude) }
        var parts = URLComponents(string: "https://www.google.com/maps/dir/")!
        parts.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "destination", value: points.last ?? ""),
            URLQueryItem(name: "travelmode", value: "driving"),
        ]
        if points.count > 1 {
            parts.queryItems?.append(URLQueryItem(name: "waypoints", value: points.dropLast().joined(separator: "|")))
        }
        return parts.url!
    }

    /// Apple Maps: driving directions to one place, or every place shown on the map for several.
    static func appleMaps(_ stops: [Site]) {
        let items = stops.map { site in
            let item = MKMapItem(location: CLLocation(latitude: site.latitude, longitude: site.longitude), address: nil)
            item.name = site.name.resolved
            return item
        }
        if items.count == 1 {
            items[0].openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
        } else {
            MKMapItem.openMaps(with: items, launchOptions: nil)
        }
    }
}

/// The black «Directions» bar on a site or museum page: asks which maps app to open.
struct DirectionsButton: View {
    let site: Site
    @State private var choosing = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button { choosing = true } label: {
            Text(String(localized: "Directions", bundle: .chosen).uppercased())
                .font(.text(13, relativeTo: .footnote))
                .tracking(2.4)
                .foregroundStyle(Color(uiColor: .systemBackground))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Color.primary)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .padding(.horizontal, 20)
        .confirmationDialog(String(localized: "Open directions in", bundle: .chosen), isPresented: $choosing, titleVisibility: .visible) {
            Button("Google Maps") { openURL(Directions.googleMaps([site])) }
            Button(String(localized: "Apple Maps", bundle: .chosen)) { Directions.appleMaps([site]) }
            Button(String(localized: "Cancel", bundle: .chosen), role: .cancel) {}
        }
    }
}

/// Two quiet links under a list of stops: the whole route in Google Maps, the places in Apple Maps.
struct RouteLinks: View {
    let stops: [Site]
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { openURL(Directions.googleMaps(stops)) } label: {
                Label(String(localized: "Route in Google Maps", bundle: .chosen), systemImage: "arrow.triangle.turn.up.right.diamond")
            }
            Button { Directions.appleMaps(stops) } label: {
                Label(String(localized: "Show in Apple Maps", bundle: .chosen), systemImage: "map")
            }
            if stops.count > Directions.googleStopLimit {
                Text("Google Maps takes the first \(Directions.googleStopLimit) places.")
                    .font(.label)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.detail)
        .buttonStyle(.plain)
        .disabled(stops.isEmpty)
    }
}
