import CoreLocation
import Foundation

struct Coordinate: Codable, Hashable {
    let latitude: Double
    let longitude: Double

    var location: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// A reconstructed Mycenaean road. Only its bridges and culverts survive; the line between
/// them follows Hope Simpson & Hagel 2006 and Jansen 2002 and is drawn dashed.
struct Road: Codable, Identifiable, Hashable {
    let id: String
    let name: LocalizedText
    let points: [Coordinate]
}

/// Approximate shoreline at the head of the gulf about 1250 BC (see coast1250.json).
struct AncientCoast: Codable {
    let note: String
    let points: [Coordinate]
}
