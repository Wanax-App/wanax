import MapKit
import SwiftData
import SwiftUI

/// Two tabs: the map, and the list of sites with their pages and plans.
struct GuideView: View {
    @Binding var language: String
    /// Kept across a change of language, which rebuilds this view, so the reader stays on the Guide tab.
    @SceneStorage("tab") private var tab = ScreenshotScene.current?.tab ?? 0

    var body: some View {
        TabView(selection: $tab) {
            Tab("Map", systemImage: "map", value: 0) {
                MapTab()
            }
            Tab("Sites", systemImage: "list.bullet", value: 1) {
                SitesTab()
            }
            Tab("My places", systemImage: "bookmark", value: 4) {
                MyPlacesTab()
            }
            Tab("Museums", systemImage: "building.columns", value: 2) {
                MuseumsTab()
            }
            Tab("Guide", systemImage: "book.closed", value: 3) {
                ReferenceTab(language: $language)
            }
        }
        .font(.reading)
        .tint(.primary)
        .onAppear {
            // A screenshot launch opens its own tab, whatever tab was open last time.
            if let scene = ScreenshotScene.current { tab = scene.tab }
        }
    }
}

/// Full-screen map; a tapped site opens in a sheet that leaves the map usable.
private struct MapTab: View {
    @Environment(SiteStore.self) private var store
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var selection: Site.ID? = ScreenshotScene.current == .plan ? "mycenae" : nil
    @State private var period: Period? = ScreenshotScene.current == .middleBronze ? .middleBronze : nil

    private static let half = PresentationDetent.fraction(0.45)

    var body: some View {
        GuideMap(position: $position, selection: $selection, period: period)
            .safeAreaInset(edge: .top) { TimelineBar(period: $period) }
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
            .onAppear {
                // A site preselected for a screenshot is framed like a tapped one.
                if let site = selection.flatMap(store.site(id:)) { focus(on: site) }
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
    @Environment(SiteStore.self) private var store
    @State private var showsLegend = false
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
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
        .onAppear {
            if [.mycenae, .visiting].contains(ScreenshotScene.current), path.isEmpty, let site = store.site(id: "mycenae") {
                path.append(site)
            }
        }
    }
}

/// Search plus main sites grouped by period, with a quick-jump index down the side.
struct SiteBrowser: View {
    @Environment(SiteStore.self) private var store
    @State private var query = ""

    var body: some View {
        let found = store.search(query)
        List {
            if query.isEmpty {
                ForEach(Period.allCases) { period in
                    let sites = store.mainSites(in: period)
                    if !sites.isEmpty {
                        Section {
                            rows(for: sites)
                        } header: {
                            Text(period.title.chosen)
                                .font(.sectionTitle)
                                .foregroundStyle(.primary)
                                .textCase(nil)
                        }
                        .sectionIndexLabel(Text(period.indexLabel.chosen))
                    }
                }
                // Mycenaean Greece beyond the Argolid, region by region.
                ForEach(Region.allCases) { region in
                    let sites = store.mainSites(in: region)
                    if !sites.isEmpty {
                        Section {
                            rows(for: sites)
                        } header: {
                            VStack(alignment: .leading, spacing: 2) {
                                CaptionLabel(text: String(localized: "Mycenaean Greece", bundle: .chosen))
                                Text(region.title.chosen)
                                    .font(.sectionTitle)
                                    .foregroundStyle(.primary)
                            }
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
        .displayTitle(String(localized: "Sites", bundle: .chosen))
    }

    /// A site, then every feature of it numbered as on the plan.
    @ViewBuilder private func rows(for sites: [Site]) -> some View {
        ForEach(sites) { site in
            NavigationLink(value: site) { SiteListRow(site: site) }
            ForEach(Array(store.features(of: site).enumerated()), id: \.element.id) { index, feature in
                NavigationLink(value: feature) {
                    FeatureListRow(number: index + 1, site: feature)
                }
            }
        }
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
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(site.name.resolved)
                        .font(.display(17, relativeTo: .body))
                    PlaceStatusMark(site: site)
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
        HStack(spacing: 16) {
            SiteThumbnail(site: site)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(site.name.resolved)
                        .font(.rowTitle)
                    PlaceStatusMark(site: site)
                }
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
        .padding(.vertical, 6)
    }
}


#Preview {
    GuideView(language: .constant(AppLanguage.code))
        .environment(SiteStore())
        .environment(MyPlaces(context: MyPlaces.makeContainer().mainContext))
}

/// Timeline across the top of the map: picks one period, or all.
struct TimelineBar: View {
    @Binding var period: Period?
    /// The black capsule slides from the old period to the new one.
    @Namespace private var chips

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                LayersMenu()
                chip(nil, title: String(localized: "All periods", bundle: .chosen), dates: "")
                ForEach(Period.allCases.filter { $0 != .museums }) { item in
                    chip(item, title: String(localized: item.title.chosen), dates: String(localized: item.dates.chosen))
                }
            }
            .padding(.horizontal, 12)
        }
        .scrollIndicators(.hidden)
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: period)
    }

    private func chip(_ value: Period?, title: String, dates: String) -> some View {
        let isOn = period == value
        return Button {
            withAnimation(Theme.spring) { period = value }
        } label: {
            VStack(spacing: 1) {
                Text(title)
                    .font(.text(13, relativeTo: .footnote))
                if !dates.isEmpty {
                    Text(dates)
                        .font(.text(10, relativeTo: .caption2))
                        .opacity(0.7)
                }
            }
            .foregroundStyle(isOn ? Color(uiColor: .systemBackground) : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background {
                ZStack {
                    Capsule().fill(Color(uiColor: .systemBackground))
                    if isOn {
                        Capsule().fill(Color.primary)
                            .matchedGeometryEffect(id: "selected", in: chips)
                    }
                }
            }
            .overlay(Capsule().strokeBorder(Color.primary.opacity(isOn ? 0 : 0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Shows or hides the reconstructed lines on the map.
struct LayersMenu: View {
    @AppStorage("showRoads") private var showRoads = true
    @AppStorage("showCoast") private var showCoast = true
    @AppStorage("showPlain") private var showPlain = true
    @AppStorage("placesFilter") private var placesFilter = "all"

    var body: some View {
        Menu {
            Picker(String(localized: "Show on the map", bundle: .chosen), selection: $placesFilter) {
                Text("All sites").tag("all")
                Text("Want to visit").tag("wanted")
                Text("Been here").tag("visited")
                Text("Not visited yet").tag("notVisited")
            }
            Divider()
            Toggle(String(localized: "Argive plain", bundle: .chosen), isOn: $showPlain)
            Toggle(String(localized: "Mycenaean roads", bundle: .chosen), isOn: $showRoads)
            Toggle(String(localized: "Shoreline about 1250 BC", bundle: .chosen), isOn: $showCoast)
        } label: {
            Image(systemName: "square.3.layers.3d")
                .font(.body)
                .symbolEffect(.bounce, value: "\(showPlain)\(showRoads)\(showCoast)\(placesFilter)")
                .foregroundStyle(.primary)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color(uiColor: .systemBackground)))
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
        }
        .accessibilityLabel(Text("Map layers"))
    }
}
