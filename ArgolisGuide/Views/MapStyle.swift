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
    /// Shows only the sites of this period, or only those Pausanias names.
    var era: MapEra = .all
    /// Width of the map in points: turns degrees into points for the flight offsets and the labels.
    @State private var mapWidth: CGFloat = 400
    /// The pins on the map now: sites standing alone or heading a group, and for a moment those
    /// flying back into a group. A site folded into a group has no annotation at all, so MapKit
    /// moves a few dozen views as the camera moves, not every site in the guide.
    @State private var layout = MapLayout()
    /// Takes away the pins that have finished flying into their groups.
    @State private var cleanup: Task<Void, Never>?
    /// The part of the map on screen and the zoom the pins were laid out for, kept outside SwiftUI's
    /// state: the camera moves every frame, and only a new layout should redraw the map.
    @State private var camera = CameraRegion()
    @State private var location = LocationAccess()
    @State private var network = NetworkStatus()
    @State private var showsLocationHelp = false
    @State private var locationTaps = 0
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("showPlain") private var showPlain = true
    @AppStorage("placesFilter") private var placesFilter = "all"
    @Environment(MyPlaces.self) private var places

    /// Below this width in degrees, every feature is shown, not just the main sites.
    private let featureZoom = 0.12

    var body: some View {
        // No map selection: MapKit would pick an invisible folded pin lying under a group's head.
        // Each pin is a button and sets `selection` itself.
        Map(position: $position) {
            UserAnnotation()
            // The Argive plain: a thin white line on a dark underlay, so it reads on the grey map.
            if showPlain && !store.plainRing.isEmpty {
                MapPolyline(coordinates: store.plainRing)
                    .stroke(Color.black.opacity(0.35), lineWidth: 4)
                MapPolyline(coordinates: store.plainRing)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
            // A pin keeps its annotation while it is on the map, so it can fly out of a group as the
            // map zooms in and back into one as it zooms out.
            ForEach(layout.pins) { pin in
                Annotation(pin.site.name.resolved, coordinate: pin.site.coordinate, anchor: .center) {
                    MapPin(site: pin.site, count: pin.count, labeled: pin.labeled,
                           visited: places.visited(pin.site), pausanias: store.isNamedByPausanias(pin.site), selected: pin.site.id == selection,
                           origin: pin.from, leaving: pin.leaving, target: pin.to,
                           delay: Double(min(pin.order, 12)) * 0.018) {
                        if pin.count > 1 { zoom(into: pin.site.id) } else { selection = pin.site.id }
                    }
                    // Every new layout hands MapKit all the pins again; a pin whose values have not
                    // changed is not redrawn.
                    .equatable()
                    // MapKit reuses annotation views as pins come and go; the id keeps a pin's
                    // drawing and state with its own site, not with whichever view it lands in.
                    .id(pin.site.id)
                }
                .annotationTitles(.hidden)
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
                        .font(.body.weight(.medium))
                        .symbolEffect(.bounce, value: locationTaps)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Show my location"))
                .padding(.trailing, 12)
                .padding(.top, 4)
            }
        }
        .overlay(alignment: .bottom) {
            // Texts and photos are bundled; only the map tiles need the network.
            if !network.isOnline {
                Text("No connection. The map may not load; texts and photos work offline.")
                    .font(.detail)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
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
            Text("Allow WANAX to use your location in Settings to see where you are among the sites.")
        }
        .onChange(of: location.isAuthorized) { _, isAuthorized in
            guard isAuthorized else { return }
            withAnimation(Theme.spring) { position = .userLocation(fallback: position) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { mapWidth = max($0, 1) }
        // The zoom is followed while the camera moves, in steps of about a seventh, so groups break up
        // and form during a pinch or a flight rather than all at once when it ends. Each step is one
        // update of the map: the new scale and the new layout together.
        // Pins far off screen are not on the map at all; a pan of half a screen brings in the next ones.
        .onMapCameraChange(frequency: .continuous) { context in
            camera.region = context.region
            guard abs(context.region.span.longitudeDelta / camera.span - 1) > 0.15 || camera.movedAwayFromLayout,
                  Date.now.timeIntervalSince(camera.laidOutAt) > CameraRegion.pause else { return }
            updateLayout()
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            camera.region = context.region
            updateLayout()
        }
        .onAppear { layout = makeLayout() }
        #if DEBUG || MAP_TOUR
        .task { if MapTour.isOn { await MapTour.run($position) } }
        #endif
        .onChange(of: era) { _, _ in
            updateLayout()
            findEra()
        }
        .onChange(of: selection) { _, _ in updateLayout() }
        .onChange(of: places.revision) { _, _ in updateLayout() }
        .onChange(of: placesFilter) { _, _ in updateLayout() }
    }

    /// Swaps in a new layout only when it differs, so a small pan does not touch the pins.
    /// A pin that comes onto the map flies out of the head it was folded into; a pin that leaves it
    /// flies into the head it joins and is taken away once it has faded. The pins animate themselves.
    private func updateLayout() {
        #if DEBUG || MAP_TOUR
        LayoutClock.measure(placePins)
        #else
        placePins()
        #endif
    }

    private func placePins() {
        camera.span = camera.region.span.longitudeDelta
        var next = makeLayout()
        let now = Date.now
        let staying = Set(next.pins.map(\.id))
        let before = Dictionary(uniqueKeysWithValues: layout.pins.map { ($0.id, $0) })
        // Only flights on screen are worth drawing: a pin off screen flying in a straight line, while
        // the camera zooms, can cross the part that is on screen far from where it belongs.
        let area = camera.region
        func onScreen(_ id: Site.ID?) -> Bool {
            guard let site = id.flatMap(store.site(id:)) else { return false }
            return abs(site.latitude - area.center.latitude) < area.span.latitudeDelta * 0.7
                && abs(site.longitude - area.center.longitude) < area.span.longitudeDelta * 0.7
        }
        for index in next.pins.indices {
            let id = next.pins[index].id
            if let old = before[id], !old.leaving {
                next.pins[index].origin = old.origin
                next.pins[index].from = old.from
            } else if before[id] == nil, let head = layout.heads[id], onScreen(id), onScreen(head) {
                next.pins[index].origin = head
                next.pins[index].from = offset(from: next.pins[index].site, to: head)
                next.pins[index].order = layout.orders[id] ?? 0
            }
        }
        for old in layout.pins where !staying.contains(old.id) && onScreen(old.id) {
            if old.leaving {
                // Still fading from an earlier step; gone once its flight is over.
                guard let since = old.leftAt, now.timeIntervalSince(since) < 0.6 else { continue }
                next.pins.append(old)
            } else {
                var gone = old
                gone.leaving = true
                gone.labeled = false
                gone.target = next.heads[old.id].flatMap { onScreen($0) ? $0 : nil }
                gone.to = offset(from: old.site, to: gone.target) ?? .zero
                gone.leftAt = now
                next.pins.append(gone)
            }
        }
        // A stable order, most important first, so pins coming and going shift the others as little as possible.
        let rank = Dictionary(uniqueKeysWithValues: store.sitesByRank.enumerated().map { ($1.id, $0) })
        next.pins.sort { (rank[$0.id] ?? 0) < (rank[$1.id] ?? 0) }
        camera.laidOut = camera.region
        camera.laidOutAt = .now
        guard next != layout else { return }
        layout = next
        guard next.pins.contains(where: \.leaving) else { return }
        cleanup?.cancel()
        cleanup = Task {
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            layout.pins.removeAll(where: \.leaving)
        }
    }

    /// The offset from a site's own place to a head's place on screen, in points.
    private func offset(from site: Site, to headID: Site.ID?) -> CGSize? {
        guard let head = headID.flatMap(store.site(id:)) else { return nil }
        let perDegree = Double(mapWidth) / camera.span
        let dx = (head.longitude - site.longitude) * perDegree
        let dy = -(head.latitude - site.latitude) / cos(site.latitude * .pi / 180) * perDegree
        return CGSize(width: dx, height: dy)
    }

    /// Markers closer on screen than this share of the map width merge into one numbered circle.
    private let clusterShare = 0.13
    /// Closer than this, every marker stands alone: features of one site can lie metres apart.
    private let clusterZoom = 0.03
    /// Centres this close in points put a pin and the larger, selected one edge over edge.
    private let touchingPins = 34.0

    /// Greedy grouping in screen space: the most important sites claim their neighbours first, so a
    /// group is named after its main site, and the selected site always stands alone. The other sites
    /// of a group, and features too small to show at this zoom, fold into the pin that stands for them:
    /// they get no pin, only a note of their head, to fly out of it later.
    private func makeLayout() -> MapLayout {
        // Sorted by importance once at launch (SiteStore.sitesByRank), so only filtering runs here.
        let candidates = store.sitesByRank.filter(passesFilters)
        let shown = candidates.filter(showsAtThisZoom)
        var groups: [SiteCluster] = []
        if camera.span < clusterZoom {
            groups = shown.map { SiteCluster(lead: $0) }
        } else {
            let radius = camera.span * clusterShare
            for site in shown {
                if site.id != selection,
                   let index = groups.firstIndex(where: { $0.lead.id != selection && $0.lead.screenDistance(to: site) < radius }) {
                    groups[index].members.append(site)
                } else {
                    groups.append(SiteCluster(lead: site))
                }
            }
        }

        let perDegree = Double(mapWidth) / camera.span
        func point(_ site: Site) -> CGPoint {
            let latitude = site.latitude * .pi / 180
            return CGPoint(x: site.longitude * perDegree, y: -log(tan(.pi / 4 + latitude / 2)) * 180 / .pi * perDegree)
        }

        // MapKit draws pins in an order of its own, so the selected one could lie under its neighbours.
        // Those that would touch it wait inside it, uncounted, until it is let go or the map zooms in.
        var covered: [SiteCluster] = []
        if let chosen = groups.first(where: { $0.lead.id == selection })?.lead {
            let place = point(chosen)
            func touches(_ group: SiteCluster) -> Bool {
                let other = point(group.lead)
                return group.lead.id != chosen.id && hypot(other.x - place.x, other.y - place.y) < touchingPins
            }
            covered = groups.filter(touches)
            groups.removeAll(where: touches)
        }

        var counts: [Site.ID: Int] = [:]
        var heads: [Site.ID: Site.ID] = [:]
        var order: [Site.ID: Int] = [:]
        for group in groups {
            counts[group.lead.id] = group.members.count
            for (index, member) in group.members.dropFirst().enumerated() {
                heads[member.id] = group.lead.id
                order[member.id] = index
            }
        }
        if let selection {
            for (index, member) in covered.flatMap(\.members).enumerated() {
                heads[member.id] = selection
                order[member.id] = index
            }
        }
        // Features hidden at this zoom wait inside the pin of their site, and fly out of it on zooming in.
        let shownIDs = Set(shown.map(\.id))
        var waiting: [Site.ID: Int] = [:]
        for site in candidates where !shownIDs.contains(site.id) {
            guard let parent = site.parent, let head = heads[parent] ?? (counts[parent] != nil ? parent : nil) else { continue }
            heads[site.id] = head
            order[site.id] = waiting[head, default: 0]
            waiting[head, default: 0] += 1
        }

        // Names go to the most important pins first (the selected one before all); a name that would
        // run into a name already placed, or into another pin, is left out.
        func labelWidth(_ site: Site) -> Double { Double(site.name.resolved.count) * 6.8 + 4 }
        let leaders = groups.map(\.lead)
        let leaderPoints = leaders.map(point)
        var placed: [(center: CGPoint, width: Double)] = []
        var namedIDs = Set<Site.ID>()
        for (index, lead) in leaders.enumerated().sorted(by: { ($0.element.id == selection ? 0 : 1, $0.offset) < ($1.element.id == selection ? 0 : 1, $1.offset) }) {
            let pin = leaderPoints[index]
            let width = labelWidth(lead)
            let center = CGPoint(x: pin.x, y: pin.y + 26)
            let clearOfNames = placed.allSatisfy { abs($0.center.x - center.x) > ($0.width + width) / 2 + 4 || abs($0.center.y - center.y) > 16 }
            let clearOfPins = leaderPoints.enumerated().allSatisfy { other, spot in
                other == index || abs(spot.x - center.x) > width / 2 + 15 || abs(spot.y - center.y) > 23
            }
            if (clearOfNames && clearOfPins) || lead.id == selection {
                placed.append((center, width))
                namedIDs.insert(lead.id)
            }
        }

        // Groups are formed over the whole map, so a head does not change as the map pans; only the
        // pins on screen and a quarter of a screen around it are put on the map. Every pin on the map
        // costs MapKit a view to update at each new layout, seen or not.
        let area = camera.region
        let pins = groups.filter { group in
            abs(group.lead.latitude - area.center.latitude) < area.span.latitudeDelta * CameraRegion.reach
                && abs(group.lead.longitude - area.center.longitude) < area.span.longitudeDelta * CameraRegion.reach
        }.map { group in
            PinPlacement(site: group.lead, count: group.members.count, labeled: namedIDs.contains(group.lead.id))
        }
        var members: [Site.ID: [Site.ID]] = [:]
        for group in groups where group.members.count > 1 { members[group.lead.id] = group.members.map(\.id) }
        return MapLayout(pins: pins, heads: heads, orders: order, groups: members)
    }

    /// Frames a group's sites, which then fly apart to their own places.
    private func zoom(into lead: Site.ID) {
        guard let members = layout.groups[lead]?.compactMap(store.site(id:)) else { return }
        var region = MKCoordinateRegion.fitting(members)
        // Zoom in at least far enough for the group to break up.
        region.span.longitudeDelta = min(region.span.longitudeDelta, camera.span / 3)
        region.span.latitudeDelta = min(region.span.latitudeDelta, camera.span / 3)
        withAnimation(Theme.spring) { position = .region(region) }
    }

    /// The Minoan and Cycladic places lie far from the Argolid, where the map starts. A period with
    /// nothing on screen takes the map to its own places, leaving out those it only touches.
    private func findEra() {
        guard era != .all else { return }
        let shown = store.sites.filter(passesFilters)
        let area = camera.region
        let isOnScreen = shown.contains {
            abs($0.latitude - area.center.latitude) < area.span.latitudeDelta / 2
                && abs($0.longitude - area.center.longitude) < area.span.longitudeDelta / 2
        }
        guard !shown.isEmpty, !isOnScreen else { return }
        var places = shown
        if case .period(let period) = era {
            let own = shown.filter { $0.period == period }
            if !own.isEmpty { places = own }
        }
        withAnimation(Theme.spring) { position = .region(.fitting(places)) }
    }

    /// The reader's filters: marks, and the period or Pausanias.
    private func passesFilters(_ site: Site) -> Bool {
        places.passes(placesFilter, site) && era.shows(site, in: store)
    }

    /// Features of a site show once the map is close enough; one picked by period or for Pausanias,
    /// or marked where its site is not, shows at every zoom.
    private func showsAtThisZoom(_ site: Site) -> Bool {
        guard let parent = store.parent(of: site), camera.span >= featureZoom else { return true }
        let standsForSite = ["wanted", "visited"].contains(placesFilter) && !passesFilters(parent)
        return standsForSite || site.id == selection || era != .all
    }
}

/// The region on screen. A plain reference, so writing it on every camera frame redraws nothing.
final class CameraRegion {
    var region = MKCoordinateRegion.argolid
    /// The region the pins were last laid out for, and its width in degrees of longitude.
    var laidOut = MKCoordinateRegion.argolid
    var span = MKCoordinateRegion.argolid.span.longitudeDelta
    /// When the pins were last laid out.
    var laidOutAt = Date.distantPast

    /// How far from the centre pins are put on the map, in spans: the screen reaches 0.5.
    static let reach = 0.75
    /// At most about three layouts a second while the camera moves. Every new pin is a new view
    /// for MapKit to build, and on a fast zoom most pins of the steps in between were built only to
    /// be taken away a moment later; on the phone that was most of the stutter.
    static let pause: TimeInterval = 0.3

    /// The map has panned a quarter of a screen since the last layout, so pins at the edge may be missing.
    var movedAwayFromLayout: Bool {
        abs(region.center.latitude - laidOut.center.latitude) > region.span.latitudeDelta * (Self.reach - 0.5)
            || abs(region.center.longitude - laidOut.center.longitude) > region.span.longitudeDelta * (Self.reach - 0.5)
    }
}

/// The pins on the map at the current zoom, and where each folded site waits.
struct MapLayout: Equatable {
    var pins: [PinPlacement] = []
    /// A site folded into a group, by the id of the group's head.
    var heads: [Site.ID: Site.ID] = [:]
    /// Its place among the sites folded into the same head, to stagger their flight out.
    var orders: [Site.ID: Int] = [:]
    /// The sites of each group, by the id of its head.
    var groups: [Site.ID: [Site.ID]] = [:]
}

/// One pin: a site on its own or heading a group of `count`, or for a moment one flying into a group.
struct PinPlacement: Identifiable, Equatable {
    let site: Site
    var count = 1
    var labeled = false
    var order = 0
    /// The head it has just flown out of, when it was folded before.
    var origin: Site.ID?
    /// Flying into `target` (or fading where it stands) before it is taken off the map.
    var leaving = false
    var target: Site.ID?
    var leftAt: Date?
    /// The same two places as offsets on screen, in points, measured when the flight began.
    var from: CGSize?
    var to: CGSize = .zero

    var id: Site.ID { site.id }

    /// Sites compare by id: their texts never change while the map is open.
    static func == (a: PinPlacement, b: PinPlacement) -> Bool {
        a.site.id == b.site.id && a.count == b.count && a.labeled == b.labeled && a.order == b.order
            && a.origin == b.origin && a.leaving == b.leaving && a.target == b.target
            && a.from == b.from && a.to == b.to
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
    /// ancient sites before churches and fortresses, and those before museums.
    var rank: Int {
        let age = switch period {
        case .museums: 3
        case .byzantine, .venetian: 2
        default: 0
        }
        return (parent == nil ? 0 : 8) + (minor ? 4 : 0) + age + (unesco ? 0 : 1)
    }

    /// Distance as it appears on a Mercator map, in degrees of longitude.
    func screenDistance(to other: Site) -> Double {
        let dLon = longitude - other.longitude
        let dLat = (latitude - other.latitude) / cos(latitude * .pi / 180)
        return (dLon * dLon + dLat * dLat).squareRoot()
    }
}

/// One pin on the map. The head of a group shows how many sites it stands for. A pin that comes
/// out of a group starts on the group's head and flies to its own place, as the map zooms in; one
/// that joins a group flies onto its head and fades, as the map zooms out, and is then taken away.
struct MapPin: View, Equatable {
    let site: Site
    /// Sites this pin stands for; more than one makes it a group's head.
    let count: Int
    let labeled: Bool
    let visited: Bool
    let pausanias: Bool
    let selected: Bool
    /// Offset of the head it flies out of; nil for a pin that simply appears.
    let origin: CGSize?
    /// Flying into its group, to `target`, before it is taken off the map.
    let leaving: Bool
    let target: CGSize
    /// Pins leave a group one after another, so the group bursts rather than jumps.
    let delay: Double
    let action: () -> Void
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 30
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isGroup: Bool { count > 1 }
    /// A visited place standing alone is drawn in negative: white disc, black sign.
    private var negative: Bool { visited && !isGroup }
    private var discSize: CGFloat { isGroup ? size + 4 : size }
    private var hitSize: CGFloat { max(discSize, 44) }
    private var hidden: Bool { leaving || !landed }

    /// Everything that animates, under one animation: a modifier per value cost every pin a little
    /// at every layout.
    private struct Motion: Equatable {
        let leaving: Bool, count: Int, selected: Bool, labeled: Bool
    }

    var body: some View {
        // The pin is drawn at full size; the outer frame is what MapKit sizes the annotation's view to
        // and lets take touches, so a leaving pin shrinks to a point and cannot catch the taps meant
        // for the head under it. The drawing may spill outside the frame.
        disc
            .frame(width: hitSize, height: hitSize)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                // Shown or hidden by opacity, never inserted or removed, so no fading copy is left behind.
                name.opacity(labeled ? 1 : 0)
            }
            .scaleEffect(hidden ? (origin == nil && !leaving ? 0.6 : 0.3) : (selected ? 1.25 : 1))
            .opacity(hidden ? 0 : 1)
            .offset(reduceMotion ? .zero : (leaving ? target : (landed ? .zero : origin ?? .zero)))
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 0.9),
                       value: Motion(leaving: leaving, count: count, selected: selected, labeled: labeled))
            // A tap, not a button: MapKit builds a view for every pin, and a button is a heavier one.
            .onTapGesture(perform: action)
            .allowsHitTesting(!leaving)
            .frame(width: leaving ? 1 : hitSize, height: leaving ? 1 : hitSize)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityValue(pausanias && !isGroup ? Text("Mentioned by Pausanias") : Text(verbatim: ""))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
            .accessibilityHidden(leaving)
            .onAppear {
                guard !landed else { return }
                if reduceMotion { landed = true; return }
                let flight: Animation = origin == nil ? Theme.spring : .spring(response: 0.5, dampingFraction: 0.7).delay(delay)
                withAnimation(flight) { landed = true }
            }
    }

    private var disc: some View {
        ZStack {
            Circle().fill(negative ? Color(uiColor: .systemBackground) : Color.primary)
            Circle().strokeBorder(negative ? Color.primary : Color(uiColor: .systemBackground), lineWidth: negative ? 2 : 1.5)
            if isGroup {
                Text(verbatim: "\(count)")
                    .font(.system(.footnote, weight: .bold))
                    .fontDesign(.default)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(count)))
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .transition(.scale.combined(with: .opacity))
            } else {
                SignGlyph(sign: site.kind.sign, size: discSize * 0.5)
                    .foregroundStyle(negative ? Color.primary : Color(uiColor: .systemBackground))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: discSize, height: discSize)
        .overlay(alignment: .topLeading) {
            // On the side the tick of a visited place leaves free.
            if pausanias && !isGroup {
                Text(verbatim: "Π")
                    .font(.system(size: 9, weight: .bold, design: .serif))
                    .foregroundStyle(Color.primary)
                    .frame(width: 14, height: 14)
                    .background(Circle().fill(Color(uiColor: .systemBackground)))
                    .overlay(Circle().strokeBorder(Color.primary, lineWidth: 1))
                    .offset(x: -5, y: -4)
            }
        }
        .overlay(alignment: .topTrailing) {
            if negative {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.primary, Color(uiColor: .systemBackground))
                    .offset(x: 4, y: -4)
            }
        }
    }

    /// The name, in the system face like the labels of Apple Maps, hangs below the disc without
    /// changing its frame, so the disc stays centred on the point.
    private var name: some View {
        Text(site.name.resolved)
            .font(.system(.caption, weight: .semibold))
            .fontDesign(.default)
            .foregroundStyle(.primary)
            .shadow(color: Color(uiColor: .systemBackground), radius: 1)
            .shadow(color: Color(uiColor: .systemBackground), radius: 1)
            .fixedSize()
            .alignmentGuide(.bottom) { [drop = (hitSize - discSize) / 2 - 2] in $0[.top] + drop }
            .allowsHitTesting(false)
    }

    /// The tap action is left out: it only reads the map's current state.
    static func == (a: MapPin, b: MapPin) -> Bool {
        a.site.id == b.site.id && a.count == b.count && a.labeled == b.labeled && a.visited == b.visited
            && a.selected == b.selected && a.origin == b.origin && a.leaving == b.leaving && a.target == b.target
            && a.delay == b.delay
    }

    private var accessibilityText: Text {
        if isGroup {
            Text("\(site.name.resolved) and \(count - 1) more sites")
        } else if visited {
            Text("\(site.name.resolved), been here")
        } else {
            Text(verbatim: site.name.resolved)
        }
    }
}
