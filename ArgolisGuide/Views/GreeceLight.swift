import MapKit
import SwiftUI

/// The light on Greece: the map outside it is darkened, since the guide covers Greece alone. The edge
/// is no line but a fade over 75 km: the world is shaded several times, each time leaving out a wider
/// ring around the country (greece.json, made by scripts/greece_light.py).
struct GreeceLight: MapContent {
    private struct Rings: Decodable {
        /// For each step of the fade, rings of latitude and longitude.
        let steps: [[[[Double]]]]
    }

    /// What the fade leaves of the light at its far side.
    private static let dusk = 0.6
    /// Black of each step, so that all of them together come to the dusk.
    private static let shade = 1 - pow(dusk, 1 / Double(max(shades.count, 1)))

    /// The whole world with a hole for each ring, built once.
    private static let shades: [MKPolygon] = {
        let rings: Rings? = SiteStore.loadOne("greece")
        let world = MKMapRect.world
        let corners = [MKMapPoint(x: world.minX, y: world.minY), MKMapPoint(x: world.maxX, y: world.minY),
                       MKMapPoint(x: world.maxX, y: world.maxY), MKMapPoint(x: world.minX, y: world.maxY)]
        return (rings?.steps ?? []).map { step in
            let holes = step.map { ring in
                let points = ring.map { MKMapPoint(CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1])) }
                return MKPolygon(points: points, count: points.count)
            }
            return MKPolygon(points: corners, count: corners.count, interiorPolygons: holes)
        }
    }()

    var body: some MapContent {
        ForEach(Self.shades.indices, id: \.self) { index in
            MapPolygon(Self.shades[index])
                .foregroundStyle(.black.opacity(Self.shade))
                // Over the names too, so those of other countries fade with them.
                .mapOverlayLevel(level: .aboveLabels)
        }
    }
}
