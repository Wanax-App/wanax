import MapKit
import SwiftUI

/// The page for one site or feature. Pushed onto whatever navigation stack shows it.
struct SiteDetailView: View {
    @Environment(SiteStore.self) private var store
    let site: Site
    /// Feature tapped on the plan; opens its page.
    @State private var planTarget: Site?

    private var features: [Site] { store.features(of: site) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                photo
                header
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(site.description.resolved, id: \.self) { paragraph in
                        Text(paragraph)
                            .font(.reading)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 20)
                museumLink
                plan
                featureList
                FindsInMuseums(exhibits: store.exhibits(foundAt: site))
                directionsButton
                LiteratureList(sources: site.bibliography ?? [])
            }
            .padding(.bottom, 48)
        }
        .displayTitle(site.name.resolved)
        .navigationDestination(item: $planTarget) { SiteDetailView(site: $0) }
    }

    @ViewBuilder private var photo: some View {
        if !site.photos.isEmpty {
            PhotoGallery(photos: site.photos)
        }
    }

    /// On a museum's own point, a way into its exhibit guide.
    @ViewBuilder private var museumLink: some View {
        if let museum = store.museum(at: site) {
            NavigationLink(value: museum) {
                HStack {
                    Text("Exhibit guide")
                        .font(.rowTitle)
                    Spacer()
                    Text("\(museum.exhibits.count) exhibits")
                        .font(.detail)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 16)
                .overlay(alignment: .top) { Divider() }
                .overlay(alignment: .bottom) { Divider() }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                SignBadge(kind: site.kind, size: 28, filled: false)
                CaptionLabel(text: String(localized: site.kind.title) + " · " + String(localized: site.period.title))
            }
            Text(site.name.resolved)
                .font(.siteTitle)
                .fixedSize(horizontal: false, vertical: true)
            if let greek = site.greekName {
                // Old Standard lacks accented Greek, so Greek uses the system serif.
                Text(greek)
                    .font(.system(.title3, design: .serif).italic())
                    .foregroundStyle(.secondary)
            }
            Rectangle()
                .frame(width: 36, height: 1)
                .padding(.vertical, 4)
            Text(site.dating.resolved)
                .font(.detail)
            if let remains = site.remains {
                Text(remains.resolved)
                    .font(.italicDetail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let parent = store.parent(of: site) {
                NavigationLink(value: parent) {
                    Text(parent.name.resolved)
                        .font(.detail)
                        .underline()
                }
            }
        }
        .padding(.horizontal, 20)
    }

    /// A small map of the site with its features numbered, like a plan in an excavation report.
    @ViewBuilder private var plan: some View {
        if !features.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Plan")
                    .font(.sectionTitle)
                    .padding(.horizontal, 20)
                Map(initialPosition: .region(.fitting([site] + features)), interactionModes: [.pan, .zoom]) {
                    Annotation(site.name.resolved, coordinate: site.coordinate) {
                        SignBadge(kind: site.kind, size: 26)
                    }
                    .annotationTitles(.hidden)
                    ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                        Annotation(feature.name.resolved, coordinate: feature.coordinate) {
                            Button { planTarget = feature } label: {
                                PlanNumber(number: index + 1)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(feature.name.resolved))
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .monochromeMap()
                .frame(height: 340)
            }
        }
    }

    @ViewBuilder private var featureList: some View {
        if !features.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("On site")
                    .font(.sectionTitle)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                    NavigationLink(value: feature) {
                        FeatureRow(number: index + 1, site: feature)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 66)
                }
            }
        }
    }

    @ViewBuilder private var highlights: some View {
        let items = site.highlights.resolved
        if features.isEmpty && !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("What to see")
                    .font(.sectionTitle)
                ForEach(items, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("·")
                        Text(item)
                    }
                    .font(.reading)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var directionsButton: some View {
        Button(action: openDirections) {
            Text(String(localized: "Directions").uppercased())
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
    }

    private func openDirections() {
        let item = MKMapItem(location: CLLocation(latitude: site.latitude, longitude: site.longitude), address: nil)
        item.name = site.name.resolved
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}

/// Numbered disc on a site plan.
struct PlanNumber: View {
    let number: Int

    var body: some View {
        Text("\(number)")
            .font(.display(12, semibold: true, relativeTo: .caption))
            .foregroundStyle(Color(uiColor: .systemBackground))
            .frame(width: 24, height: 24)
            .background(Circle().fill(Color.primary))
            .overlay(Circle().strokeBorder(Color(uiColor: .systemBackground), lineWidth: 1.5))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// Numbered row for a feature; the number matches the plan.
struct FeatureRow: View {
    let number: Int
    let site: Site

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text("\(number)")
                .font(.display(20, relativeTo: .headline))
                .frame(width: 30, alignment: .trailing)
            VStack(alignment: .leading, spacing: 4) {
                Text(site.name.resolved)
                    .font(.rowTitle)
                Text(site.summary.resolved)
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

/// Instant press feedback on touch-down, released with the shared spring (apple-design skill).
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(configuration.isPressed ? .easeOut(duration: 0.1) : Theme.spring, value: configuration.isPressed)
    }
}
