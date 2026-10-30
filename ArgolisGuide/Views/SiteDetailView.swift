import MapKit
import SwiftUI

struct SiteDetailView: View {
    let site: Site

    var body: some View {
        ScrollView {
            if let credit = site.photo {
                VStack(alignment: .leading, spacing: 8) {
                    SitePhoto(site: site)
                        .aspectRatio(4 / 3, contentMode: .fit)
                    PhotoCreditLine(credit: credit)
                        .padding(.horizontal, 20)
                }
            }
            VStack(alignment: .leading, spacing: 20) {
                titleBlock
                Rule()
                locationMap
                ForEach(site.description.resolved, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.twBody)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                highlights
                directionsButton
            }
            .padding(20)
        }
        .background(Theme.paper)
        .typewriterTitle(site.name.resolved)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: eyebrow)
            Text(site.name.resolved)
                .font(.twLargeTitle)
                .fixedSize(horizontal: false, vertical: true)
            Text(site.greekName)
                .font(.twGreek)
                .foregroundStyle(Theme.faded)
            Text(site.dating.resolved)
                .font(.twCallout)
        }
        .accessibilityElement(children: .combine)
    }

    private var eyebrow: String {
        let period = String(localized: site.period.title)
        return site.unesco ? "\(period) · UNESCO" : period
    }

    private var locationMap: some View {
        Map(initialPosition: .camera(MapCamera(centerCoordinate: site.coordinate, distance: 4000)), interactionModes: []) {
            Annotation(site.name.resolved, coordinate: site.coordinate, anchor: .center) {
                SiteMarker(isSelected: true)
            }
            .annotationTitles(.hidden)
        }
        .monochromeMap()
        .frame(height: 200)
        .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: Theme.hairline))
        .accessibilityHidden(true)
    }

    private var highlights: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: String(localized: "What to see"))
            ForEach(site.highlights.resolved, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("—")
                    Text(item)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.twBody)
            }
        }
        .padding(.top, 4)
    }

    private var directionsButton: some View {
        Button(action: openDirections) {
            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond")
                .font(.twHeadline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(Theme.paper)
                .background(Theme.ink)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .padding(.top, 8)
    }

    private func openDirections() {
        let location = CLLocation(latitude: site.latitude, longitude: site.longitude)
        let item = MKMapItem(location: location, address: nil)
        item.name = site.name.resolved
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}
