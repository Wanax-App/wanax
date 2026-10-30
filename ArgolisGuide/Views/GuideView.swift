import MapKit
import SwiftUI

/// The Apple Maps pattern: a full-screen map under a persistent sheet that holds search,
/// the site list and site pages.
struct GuideView: View {
    @Environment(SiteStore.self) private var store
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var selection: Site.ID?
    @State private var path: [Site] = []
    @State private var detent: PresentationDetent = Self.middle

    private static let collapsed = PresentationDetent.height(120)
    private static let middle = PresentationDetent.fraction(0.42)

    var body: some View {
        GuideMap(position: $position, selection: $selection)
            .sheet(isPresented: .constant(true)) {
                NavigationStack(path: $path) {
                    SiteBrowser()
                        .navigationDestination(for: Site.self) { SiteDetailView(site: $0) }
                }
                .tint(.primary)
                .presentationDetents([Self.collapsed, Self.middle, .large], selection: $detent)
                .presentationBackgroundInteraction(.enabled(upThrough: Self.middle))
                .presentationContentInteraction(.scrolls)
                .interactiveDismissDisabled()
            }
            .onChange(of: selection) { _, id in
                guard let id, let site = store.site(id: id), path.last != site else { return }
                // A feature opens under its site, so Back leads to the site page.
                path = [store.parent(of: site), site].compactMap { $0 }
                if detent == Self.collapsed { detent = Self.middle }
            }
            .onChange(of: path) { _, path in
                guard let site = path.last else {
                    selection = nil
                    return
                }
                selection = site.id
                focus(on: site)
            }
    }

    /// Frames the site and its features in the part of the map the sheet leaves visible.
    private func focus(on site: Site) {
        var region = MKCoordinateRegion.fitting([site] + store.features(of: site))
        region.center.latitude -= region.span.latitudeDelta * 0.35
        region.span.latitudeDelta *= 1.6
        withAnimation(Theme.spring) { position = .region(region) }
    }
}

/// Sheet root: search plus main sites grouped by period.
struct SiteBrowser: View {
    @Environment(SiteStore.self) private var store
    @State private var query = ""

    var body: some View {
        List {
            if query.isEmpty {
                ForEach(Period.allCases) { period in
                    let sites = store.mainSites(in: period)
                    if !sites.isEmpty {
                        Section(String(localized: period.title)) {
                            ForEach(sites) { site in
                                NavigationLink(value: site) { SiteListRow(site: site) }
                            }
                        }
                    }
                }
            } else {
                ForEach(results) { site in
                    NavigationLink(value: site) { SiteListRow(site: site) }
                }
            }
        }
        .overlay {
            if !query.isEmpty && results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search sites"))
        .navigationTitle("Argolid")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Every site and feature, in either language or Greek.
    private var results: [Site] {
        store.sites.filter { $0.matches(query) }
    }
}

/// Row with thumbnail, name and either the feature count or the parent site.
struct SiteListRow: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        HStack(spacing: 14) {
            SiteThumbnail(site: site)
            VStack(alignment: .leading, spacing: 2) {
                Text(site.name.resolved)
                    .font(.headline)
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
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }
        }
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
