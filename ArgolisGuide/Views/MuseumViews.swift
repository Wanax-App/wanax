import SwiftUI

extension View {
    /// Every page a guide stack can push: sites, museums and exhibits link to one another.
    func guideDestinations() -> some View {
        navigationDestination(for: Site.self) { SiteDetailView(site: $0) }
            .navigationDestination(for: Museum.self) { MuseumView(museum: $0) }
            .navigationDestination(for: Exhibit.self) { ExhibitView(exhibit: $0) }
    }
}

/// Third tab: the museums with Mycenaean collections, Athens first, then the Argolid and the rest of Greece.
struct MuseumsTab: View {
    @Environment(SiteStore.self) private var store
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 36) {
                    ForEach(store.museums) { museum in
                        NavigationLink(value: museum) { MuseumCard(museum: museum) }
                            .buttonStyle(PressableStyle())
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .navigationTitle(String(localized: "Museums", bundle: .chosen))
            .guideDestinations()
        }
        .onAppear {
            if ScreenshotScene.current == .panoply, path.isEmpty,
               let museum = store.museums.first(where: { $0.id == "museum-nafplio" }),
               let exhibit = museum.exhibits.first(where: { $0.id == "naf-panoply" }) {
                path.append(museum)
                path.append(exhibit)
            }
        }
    }
}

private struct MuseumCard: View {
    let museum: Museum

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let photo = museum.photos.first {
                Color.clear
                    .aspectRatio(3 / 2, contentMode: .fit)
                    .overlay { SitePhoto(photo: photo, pixels: 1320) }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(museum.name.resolved)
                    .font(.sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                Text(museum.city.resolved + " · " + String(localized: "\(museum.exhibits.count) exhibits", bundle: .chosen))
                    .font(.detail)
                    .foregroundStyle(.secondary)
                Text(museum.summary.resolved)
                    .font(.detail)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .pageMargin()
        }
        .contentShape(Rectangle())
    }
}

/// A museum page: introduction, then its exhibits as a two-column catalogue.
struct MuseumView: View {
    @Environment(SiteStore.self) private var store
    let museum: Museum

    @State private var headlineBottom = CGFloat.infinity
    private let columns = [GridItem(.flexible(), spacing: 14, alignment: .top), GridItem(.flexible(), spacing: 14, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if let photo = museum.photos.first { PagePhoto(photo: photo) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(museum.city.resolved)
                        .font(.detail)
                        .foregroundStyle(.secondary)
                    Text(museum.name.resolved)
                        .font(.siteTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .headline(bottom: $headlineBottom)
                        .accessibilityAddTraits(.isHeader)
                    if let site = store.site(id: museum.siteId) {
                        ShowOnMapButton(site: site)
                            .padding(.top, 4)
                    }
                }
                .pageMargin()

                PageText(paragraphs: museum.description.resolved, photos: museum.photos)

                VStack(alignment: .leading, spacing: 16) {
                    Text("Exhibits")
                        .font(.sectionTitle)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(museum.exhibits) { exhibit in
                            NavigationLink(value: exhibit) { ExhibitCard(exhibit: exhibit) }
                                .buttonStyle(PressableStyle())
                        }
                    }
                }
                .pageMargin()

                if let site = store.site(id: museum.siteId) {
                    VStack(alignment: .leading, spacing: 16) {
                        VisitCard(site: site)
                        DirectionsButton(site: site)
                    }
                }

                LiteratureList(sources: museum.bibliography)
            }
            .padding(.bottom, 48)
            .coordinateSpace(.named(Theme.pageSpace))
        }
        .pageTitle(museum.name.resolved, headlineBottom: headlineBottom)
    }
}

/// Square photo with name and date, as in a printed catalogue.
struct ExhibitCard: View {
    let exhibit: Exhibit

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let photo = exhibit.photos.first {
                        SitePhoto(photo: photo, pixels: 600)
                    }
                }
                .padding(.bottom, 6)
            Text(exhibit.name.resolved)
                .font(.detail.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text(exhibit.dating.resolved)
                .font(.label)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

/// An exhibit page, linked to the place it was found and the museum that holds it.
struct ExhibitView: View {
    @Environment(SiteStore.self) private var store
    let exhibit: Exhibit
    @State private var headlineBottom = CGFloat.infinity

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if let photo = exhibit.photos.first { PagePhoto(photo: photo) }
                VStack(alignment: .leading, spacing: 6) {
                    Text(exhibit.material.resolved + " · " + exhibit.dating.resolved)
                        .font(.detail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(exhibit.name.resolved)
                        .font(.siteTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .headline(bottom: $headlineBottom)
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: 6) {
                        findSpot
                        if let museum = store.museum(holding: exhibit) {
                            PageLink(value: museum, text: Text("Museum: \(museum.name.resolved)"))
                        }
                    }
                    .padding(.top, 6)
                }
                .pageMargin()

                PageText(paragraphs: exhibit.description.resolved, photos: exhibit.photos)

                LiteratureList(sources: exhibit.bibliography)
            }
            .padding(.bottom, 48)
            .coordinateSpace(.named(Theme.pageSpace))
        }
        .pageTitle(exhibit.name.resolved, headlineBottom: headlineBottom)
    }

    @ViewBuilder private var findSpot: some View {
        if let site = exhibit.foundAt.flatMap(store.site(id:)) {
            PageLink(value: site, text: Text("Found: \(site.name.resolved)"))
        } else if let place = exhibit.findSpot {
            Text("Found: \(place.resolved)")
                .font(.detail)
        }
    }
}

/// Exhibits from this site, shown at the foot of a site page.
struct FindsInMuseums: View {
    let exhibits: [Exhibit]

    var body: some View {
        if !exhibits.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                Text("Finds in museums")
                    .font(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                    .pageMargin()
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(exhibits) { exhibit in
                            NavigationLink(value: exhibit) {
                                ExhibitCard(exhibit: exhibit)
                                    .frame(width: 150)
                            }
                            .buttonStyle(PressableStyle())
                        }
                    }
                    .scrollTargetLayout()
                    .pageMargin()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
        }
    }
}

/// Sources at the end of a page, in a smaller face. Where a free copy exists online
/// (Perseus, Hesperia, Heidelberg and Persée scans), a link to read it follows the entry.
struct LiteratureList: View {
    @Environment(SiteStore.self) private var store
    let sources: [String]

    var body: some View {
        if !sources.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Literature")
                    .font(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                ForEach(sources, id: \.self) { source in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(source)
                            .font(.detail)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let url = store.openAccess[source] {
                            Link(destination: url) {
                                Label(String(localized: "Read online", bundle: .chosen), systemImage: "arrow.up.right")
                                    .labelStyle(TrailingIconLabelStyle())
                                    .font(.label.weight(.medium))
                            }
                            .foregroundStyle(.primary)
                            .accessibilityHint(Text("Opens a free copy of this source"))
                        }
                    }
                }
            }
            .pageMargin()
        }
    }
}
