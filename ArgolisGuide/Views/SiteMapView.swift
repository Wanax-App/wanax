import MapKit
import SwiftUI

struct SiteMapView: View {
    @Environment(SiteStore.self) private var store
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var selectedID: Site.ID?
    /// Width of the visible map in degrees; the screen is tall, so width is the stable zoom measure.
    @State private var longitudeSpan = MKCoordinateRegion.argolid.span.longitudeDelta
    @State private var path: [Site] = []

    private var selectedSite: Site? {
        store.sites.first { $0.id == selectedID }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Map(position: $position, selection: $selectedID) {
                ForEach(store.sites) { site in
                    Annotation(site.name.resolved, coordinate: site.coordinate, anchor: .center) {
                        pin(for: site)
                    }
                    .annotationTitles(.hidden)
                    .tag(site.id)
                }
            }
            .monochromeMap()
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .onMapCameraChange { context in
                longitudeSpan = context.region.span.longitudeDelta
            }
            .safeAreaInset(edge: .bottom) {
                if let site = selectedSite {
                    SiteCard(site: site) { path.append(site) }
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(Theme.spring, value: selectedID)
            .overlay(alignment: .topLeading) { header }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Site.self) { SiteDetailView(site: $0) }
        }
    }

    private func pin(for site: Site) -> some View {
        let isSelected = site.id == selectedID
        let showsLabel = isSelected || longitudeSpan < (site.minor ? 0.1 : 0.7)
        return Button {
            selectedID = isSelected ? nil : site.id
        } label: {
            SiteMarker(isSelected: isSelected)
                .overlay(alignment: .top) {
                    if showsLabel {
                        MapLabel(text: site.name.resolved)
                            .offset(y: isSelected ? 28 : 14)
                    }
                }
                // The square is small; the touch target is a full 44 pt.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(site.name.resolved))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Argolid")
                .font(.twTitle)
            Eyebrow(text: String(localized: "Archaeological guide"))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.paper)
        .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: Theme.hairline))
        .padding()
        .accessibilityElement(children: .combine)
    }
}

/// Compact card for the selected pin; tapping it opens the site page.
struct SiteCard: View {
    let site: Site
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: 12) {
                if site.photo != nil {
                    SitePhoto(site: site)
                        .frame(width: 72, height: 72)
                        .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: Theme.hairline))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: String(localized: site.period.title))
                    Text(site.name.resolved)
                        .font(.twHeadline)
                    Text(site.summary.resolved)
                        .font(.twCallout)
                        .foregroundStyle(Theme.faded)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right")
                    .font(.body.weight(.light))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper)
            .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: Theme.hairline))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(Theme.ink)
        .accessibilityHint(Text("Opens the site page"))
    }
}

/// Instant press feedback on touch-down, released with the shared spring.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(configuration.isPressed ? .easeOut(duration: 0.1) : Theme.spring, value: configuration.isPressed)
    }
}
