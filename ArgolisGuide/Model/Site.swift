import CoreLocation
import Foundation
import SwiftUI

/// Text stored in both app languages. Picks the language the app is running in.
struct LocalizedText: Codable, Hashable {
    let ru: String
    let en: String

    var resolved: String { AppLanguage.isRussian ? ru : en }
}

struct LocalizedList: Codable, Hashable {
    let ru: [String]
    let en: [String]

    var resolved: [String] { AppLanguage.isRussian ? ru : en }
}

enum AppLanguage {
    /// Follows the language iOS chose for this app (system or per-app setting).
    static var isRussian: Bool {
        Bundle.main.preferredLocalizations.first?.hasPrefix("ru") == true
    }
}

/// Historical periods in chronological order, plus museums as their own group.
enum Period: String, Codable, CaseIterable, Identifiable {
    case earlyBronze
    case middleBronze
    case mycenaean
    case classical
    case hellenistic
    case museums

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .earlyBronze: "Early Bronze Age"
        case .middleBronze: "Middle Bronze Age"
        case .mycenaean: "Mycenaean"
        case .classical: "Classical"
        case .hellenistic: "Hellenistic"
        case .museums: "Museums"
        }
    }
}

/// What a point on the map is; drives its symbol and label.
enum SiteKind: String, Codable {
    case citadel, city, palace, gate, graveCircle, tholos, chamberTombs, settlement
    case sanctuary, temple, theatre, stadium, agora, fortification, gallery, cistern
    case bridge, dam, pyramid, museum

    var symbol: String {
        switch self {
        case .citadel, .fortification: "shield"
        case .city: "building.2"
        case .palace: "crown"
        case .gate: "door.left.hand.open"
        case .graveCircle: "circle.circle"
        case .tholos: "circle.bottomhalf.filled"
        case .chamberTombs: "square.grid.2x2"
        case .settlement: "house"
        case .sanctuary: "flame"
        case .temple: "building.columns"
        case .theatre: "theatermasks"
        case .stadium: "figure.run"
        case .agora: "storefront"
        case .gallery: "rectangle.split.3x1"
        case .cistern: "drop.fill"
        case .bridge: "road.lanes"
        case .dam: "water.waves"
        case .pyramid: "triangle"
        case .museum: "books.vertical"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .citadel: "Citadel"
        case .city: "City"
        case .palace: "Palace"
        case .gate: "Gate"
        case .graveCircle: "Grave circle"
        case .tholos: "Tholos tomb"
        case .chamberTombs: "Chamber tombs"
        case .settlement: "Settlement"
        case .sanctuary: "Sanctuary"
        case .temple: "Temple"
        case .theatre: "Theatre"
        case .stadium: "Stadium"
        case .agora: "Agora"
        case .fortification: "Fortification"
        case .gallery: "Gallery"
        case .cistern: "Water supply"
        case .bridge: "Bridge"
        case .dam: "Dam"
        case .pyramid: "Pyramid"
        case .museum: "Museum"
        }
    }
}

struct Site: Codable, Identifiable, Hashable {
    let id: String
    /// The main site this feature belongs to, such as Mycenae for the Lion Gate.
    let parent: String?
    let kind: SiteKind
    let period: Period
    let latitude: Double
    let longitude: Double
    let greekName: String?
    let name: LocalizedText
    let dating: LocalizedText
    let summary: LocalizedText
    let description: LocalizedList
    let highlights: LocalizedList
    let unesco: Bool
    /// Secondary points; their map labels appear only when zoomed in.
    let minor: Bool
    /// Asset name when the photo is shared with another entry.
    let image: String?
    let photo: PhotoCredit?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Asset catalog name of the site photo.
    var photoAsset: String { image ?? "photo-\(id)" }
}

/// Attribution for a Wikimedia Commons photo; the licences require author, licence and a link.
struct PhotoCredit: Codable, Hashable {
    let author: String
    let license: String
    let source: URL
}

/// Loads the bundled guide data once.
@Observable
final class SiteStore {
    let sites: [Site]

    init(sites: [Site]) {
        self.sites = sites
    }

    convenience init() {
        self.init(sites: Self.loadBundled())
    }

    /// Top-level sites: everything that is not a feature of another site.
    var mainSites: [Site] {
        sites.filter { $0.parent == nil }
    }

    func site(id: Site.ID) -> Site? {
        sites.first { $0.id == id }
    }

    func features(of site: Site) -> [Site] {
        sites.filter { $0.parent == site.id }
    }

    func parent(of site: Site) -> Site? {
        site.parent.flatMap(site(id:))
    }

    func mainSites(in period: Period) -> [Site] {
        mainSites.filter { $0.period == period }
    }

    private static func loadBundled() -> [Site] {
        guard let url = Bundle.main.url(forResource: "sites", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            assertionFailure("sites.json is missing from the bundle")
            return []
        }
        do {
            return try JSONDecoder().decode([Site].self, from: data)
        } catch {
            assertionFailure("sites.json does not decode: \(error)")
            return []
        }
    }
}
