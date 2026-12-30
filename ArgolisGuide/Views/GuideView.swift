import MapKit
import SwiftData
import SwiftUI

/// The five tabs, as many as the bar of an iPhone holds: a sixth would hide the last two under «More».
struct GuideView: View {
    @Binding var language: String
    /// Kept across a change of language, which rebuilds this view, so the reader stays on the Guide tab.
    @SceneStorage("tab") private var tab = ScreenshotScene.current?.tab ?? 0
    @State private var finder = MapFinder()

    var body: some View {
        TabView(selection: $tab) {
            Tab("Map", systemImage: "map", value: 0) {
                MapTab()
            }
            Tab("Sites", systemImage: "list.bullet", value: 1) {
                SitesTab()
            }
            Tab("Museums", systemImage: "building.columns", value: 2) {
                MuseumsTab()
            }
            Tab("Pausanias", systemImage: "scroll", value: 4) {
                NavigationStack {
                    PausaniasView()
                        .guideDestinations()
                }
            }
            Tab("Guide", systemImage: "book.closed", value: 3) {
                ReferenceTab(language: $language)
            }
        }
        .tint(.primary)
        .environment(finder)
        .onChange(of: finder.request) { _, _ in tab = 0 }
        .onAppear {
            // A screenshot launch opens its own tab, whatever tab was open last time.
            if let scene = ScreenshotScene.current { tab = scene.tab }
        }
    }
}

/// Full-screen map; a tapped site opens in a sheet that leaves the map usable.
private struct MapTab: View {
    @Environment(SiteStore.self) private var store
    @Environment(MyPlaces.self) private var places
    @Environment(MapFinder.self) private var finder
    @AppStorage("placesFilter") private var placesFilter = "all"
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var selection: Site.ID? = ScreenshotScene.current == .plan ? "mycenae" : nil
    @State private var era: MapEra = ScreenshotScene.current == .middleBronze ? .period(.middleBronze) : .all

    /// The site last shown, which stays on the sheet while it slides away.
    @State private var last: Site?
    @State private var detent = Self.half
    /// Raised when a page opened inside the sheet leads back to the sheet's own site.
    @State private var restarts = 0

    private static let half = PresentationDetent.fraction(0.45)

    var body: some View {
        GuideMap(position: $position, selection: $selection, era: era)
            .safeAreaInset(edge: .top) { TimelineBar(era: $era) }
            // One sheet for every site. A sheet given its site as an item is closed and opened again
            // for the next one, and the new one forgets the heights set here and covers the map.
            .sheet(isPresented: showsSite) {
                ZStack {
                    if let site = selection.flatMap(store.site(id:)) ?? last {
                        NavigationStack {
                            SiteDetailView(site: site, photoFirst: false)
                                .guideDestinations()
                        }
                        // Another pin tapped under the open sheet starts a new page: at its top,
                        // without the photos or the pages opened from the last one.
                        .id("\(site.id) \(restarts)")
                    }
                }
                .tint(.primary)
                .presentationDetents([Self.half, .large], selection: $detent)
                .presentationBackgroundInteraction(.enabled(upThrough: Self.half))
            }
            .onChange(of: selection) { _, id in
                guard let site = id.flatMap(store.site(id:)) else { return }
                last = site
                detent = Self.half
                focus(on: site)
            }
            // Also on the map's first appearance: the request may be what opened this tab.
            .onChange(of: finder.request, initial: true) { _, request in
                if let site = request?.site { show(site) }
            }
            .onAppear {
                // A site preselected for a screenshot is framed like a tapped one.
                if let site = selection.flatMap(store.site(id:)) { focus(on: site) }
            }
    }

    private var showsSite: Binding<Bool> {
        Binding(get: { selection != nil }, set: { if !$0 { selection = nil } })
    }

    /// Opens the card of a site asked for on its page. A filter that would hide its pin is lifted.
    private func show(_ site: Site) {
        if !era.shows(site, in: store) { era = .all }
        if !places.passes(placesFilter, site) { placesFilter = "all" }
        if selection == site.id {
            restarts += 1
            detent = Self.half
            focus(on: site)
        } else {
            selection = site.id
        }
    }

    /// Frames the site and its features in the part of the map the sheet leaves visible.
    private func focus(on site: Site) {
        let features = store.features(of: site)
        var region = MKCoordinateRegion.fitting([site] + features, minimumSpan: features.isEmpty ? span(around: site) : 0.006)
        region.center.latitude -= region.span.latitudeDelta * 0.4
        region.span.latitudeDelta *= 1.8
        withAnimation(Theme.spring) { position = .region(region) }
    }

    /// About 680 m across for a place on its own, down to 180 m among others: the nearest one then
    /// stands 60 points away, clear of the name. Places within 15 m of each other no zoom parts.
    private func span(around site: Site) -> Double {
        let here = MKMapPoint(site.coordinate)
        let nearest = store.sites.lazy
            .filter { $0.id != site.id }
            .map { MKMapPoint($0.coordinate).distance(to: here) }
            .filter { $0 > 15 }
            .min() ?? .infinity
        return min(max(nearest * 0.000058, 0.0016), 0.006)
    }
}

/// The list of sites, and from its bar the reader's own places.
private struct SitesTab: View {
    @Environment(SiteStore.self) private var store
    @State private var showsLegend = false
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            SiteBrowser()
                .guideDestinations()
                .navigationDestination(for: SitesPage.self) { page in
                    switch page {
                    case .myPlaces: MyPlacesView()
                    }
                }
                .navigationDestination(for: FolderLink.self) { FolderView(folder: $0.folder) }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink(value: SitesPage.myPlaces) {
                            Image(systemName: "bookmark")
                        }
                        .accessibilityLabel(Text("My places"))
                    }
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
        .onAppear {
            if [.mycenae, .visiting].contains(ScreenshotScene.current), path.isEmpty, let site = store.site(id: "mycenae") {
                path.append(site)
            }
            if ScreenshotScene.current == .myPlaces, path.isEmpty { path.append(SitesPage.myPlaces) }
        }
    }
}

/// The page of the Sites tab that is not a site. Pushed by value, like `ReferencePage`.
enum SitesPage: Hashable {
    case myPlaces
}

/// Search plus main sites grouped by period, with a quick-jump index down the side. A menu leaves
/// only the places Pausanias names.
struct SiteBrowser: View {
    @Environment(SiteStore.self) private var store
    @State private var query = ""
    @State private var onlyPausanias = false

    var body: some View {
        let found = store.search(query).filter(isShown)
        List {
            if query.isEmpty {
                ForEach(Period.allCases) { period in
                    let sites = store.mainSites(in: period).filter(hasShown)
                    if !sites.isEmpty {
                        Section {
                            rows(for: sites)
                        } header: {
                            Text(period.title.chosen)
                                .font(.sectionTitle)
                                .foregroundStyle(Color.primary)
                                .textCase(nil)
                        }
                        .sectionIndexLabel(Text(period.indexLabel.chosen))
                    }
                }
                // The Aegean world beyond the Argolid, region by region.
                ForEach(Region.allCases) { region in
                    let sites = store.mainSites(in: region).filter(hasShown)
                    if !sites.isEmpty {
                        Section {
                            rows(for: sites)
                        } header: {
                            Text(region.title.chosen)
                                .font(.sectionTitle)
                                .foregroundStyle(Color.primary)
                                .textCase(nil)
                        }
                        .sectionIndexLabel(Text(region.indexLabel.chosen))
                    }
                }
            } else {
                ForEach(found) { site in
                    NavigationLink(value: site) { SiteListRow(site: site) }
                }
            }
        }
        .listStyle(.plain)
        .listSectionIndexVisibility(query.isEmpty ? .visible : .hidden)
        .overlay {
            if !query.isEmpty && found.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Name, type or region"))
        .navigationTitle(String(localized: "Sites", bundle: .chosen))
        .navigationSubtitle(onlyPausanias ? String(localized: "Mentioned by Pausanias", bundle: .chosen) : "")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker(String(localized: "Show in the list", bundle: .chosen), selection: $onlyPausanias) {
                        Text("All sites").tag(false)
                        Text("Mentioned by Pausanias").tag(true)
                    }
                } label: {
                    Image(systemName: onlyPausanias ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
                }
                .accessibilityLabel(Text("Show in the list"))
                .accessibilityValue(Text(onlyPausanias ? "Mentioned by Pausanias" : "All sites"))
            }
        }
    }

    private func isShown(_ site: Site) -> Bool {
        !onlyPausanias || store.isNamedByPausanias(site)
    }

    /// A site stays in the list for the sake of a feature, such as a gate of a town.
    private func hasShown(_ site: Site) -> Bool {
        isShown(site) || store.features(of: site).contains(where: isShown)
    }

    /// A site, then every feature of it numbered as on the plan.
    @ViewBuilder private func rows(for sites: [Site]) -> some View {
        ForEach(sites) { site in
            NavigationLink(value: site) { SiteListRow(site: site) }
            ForEach(store.features(of: site).enumerated().filter { isShown($0.element) }, id: \.element.id) { index, feature in
                NavigationLink(value: feature) {
                    FeatureListRow(number: index + 1, site: feature)
                }
            }
        }
    }
}

/// Indented row for a feature under its site in the full list.
struct FeatureListRow: View {
    @Environment(SiteStore.self) private var store
    let number: Int
    let site: Site

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number)")
                .font(.detail)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 22, alignment: .trailing)
            SiteThumbnail(site: site, size: 40)
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(site.name.resolved)
                        .font(.body)
                    PlaceStatusMark(site: site)
                    if store.isNamedByPausanias(site) { PausaniasMark() }
                }
                Text(String(localized: site.kind.title.chosen) + " · " + site.dating.resolved)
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
        HStack(spacing: 14) {
            SiteThumbnail(site: site)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(site.name.resolved)
                        .font(.rowTitle)
                    PlaceStatusMark(site: site)
                    if store.isNamedByPausanias(site) { PausaniasMark() }
                }
                // Under a sign in place of a photo the line would start at the sign.
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                Group {
                    if let parent = store.parent(of: site) {
                        Text(parent.name.resolved)
                    } else {
                        let count = store.features(of: site).count
                        if count > 0 {
                            Text("\(site.dating.resolved) · \(Text("\(count) features"))")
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
        .padding(.vertical, 4)
    }
}


#Preview {
    GuideView(language: .constant(AppLanguage.code))
        .environment(SiteStore())
        .environment(MyPlaces(context: MyPlaces.makeContainer().mainContext))
}

/// What the bar over the map leaves on it: every site, those of one period, or those that
/// Pausanias saw or heard of.
enum MapEra: Hashable {
    case all, pausanias
    case period(Period)

    func shows(_ site: Site, in store: SiteStore) -> Bool {
        switch self {
        case .all: true
        case .pausanias: store.isNamedByPausanias(site)
        case .period(let period): site.belongs(to: period)
        }
    }
}

/// Timeline across the top of the map: picks one period, the places Pausanias names, or all. The
/// chips float over the map, so they are Liquid Glass like the tab bar; the chosen one is tinted.
struct TimelineBar: View {
    @Binding var era: MapEra

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        LayersMenu()
                        chip(.all, title: String(localized: "All periods", bundle: .chosen), dates: "")
                        chip(.pausanias, title: String(localized: "Mentioned by Pausanias", bundle: .chosen), dates: String(localized: "2nd century AD", bundle: .chosen))
                        ForEach(Period.allCases.filter { $0 != .museums }) { item in
                            chip(.period(item), title: String(localized: item.title.chosen), dates: String(localized: item.dates.chosen))
                                .id(MapEra.period(item))
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .task {
                // The period preselected for a screenshot stands further along than the screen reaches.
                guard ScreenshotScene.current == .middleBronze else { return }
                try? await Task.sleep(for: .seconds(1))
                proxy.scrollTo(era, anchor: .center)
            }
        }
        .sensoryFeedback(.selection, trigger: era)
    }

    private func chip(_ value: MapEra, title: String, dates: String) -> some View {
        let isOn = era == value
        return Button {
            withAnimation(Theme.spring) { era = value }
        } label: {
            VStack(spacing: 0) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                if !dates.isEmpty {
                    Text(dates)
                        .font(.caption2)
                        .monospacedDigit()
                        .opacity(0.75)
                }
            }
            .foregroundStyle(isOn ? Color(uiColor: .systemBackground) : .primary)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .glassEffect(isOn ? .regular.tint(.primary).interactive() : .regular.interactive(), in: .capsule)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Filters the sites on the map by the reader's marks.
struct LayersMenu: View {
    @AppStorage("placesFilter") private var placesFilter = "all"

    var body: some View {
        Menu {
            Picker(String(localized: "Show on the map", bundle: .chosen), selection: $placesFilter) {
                Text("All sites").tag("all")
                Text("Want to visit").tag("wanted")
                Text("Been here").tag("visited")
                Text("Not visited yet").tag("notVisited")
            }
        } label: {
            Image(systemName: "square.3.layers.3d")
                .font(.body.weight(.medium))
                .symbolEffect(.bounce, value: placesFilter)
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .accessibilityLabel(Text("Map layers"))
    }
}
