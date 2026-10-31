import MapKit
import SwiftUI

/// Two tabs: the map, and the list of sites with their pages and plans.
struct GuideView: View {
    var body: some View {
        TabView {
            Tab("Map", systemImage: "map") {
                MapTab()
            }
            Tab("Sites", systemImage: "list.bullet") {
                SitesTab()
            }
            Tab("Museums", systemImage: "building.columns") {
                MuseumsTab()
            }
        }
        .font(.reading)
        .tint(.primary)
    }
}

/// Full-screen map; a tapped site opens in a sheet that leaves the map usable.
private struct MapTab: View {
    @Environment(SiteStore.self) private var store
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var selection: Site.ID?

    private static let half = PresentationDetent.fraction(0.45)

    var body: some View {
        GuideMap(position: $position, selection: $selection)
            .sheet(item: selectedSite) { site in
                NavigationStack {
                    SiteDetailView(site: site)
                        .guideDestinations()
                }
                .tint(.primary)
                .presentationDetents([Self.half, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: Self.half))
            }
            .onChange(of: selection) { _, id in
                guard let site = id.flatMap(store.site(id:)) else { return }
                focus(on: site)
            }
    }

    private var selectedSite: Binding<Site?> {
        Binding(get: { selection.flatMap(store.site(id:)) }, set: { selection = $0?.id })
    }

    /// Frames the site and its features in the part of the map the sheet leaves visible.
    private func focus(on site: Site) {
        var region = MKCoordinateRegion.fitting([site] + store.features(of: site))
        region.center.latitude -= region.span.latitudeDelta * 0.4
        region.span.latitudeDelta *= 1.8
        withAnimation(Theme.spring) { position = .region(region) }
    }
}

private struct SitesTab: View {
    @State private var showsLegend = false

    var body: some View {
        NavigationStack {
            SiteBrowser()
                .guideDestinations()
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showsLegend = true } label: {
                            Text(SiteKind.palace.sign.glyph)
                                .font(.title3)
                        }
                        .accessibilityLabel(Text("Signs on the map"))
                    }
                }
        }
        .sheet(isPresented: $showsLegend) {
            NavigationStack { SignLegendView() }
                .tint(.primary)
        }
    }
}

/// Search plus main sites grouped by period.
struct SiteBrowser: View {
    @Environment(SiteStore.self) private var store
    @State private var query = ""

    var body: some View {
        List {
            if query.isEmpty {
                ForEach(Period.allCases) { period in
                    let sites = store.mainSites(in: period)
                    if !sites.isEmpty {
                        Section {
                            ForEach(sites) { site in
                                NavigationLink(value: site) { SiteListRow(site: site) }
                                // Every feature on the map is listed under its site, numbered as on the plan.
                                ForEach(Array(store.features(of: site).enumerated()), id: \.element.id) { index, feature in
                                    NavigationLink(value: feature) {
                                        FeatureListRow(number: index + 1, site: feature)
                                    }
                                }
                            }
                        } header: {
                            Text(period.title)
                                .font(.sectionTitle)
                                .foregroundStyle(.primary)
                                .textCase(nil)
                        }
                    }
                }
            } else {
                ForEach(results) { site in
                    NavigationLink(value: site) { SiteListRow(site: site) }
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if !query.isEmpty && results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search sites"))
        .displayTitle(String(localized: "Argolid"))
    }

    /// Every site and feature, in either language or Greek.
    private var results: [Site] {
        store.sites.filter { $0.matches(query) }
    }
}

/// Indented row for a feature under its site in the full list.
struct FeatureListRow: View {
    let number: Int
    let site: Site

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number)")
                .font(.display(15, relativeTo: .subheadline))
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .trailing)
            SiteThumbnail(site: site, size: 40)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
            VStack(alignment: .leading, spacing: 2) {
                Text(site.name.resolved)
                    .font(.display(17, relativeTo: .body))
                Text(String(localized: site.kind.title) + " · " + site.dating.resolved)
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.leading, 30)
        .padding(.vertical, 2)
    }
}

/// Row with thumbnail, name and either the feature count or the parent site.
struct SiteListRow: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        HStack(spacing: 16) {
            SiteThumbnail(site: site)
            VStack(alignment: .leading, spacing: 4) {
                Text(site.name.resolved)
                    .font(.rowTitle)
                Group {
                    if let parent = store.parent(of: site) {
                        Text(parent.name.resolved)
                    } else {
                        let count = store.features(of: site).count
                        if count > 0 {
                            Text(site.dating.resolved) + Text(" · ") + Text("\(count) features")
                        } else {
                            Text(site.dating.resolved)
                        }
                    }
                }
                .font(.detail)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }
        }
        .padding(.vertical, 6)
    }
}

extension Site {
    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return true }
        return [name.ru, name.en, greekName ?? ""].contains {
            $0.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }
}

#Preview {
    GuideView()
        .environment(SiteStore())
}
