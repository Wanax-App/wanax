import MapKit
import SwiftUI

/// The page for one site or feature. Pushed onto whatever navigation stack shows it.
struct SiteDetailView: View {
    @Environment(SiteStore.self) private var store
    let site: Site
    /// Editorial layout: edge-to-edge photo instead of an inset card.
    var fullBleedPhoto = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                photo
                header
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(site.description.resolved, id: \.self) { paragraph in
                        Text(paragraph)
                            .font(.body)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal)
                featureList
                highlights
                directionsButton
            }
            .padding(.bottom, 32)
        }
        .navigationTitle(site.name.resolved)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var photo: some View {
        if let credit = site.photo {
            VStack(alignment: .leading, spacing: 6) {
                SitePhoto(site: site)
                    .aspectRatio(fullBleedPhoto ? 4 / 3 : 3 / 2, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: fullBleedPhoto ? 0 : 14, style: .continuous))
                    .padding(.horizontal, fullBleedPhoto ? 0 : 16)
                PhotoCreditLine(credit: credit)
                    .padding(.horizontal)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(site.kind.title) + Text(" · ") + Text(site.period.title)
            } icon: {
                Image(systemName: site.kind.symbol)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(site.name.resolved)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
            if let greek = site.greekName {
                Text(greek)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            Text(site.dating.resolved)
                .font(.headline)
                .padding(.top, 2)
            if let parent = store.parent(of: site) {
                NavigationLink(value: parent) {
                    Label(parent.name.resolved, systemImage: "arrow.turn.left.up")
                        .font(.subheadline.weight(.medium))
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal)
    }

    @ViewBuilder private var featureList: some View {
        let features = store.features(of: site)
        if !features.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("On site")
                    .font(.title3.bold())
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                ForEach(features) { feature in
                    NavigationLink(value: feature) {
                        FeatureRow(site: feature)
                            .padding(.horizontal)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    if feature.id != features.last?.id {
                        Divider().padding(.leading, 76)
                    }
                }
            }
        }
    }

    @ViewBuilder private var highlights: some View {
        let items = site.highlights.resolved
        if store.features(of: site).isEmpty && !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("What to see")
                    .font(.title3.bold())
                ForEach(items, id: \.self) { item in
                    Label(item, systemImage: "circle.fill")
                        .labelStyle(BulletLabelStyle())
                }
            }
            .padding(.horizontal)
        }
    }

    private var directionsButton: some View {
        Button(action: openDirections) {
            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .tint(.primary)
        .foregroundStyle(Color(uiColor: .systemBackground))
        .padding(.horizontal)
    }

    private func openDirections() {
        let item = MKMapItem(location: CLLocation(latitude: site.latitude, longitude: site.longitude), address: nil)
        item.name = site.name.resolved
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}

/// Row for a feature in a site's list.
struct FeatureRow: View {
    let site: Site

    var body: some View {
        HStack(spacing: 14) {
            SiteThumbnail(site: site, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(site.name.resolved)
                    .font(.headline)
                Text(site.summary.resolved)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

private struct BulletLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            configuration.icon
                .font(.system(size: 5))
                .foregroundStyle(.secondary)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
            configuration.title
        }
    }
}
