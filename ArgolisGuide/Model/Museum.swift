import Foundation

/// A museum with a curated selection of its exhibits.
struct Museum: Codable, Identifiable, Hashable {
    let id: String
    /// The museum's point on the map, for location and directions.
    let siteId: Site.ID
    let name: LocalizedText
    let city: LocalizedText
    let summary: LocalizedText
    let description: LocalizedList
    let photos: [SitePhotoInfo]
    let bibliography: [String]
    let exhibits: [Exhibit]
}

struct Exhibit: Codable, Identifiable, Hashable {
    let id: String
    /// The site or feature where it was found, when that place is on the map.
    let foundAt: Site.ID?
    /// Find spot in words, for places that are not on the map.
    let findSpot: LocalizedText?
    let name: LocalizedText
    let dating: LocalizedText
    let material: LocalizedText
    let summary: LocalizedText
    let description: LocalizedList
    let photos: [SitePhotoInfo]
    let bibliography: [String]
}
