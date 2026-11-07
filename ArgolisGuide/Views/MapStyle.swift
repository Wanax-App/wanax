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
    @State private var location = LocationAccess()
    @AppStorage("showRoads") private var showRoads = true
    @AppStorage("showCoast") private var showCoast = true
    @AppStorage("showPlain") private var showPlain = true

    /// Below this width in degrees, every feature is shown, not just the main sites.
    private let featureZoom = 0.12

    var body: some View {
        Map(position: $position, selection: $selection) {
            UserAnnotation()
            // The Argive plain: a thin white line on a dark underlay, so it reads on the grey map.
            if showPlain && !store.plain.isEmpty {
                let ring = store.plain.map(\.location) + [store.plain[0].location]
                MapPolyline(coordinates: ring)
                    .stroke(Color.black.opacity(0.35), lineWidth: 4)
                MapPolyline(coordinates: ring)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
            // Shoreline of about 1250 BC: dotted, a reconstruction.
            if showCoast && !store.coast.isEmpty {
                MapPolyline(coordinates: store.coast.map(\.location))
                    .stroke(Color.primary.opacity(0.55), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.5, 6]))
            }
            // Mycenaean roads: dashed, because only bridges and culverts survive; those are markers.
            ForEach(showRoads ? store.roads : []) { road in
                MapPolyline(coordinates: road.points.map(\.location))
                    .stroke(Color.primary.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [7, 6]))
            }
            ForEach(visibleSites) { site in
                Marker(site.name.resolved, monogram: Text(site.kind.sign.glyph), coordinate: site.coordinate)
                    .tint(Color.primary)
                    .tag(site.id)
            }
        }
        .monochromeMap()
        .mapControls {
            if location.isAuthorized {
                MapUserLocationButton()
            }
            MapCompass()
            MapScaleView()
            MapPitchToggle()
        }
        .overlay(alignment: .topTrailing) {
            // The system button cannot ask for permission, so it stands in until access is granted.
            if !location.isAuthorized {
                Button(action: location.request) {
                    Image(systemName: "location")
                        .font(.title3)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)
                .background(Circle().fill(Color(uiColor: .systemBackground)))
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
                .accessibilityLabel(Text("Show my location"))
                .padding(.trailing, 10)
            }
        }
        .onChange(of: location.isAuthorized) { _, isAuthorized in
            guard isAuthorized else { return }
            withAnimation(Theme.spring) { position = .userLocation(fallback: position) }
        }
        .onMapCameraChange { context in
            longitudeSpan = context.region.span.longitudeDelta
        }
    }

    private var visibleSites: [Site] {
        store.sites.filter { site in
            (period.map(site.belongs(to:)) ?? true)
                && (site.parent == nil || longitudeSpan < featureZoom || site.id == selection || period != nil)
        }
    }
}
