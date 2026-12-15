import MapKit
import SwiftUI

extension MKCoordinateRegion {
    /// The Argive plain from Mycenae to the gulf; Epidaurus is a pan to the east.
    static let argolid = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.63, longitude: 22.80),
        span: MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.5)
    )

    /// Smallest region that shows every site, with some margin.
    static func fitting(_ sites: [Site], minimumSpan: Double = 0.006) -> MKCoordinateRegion {
        let lats = sites.map(\.latitude), lons = sites.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(), let minLon = lons.min(), let maxLon = lons.max() else {
            return .argolid
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.5, minimumSpan),
                                   longitudeDelta: max((maxLon - minLon) * 1.5, minimumSpan))
        )
    }
}

extension View {
    /// Apple Maps has no black-and-white style, so the standard map is desaturated and its
    /// contrast raised a little so roads, coast and relief read clearly.
    func monochromeMap() -> some View {
        mapStyle(.standard(elevation: .realistic, emphasis: .automatic, pointsOfInterest: .excludingAll, showsTraffic: false))
            .grayscale(1)
            .contrast(1.15)
    }
}

/// The guide map with native markers. Features of a site appear once the map is zoomed in.
struct GuideMap: View {
    @Environment(SiteStore.self) private var store
    @Binding var position: MapCameraPosition
    @Binding var selection: Site.ID?
    /// Shows only this period's sites when set.
    var period: Period?
    @State private var longitudeSpan = MKCoordinateRegion.argolid.span.longitudeDelta
    /// Recomputed only when zoom, period or selection change, not on every render of the map.
    @State private var clusters: [SiteCluster] = []
    @State private var location = LocationAccess()
    @State private var network = NetworkStatus()
    @State private var showsLocationHelp = false
    @State private var locationTaps = 0
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("showRoads") private var showRoads = true
    @AppStorage("showCoast") private var showCoast = true
    @AppStorage("showPlain") private var showPlain = true
    @AppStorage("placesFilter") private var placesFilter = "all"
    @Environment(MyPlaces.self) private var places

    /// Below this width in degrees, every feature is shown, not just the main sites.
    private let featureZoom = 0.12

    var body: some View {
        Map(position: $position, selection: $selection) {
            UserAnnotation()
            // The Argive plain: a thin white line on a dark underlay, so it reads on the grey map.
            if showPlain && !store.plainRing.isEmpty {
                MapPolyline(coordinates: store.plainRing)
                    .stroke(Color.black.opacity(0.35), lineWidth: 4)
                MapPolyline(coordinates: store.plainRing)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
            // Shoreline of about 1250 BC: dotted, a reconstruction.
            if showCoast && !store.coastLine.isEmpty {
                MapPolyline(coordinates: store.coastLine)
                    .stroke(Color.primary.opacity(0.55), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.5, 6]))
            }
            // Mycenaean roads: dashed, because only bridges and culverts survive; those are markers.
            ForEach(showRoads ? store.roadLines : [], id: \.id) { road in
                MapPolyline(coordinates: road.points)
                    .stroke(Color.primary.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [7, 6]))
            }
            ForEach(clusters) { cluster in
                if cluster.members.count == 1 && places.visited(cluster.lead) {
                    // A place the reader has been to is drawn in negative: white disc, black sign.
                    Annotation(cluster.lead.name.resolved, coordinate: cluster.lead.coordinate) {
                        Button { selection = cluster.lead.id } label: { VisitedMarker(kind: cluster.lead.kind) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("\(cluster.lead.name.resolved), been here"))
                    }
                } else if cluster.members.count == 1 {
                    Marker(cluster.lead.name.resolved, monogram: Text(cluster.lead.kind.sign.glyph), coordinate: cluster.lead.coordinate)
                        .tint(Color.primary)
                        .tag(cluster.lead.id)
                } else {
                    Annotation(cluster.lead.name.resolved, coordinate: cluster.lead.coordinate, anchor: .center) {
                        Button { zoom(into: cluster) } label: {
                            ClusterBadge(count: cluster.members.count, title: cluster.lead.name.resolved)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("\(cluster.lead.name.resolved) and \(cluster.members.count - 1) more sites"))
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .monochromeMap()
        .mapControls {
            if location.isAuthorized {
                MapUserLocationButton()
            }
            MapCompass()
            MapScaleView()
            // No pitch toggle: it sat under the location button; two fingers still tilt the map.
        }
        .overlay(alignment: .topTrailing) {
            // The system button cannot ask for permission, so it stands in until access is granted.
            if !location.isAuthorized {
                Button {
                    locationTaps += 1
                    if location.isDenied { showsLocationHelp = true } else { location.request() }
                } label: {
                    Image(systemName: "location")
                        .font(.title3)
                        .symbolEffect(.bounce, value: locationTaps)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .background(Circle().fill(Color(uiColor: .systemBackground)))
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
                .accessibilityLabel(Text("Show my location"))
                .padding(.trailing, 10)
            }
        }
        .overlay(alignment: .bottom) {
            // Texts and photos are bundled; only the map tiles need the network.
            if !network.isOnline {
                Text("No connection. The map may not load; texts and photos work offline.")
                    .font(.detail)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color(uiColor: .systemBackground)))
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 36)
                    .transition(.opacity)
            }
        }
        .alert(String(localized: "Location is off", bundle: .chosen), isPresented: $showsLocationHelp) {
            Button(String(localized: "Open Settings", bundle: .chosen)) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button(String(localized: "Cancel", bundle: .chosen), role: .cancel) {}
        } message: {
            Text("Allow Wanax to use your location in Settings to see where you are among the sites.")
        }
        .onChange(of: location.isAuthorized) { _, isAuthorized in
            guard isAuthorized else { return }
            withAnimation(Theme.spring) { position = .userLocation(fallback: position) }
        }
        .onMapCameraChange { context in
            longitudeSpan = context.region.span.longitudeDelta
        }
        // Moves made in code (a tapped site, a tapped cluster) are not reported above.
        .onChange(of: position) { _, newPosition in
            if let region = newPosition.region { longitudeSpan = region.span.longitudeDelta }
        }
        .onAppear { clusters = makeClusters() }
        .onChange(of: longitudeSpan) { _, _ in updateClusters() }
        .onChange(of: period) { _, _ in updateClusters() }
        .onChange(of: selection) { _, _ in updateClusters() }
        .onChange(of: places.revision) { _, _ in updateClusters() }
        .onChange(of: placesFilter) { _, _ in updateClusters() }
    }

    /// Swaps in new clusters only when they differ, so a small pan does not redraw every marker.
    private func updateClusters() {
        let next = makeClusters()
        guard next != clusters else { return }
        withAnimation(reduceMotion ? nil : Theme.spring) { clusters = next }
    }

    /// Markers closer on screen than this share of the map width merge into one numbered circle.
    private let clusterShare = 0.13
    /// Closer than this, every marker stands alone: features of one site can lie metres apart.
    private let clusterZoom = 0.03

    /// Greedy clustering in screen space: the most important sites claim their neighbours first,
    /// so a cluster is named after its main site. The selected site always stands alone.
    private func makeClusters() -> [SiteCluster] {
        // Sorted by importance once at launch (SiteStore.sitesByRank), so only filtering runs here.
        let sites = store.sitesByRank.filter(isVisible)
        guard longitudeSpan >= clusterZoom else { return sites.map { SiteCluster(lead: $0) } }
        let radius = longitudeSpan * clusterShare
        var result: [SiteCluster] = []
        for site in sites {
            if site.id != selection,
               let index = result.firstIndex(where: { $0.lead.id != selection && $0.lead.screenDistance(to: site) < radius }) {
                result[index].members.append(site)
            } else {
                result.append(SiteCluster(lead: site))
            }
        }
        return result
    }

    /// Frames the cluster's sites, which then separate into their own markers.
    private func zoom(into cluster: SiteCluster) {
        var region = MKCoordinateRegion.fitting(cluster.members)
        // Zoom in at least far enough for the cluster to break up.
        region.span.longitudeDelta = min(region.span.longitudeDelta, longitudeSpan / 3)
        region.span.latitudeDelta = min(region.span.latitudeDelta, longitudeSpan / 3)
        withAnimation(Theme.spring) { position = .region(region) }
    }

    private func isVisible(_ site: Site) -> Bool {
        let marked: Bool
        switch placesFilter {
        case "wanted": marked = places.wants(site)
        case "visited": marked = places.visited(site)
        case "notVisited": marked = !places.visited(site)
        default: marked = true
        }
        // A marked feature shows even when its site's other features are hidden at this zoom.
        return marked && (period.map(site.belongs(to:)) ?? true)
            && (site.parent == nil || longitudeSpan < featureZoom || site.id == selection || period != nil)
    }
}

/// Sites drawn as one marker at the current zoom.
struct SiteCluster: Identifiable, Equatable {
    let lead: Site
    var members: [Site]

    init(lead: Site) {
        self.lead = lead
        members = [lead]
    }

    var id: Site.ID { lead.id }

    static func == (a: SiteCluster, b: SiteCluster) -> Bool {
        a.lead.id == b.lead.id && a.members.map(\.id) == b.members.map(\.id)
    }
}

extension Site {
    /// Which site names a cluster: main sites before features and minor points, UNESCO sites first,
    /// ancient sites before churches and museums.
    var rank: Int {
        (parent == nil ? 0 : 8) + (minor ? 4 : 0) + ([.byzantine, .museums].contains(period) ? 2 : 0) + (unesco ? 0 : 1)
    }

    /// Distance as it appears on a Mercator map, in degrees of longitude.
    func screenDistance(to other: Site) -> Double {
        let dLon = longitude - other.longitude
        let dLat = (latitude - other.latitude) / cos(latitude * .pi / 180)
        return (dLon * dLon + dLat * dLat).squareRoot()
    }
}

/// A black disc with the number of sites it stands for, named after the main one like a map label.
struct ClusterBadge: View {
    let count: Int
    let title: String
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 34
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The name hangs below the disc without changing its frame, so the disc stays centred on the point.
        disc
            .scaleEffect(appeared || reduceMotion ? 1 : 0.6)
            .opacity(appeared || reduceMotion ? 1 : 0)
            .onAppear { withAnimation(Theme.spring) { appeared = true } }
            .overlay(alignment: .bottom) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .shadow(color: Color(uiColor: .systemBackground), radius: 1)
                .shadow(color: Color(uiColor: .systemBackground), radius: 1)
                .fixedSize()
                .alignmentGuide(.bottom) { $0[.top] + (max(size, 44) - size) / 2 - 2 }
        }
    }

    private var disc: some View {
        Text("\(count)")
            .contentTransition(.numericText(value: Double(count)))
            .font(.display(15, semibold: true, relativeTo: .footnote))
            .monospacedDigit()
            .foregroundStyle(Color(uiColor: .systemBackground))
            .frame(width: size, height: size)
            .background(Circle().fill(Color.primary))
            .overlay(Circle().strokeBorder(Color(uiColor: .systemBackground), lineWidth: 2))
            .frame(width: max(size, 44), height: max(size, 44))
            .contentShape(Rectangle())
    }
}

/// A visited place on the map: the usual marker in negative, white with a black sign.
struct VisitedMarker: View {
    let kind: SiteKind

    var body: some View {
        Text(kind.sign.glyph)
            .font(.system(size: 15))
            .foregroundStyle(Color.primary)
            .frame(width: 30, height: 30)
            .background(Circle().fill(Color(uiColor: .systemBackground)))
            .overlay(Circle().strokeBorder(Color.primary, lineWidth: 2))
            .overlay(alignment: .topTrailing) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.primary, Color(uiColor: .systemBackground))
                    .offset(x: 4, y: -4)
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}
