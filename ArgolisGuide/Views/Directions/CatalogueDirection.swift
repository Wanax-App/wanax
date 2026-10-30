import MapKit
import SwiftUI

/// Direction "Catalogue": an editorial museum catalogue. New York serif, large photographs,
/// one long scroll of sites; the map is a second tab.
struct CatalogueDirection: View {
    var body: some View {
        TabView {
            Tab("Guide", systemImage: "book") {
                NavigationStack {
                    CatalogueHome()
                        .navigationDestination(for: Site.self) { SiteDetailView(site: $0, fullBleedPhoto: true) }
                }
            }
            Tab("Map", systemImage: "map") {
                CatalogueMap()
            }
        }
        .fontDesign(.serif)
        .tint(.primary)
    }
}

private struct CatalogueHome: View {
    @Environment(SiteStore.self) private var store

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 40) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Argolid")
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                    Text("Archaeological guide to the Argive plain")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)

                ForEach(Period.allCases) { period in
                    let sites = store.mainSites(in: period)
                    if !sites.isEmpty {
                        VStack(alignment: .leading, spacing: 28) {
                            Text(period.title)
                                .font(.title2.bold())
                                .padding(.horizontal, 20)
                            ForEach(sites) { site in
                                NavigationLink(value: site) { CatalogueCard(site: site) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 24)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CatalogueCard: View {
    @Environment(SiteStore.self) private var store
    let site: Site

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if site.photo != nil {
                SitePhoto(site: site)
                    .aspectRatio(4 / 3, contentMode: .fit)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(site.dating.resolved)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(site.name.resolved)
                    .font(.title.bold())
                Text(site.summary.resolved)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                let count = store.features(of: site).count
                if count > 0 {
                    Text("\(count) features")
                        .font(.footnote.weight(.semibold))
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 20)
        }
        .contentShape(Rectangle())
    }
}

private struct CatalogueMap: View {
    @Environment(SiteStore.self) private var store
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var selection: Site.ID?

    var body: some View {
        NavigationStack {
            GuideMap(position: $position, selection: $selection)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: isShowingSite) {
                    if let site = selection.flatMap(store.site(id:)) {
                        SiteDetailView(site: site, fullBleedPhoto: true)
                            .navigationDestination(for: Site.self) { SiteDetailView(site: $0, fullBleedPhoto: true) }
                    }
                }
        }
    }

    private var isShowingSite: Binding<Bool> {
        Binding(get: { selection != nil }, set: { if !$0 { selection = nil } })
    }
}

#Preview("Catalogue") {
    CatalogueDirection()
        .environment(SiteStore())
}
