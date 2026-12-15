import SwiftUI

extension View {
    /// Every page a guide stack can push: sites, museums and exhibits link to one another.
    func guideDestinations() -> some View {
        navigationDestination(for: Site.self) { SiteDetailView(site: $0) }
            .navigationDestination(for: Museum.self) { MuseumView(museum: $0) }
            .navigationDestination(for: Exhibit.self) { ExhibitView(exhibit: $0) }
    }
}

/// Third tab: the museums of the Argolid.
struct MuseumsTab: View {
    @Environment(SiteStore.self) private var store
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 44) {
                    ForEach(store.museums) { museum in
                        NavigationLink(value: museum) { MuseumCard(museum: museum) }
                            .buttonStyle(PressableStyle())
                            .reveal()
                    }
                }
                .padding(.vertical, 24)
            }
            .displayTitle(String(localized: "Museums", bundle: .chosen))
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
        VStack(alignment: .leading, spacing: 14) {
            if let photo = museum.photos.first {
                SitePhoto(asset: photo.asset)
                    .aspectRatio(3 / 2, contentMode: .fit)
            }
            VStack(alignment: .leading, spacing: 8) {
                CaptionLabel(text: museum.city.resolved)
                Text(museum.name.resolved)
                    .font(.sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                Text(museum.summary.resolved)
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(museum.exhibits.count) exhibits")
                    .font(.label)
                    .tracking(1.2)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 20)
        }
        .contentShape(Rectangle())
    }
}

/// A museum page: introduction, then its exhibits as a two-column catalogue.
struct MuseumView: View {
    @Environment(SiteStore.self) private var store
    let museum: Museum

    private let columns = [GridItem(.flexible(), spacing: 14, alignment: .top), GridItem(.flexible(), spacing: 14, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                PhotoGallery(photos: museum.photos)
                VStack(alignment: .leading, spacing: 10) {
                    CaptionLabel(text: museum.city.resolved)
                    Text(museum.name.resolved)
                        .font(.siteTitle)
                        .reveal()
                        .fixedSize(horizontal: false, vertical: true)
                    Rectangle()
                        .frame(width: 36, height: 1)
                        .padding(.vertical, 4)
                    ForEach(museum.description.resolved, id: \.self) { paragraph in
                        Text(paragraph)
                            .font(.reading)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let site = store.site(id: museum.siteId) {
                        NavigationLink(value: site) {
                            Text("On the map")
                                .font(.detail)
                                .underline()
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 16) {
                    Text("Exhibits")
                        .font(.sectionTitle)
                    LazyVGrid(columns: columns, spacing: 28) {
                        ForEach(museum.exhibits) { exhibit in
                            NavigationLink(value: exhibit) { ExhibitCard(exhibit: exhibit) }
                                .buttonStyle(PressableStyle())
                                .edgeFade()
                        }
                    }
                }
                .padding(.horizontal, 20)

                if let site = store.site(id: museum.siteId) {
                    VisitCard(site: site)
                    DirectionsButton(site: site)
                }

                LiteratureList(sources: museum.bibliography)
            }
            .padding(.bottom, 48)
        }
        .displayTitle(museum.name.resolved)
    }
}

/// Square photo with name and date, as in a printed catalogue.
struct ExhibitCard: View {
    let exhibit: Exhibit

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let photo = exhibit.photos.first {
                        SitePhoto(asset: photo.asset, pixels: 600)
                    }
                }
                .clipped()
            Text(exhibit.name.resolved)
                .font(.display(16, semibold: true, relativeTo: .headline))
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                PhotoGallery(photos: exhibit.photos)
                VStack(alignment: .leading, spacing: 10) {
                    CaptionLabel(text: exhibit.material.resolved + " · " + exhibit.dating.resolved)
                    Text(exhibit.name.resolved)
                        .font(.siteTitle)
                        .reveal()
                        .fixedSize(horizontal: false, vertical: true)
                    Rectangle()
                        .frame(width: 36, height: 1)
                        .padding(.vertical, 4)
                    findSpot
                    if let museum = store.museum(holding: exhibit) {
                        NavigationLink(value: museum) {
                            Text("Museum: \(museum.name.resolved)")
                                .font(.detail)
                                .underline()
                        }
                    }
                }
                .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 16) {
                    ForEach(exhibit.description.resolved, id: \.self) { paragraph in
                        Text(paragraph)
                            .font(.reading)
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 20)

                LiteratureList(sources: exhibit.bibliography)
            }
            .padding(.bottom, 48)
        }
        .displayTitle(exhibit.name.resolved)
    }

    @ViewBuilder private var findSpot: some View {
        if let site = exhibit.foundAt.flatMap(store.site(id:)) {
            NavigationLink(value: site) {
                Text("Found: \(site.name.resolved)")
                    .font(.detail)
                    .underline()
            }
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
                    .padding(.horizontal, 20)
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(exhibits) { exhibit in
                            NavigationLink(value: exhibit) {
                                ExhibitCard(exhibit: exhibit)
                                    .frame(width: 150)
                            }
                            .buttonStyle(PressableStyle())
                            .edgeFade()
                        }
                    }
                    .padding(.horizontal, 20)
                }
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
                ForEach(sources, id: \.self) { source in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(source)
                            .font(.detail)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let url = store.openAccess[source] {
                            Link(destination: url) {
                                Label(String(localized: "Read online", bundle: .chosen), systemImage: "arrow.up.right")
                                    .labelStyle(.titleAndIcon)
                                    .font(.label)
                                    .underline()
                            }
                            .accessibilityHint(Text("Opens a free copy of this source"))
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }
}
