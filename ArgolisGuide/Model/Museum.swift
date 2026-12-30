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
    /// Cultures it belongs to; a Cretan work under Mycenaean rule has two. Empty for other ages.
    let eras: [ExhibitEra]
    let kind: ExhibitKind
    let name: LocalizedText
    let dating: LocalizedText
    let material: LocalizedText
    let summary: LocalizedText
    let description: LocalizedList
    let photos: [SitePhotoInfo]
    let bibliography: [String]
}

/// Bronze Age cultures the museums tab can be narrowed to. Neolithic, Geometric and Roman pieces have none.
enum ExhibitEra: String, Codable, CaseIterable, Identifiable {
    case mycenaean, minoan, cycladic

    var id: Self { self }

    /// Short, to fit four in a row; the strings catalogue drops “finds” in English.
    var title: LocalizedStringResource {
        switch self {
        case .mycenaean: "Mycenaean finds"
        case .minoan: "Minoan finds"
        case .cycladic: "Cycladic finds"
        }
    }
}

enum ExhibitKind: String, Codable, CaseIterable, Identifiable {
    case gold, fresco, figurine, pottery, stone, arms, seal, writing

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .gold: "Gold, silver and jewellery"
        case .fresco: "Frescoes and painting"
        case .figurine: "Figurines and sculpture"
        case .pottery: "Pottery and clay"
        case .stone: "Stone and ivory carving"
        case .arms: "Arms and armour"
        case .seal: "Seals"
        case .writing: "Writing"
        }
    }
}
