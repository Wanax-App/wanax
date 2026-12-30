import CoreLocation
import Foundation

struct Coordinate: Codable, Hashable {
    let latitude: Double
    let longitude: Double

    var location: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// An outline drawn on the map: the edge of the Argive plain (see plain.json).
struct MapOutline: Codable {
    let note: String
    let points: [Coordinate]
}
