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

/// Historical periods, in chronological order.
enum Period: String, Codable, CaseIterable, Identifiable {
    case earlyBronze
    case mycenaean
    case classical
    case hellenistic

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .earlyBronze: "Early Bronze Age"
        case .mycenaean: "Mycenaean"
        case .classical: "Classical"
        case .hellenistic: "Hellenistic"
        }
    }
}

struct Site: Codable, Identifiable, Hashable {
    let id: String
    let period: Period
    let latitude: Double
    let longitude: Double
    let greekName: String
    let name: LocalizedText
    let dating: LocalizedText
    let summary: LocalizedText
    let description: LocalizedList
    let highlights: LocalizedList
    let unesco: Bool
    /// Secondary sites close to a major one; their map labels appear only when zoomed in.
    let minor: Bool
    let photo: PhotoCredit?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Asset catalog name of the site photo.
    var photoAsset: String { "photo-\(id)" }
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

    func sites(in period: Period) -> [Site] {
        sites.filter { $0.period == period }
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
