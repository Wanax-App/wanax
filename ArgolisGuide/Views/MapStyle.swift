import MapKit
import SwiftUI

extension MKCoordinateRegion {
    /// The Argive plain from Mycenae to the gulf; Epidaurus is a pan to the east.
    static let argolid = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.63, longitude: 22.78),
        span: MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.45)
    )
}

extension View {
    /// Apple Maps has no black-and-white style, so a muted standard map is desaturated.
    func monochromeMap() -> some View {
        mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
            .grayscale(1)
    }
}

/// Square map pin: filled ink with a paper border so it reads on light and dark tiles.
struct SiteMarker: View {
    var isSelected = false

    var body: some View {
        Rectangle()
            .fill(Theme.ink)
            .frame(width: isSelected ? 16 : 10, height: isSelected ? 16 : 10)
            .overlay(Rectangle().strokeBorder(Theme.paper, lineWidth: 2))
            .padding(isSelected ? 3 : 0)
            .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: isSelected ? Theme.hairline : 0))
            .animation(Theme.spring, value: isSelected)
    }
}

/// Typed label strip shown beside a pin.
struct MapLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.twCaption)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Theme.paper)
            .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: Theme.hairline))
            .fixedSize()
    }
}
