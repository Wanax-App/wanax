import CoreLocation
import Foundation
import SwiftUI

/// Text stored in every language of the app. Picks the one the app is running in.
nonisolated struct Localized<Value: Codable & Hashable & Sendable>: Codable, Hashable, Sendable {
    let en: Value
    let uk: Value
    let el: Value

    var resolved: Value {
        switch AppLanguage.code {
        case "uk": uk
        case "el": el
        default: en
        }
    }
}

typealias LocalizedText = Localized<String>
typealias LocalizedList = Localized<[String]>

enum AppLanguage {
    /// The languages of the guide, each under its own name. English is the original of the texts.
    nonisolated static let all = [(code: "en", name: "English"), (code: "uk", name: "Українська"), (code: "el", name: "Ελληνικά")]

    /// The language the guide is shown in. It starts from the language iOS chose for the app and
    /// changes in place when the reader switches it in the Guide tab.
    nonisolated(unsafe) static private(set) var code: String = {
        let chosen = Bundle.main.preferredLocalizations.first ?? "en"
        return all.first { chosen.hasPrefix($0.code) }?.code ?? "en"
    }()

    nonisolated static var isGreek: Bool { code == "el" }

    /// The compiled strings for the chosen language, which every interface string is read from.
    nonisolated(unsafe) static private(set) var bundle: Bundle? = strings(for: code)

    /// Switches the language at once; iOS also keeps the choice for the next launch.
    static func use(_ newCode: String) {
        code = newCode
        bundle = strings(for: newCode)
        UserDefaults.standard.set([newCode], forKey: "AppleLanguages")
    }

    /// Makes `Bundle.main` answer string lookups from the chosen language's strings, so SwiftUI
    /// text follows the reader's choice without a restart. Call once at launch.
    static func takeOverStringLookups() {
        object_setClass(Bundle.main, LanguageBundle.self)
    }

    nonisolated private static func strings(for code: String) -> Bundle? {
        Bundle.main.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))
    }
}

extension Bundle {
    /// The strings of the language the reader chose. `String(localized:)` reads iOS's choice
    /// unless it is handed this bundle.
    nonisolated static var chosen: Bundle { AppLanguage.bundle ?? .main }
}

extension LocalizedStringResource {
    /// The same text, resolved in the language the reader chose.
    nonisolated var chosen: LocalizedStringResource {
        var copy = self
        copy.locale = Locale(identifier: AppLanguage.code)
        return copy
    }
}

/// `Bundle.main` with string lookups redirected to the language the reader chose.
private final class LanguageBundle: Bundle, @unchecked Sendable {
    nonisolated override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        if let chosen = AppLanguage.bundle {
            return chosen.localizedString(forKey: key, value: value, table: tableName)
        }
        return super.localizedString(forKey: key, value: value, table: tableName)
    }
}

/// Historical periods in chronological order, plus museums as their own group. The early and middle
/// Bronze Age are those of the mainland; the islands and Crete have cultures of their own.
enum Period: String, Codable, CaseIterable, Identifiable {
    case earlyBronze
    case middleBronze
    case cycladic
    case minoan
    case mycenaean
    case classical
    case hellenistic
    case byzantine
    case venetian
    case museums

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .earlyBronze: "Early Bronze Age"
        case .middleBronze: "Middle Bronze Age"
        case .cycladic: "Cycladic"
        case .minoan: "Minoan"
        case .mycenaean: "Mycenaean"
        case .classical: "Classical"
        case .hellenistic: "Hellenistic"
        case .byzantine: "Byzantium"
        case .venetian: "Venice"
        case .museums: "Museums"
        }
    }

    /// Short label for the quick-jump index beside the list of sites.
    var indexLabel: LocalizedStringResource {
        switch self {
        case .earlyBronze: "EB"
        case .middleBronze: "MB"
        case .cycladic: "Cyc"
        case .minoan: "Min"
        case .mycenaean: "Myc"
        case .classical: "Cl"
        case .hellenistic: "Hel"
        case .byzantine: "Byz"
        case .venetian: "Ven"
        case .museums: "Mus"
        }
    }

    /// Approximate span, for the timeline.
    var dates: LocalizedStringResource {
        switch self {
        case .earlyBronze: "3100–2000 BC"
        case .middleBronze: "2000–1600 BC"
        // Both run beside the Helladic ages of the mainland, until the Mycenaeans take over the islands.
        case .cycladic: "3200–1450 BC"
        case .minoan: "3100–1450 BC"
        case .mycenaean: "1600–1100 BC"
        case .classical: "480–323 BC"
        case .hellenistic: "323–31 BC"
        // In the Argolid: until the Franks took Nauplia, then the two times Venice held it.
        case .byzantine: "AD 330–1212"
        case .venetian: "1389–1540, 1686–1715"
        case .museums: ""
        }
    }
}

/// A Linear B sign standing for a kind of site: the first syllable of the Greek word for it,
/// or an ideogram where one fits. Mycenaean spellings are given where the tablets attest them.
/// Sites of later ages and those of the Cycladic culture have signs of their own.
struct LinearBSign {
    /// The sign as a character; empty for a drawn one.
    var glyph = ""
    /// The sign as a drawing in the asset catalog, where no typeface has it.
    var image: String?
    /// Transcription of the sign: a syllable or an ideogram number.
    let reading: String
    /// The word the sign stands for, in Mycenaean and/or Greek.
    let word: String
    let meaning: LocalizedStringResource

    /// The marble figurine with folded arms, for every place of the Cycladic culture whatever its kind.
    static let cycladic = LinearBSign(image: "sign-cycladic", reading: "Κυκλάδες", word: "ειδώλιο", meaning: "Marble figurine with folded arms")
}

/// What a point on the map is; drives its sign and label.
enum SiteKind: String, Codable, CaseIterable {
    case citadel, city, palace, gate, graveCircle, tholos, chamberTombs, settlement
    case sanctuary, temple, theatre, stadium, agora, fortification, gallery, cistern
    case bridge, dam, pyramid, museum
    // Places of the Cyclades and Minoan Crete that the mainland has no match for.
    case villa, cemetery, cave
    // Byzantine sites, marked with the chi-rho instead of Linear B.
    case church, monastery, basilica
    /// The Venetian fortresses, marked with the lion of Saint Mark.
    case castle

    var sign: LinearBSign {
        switch self {
        case .citadel, .fortification: LinearBSign(glyph: "\u{100C3}", reading: "*191", word: "ko-ru · κόρυς", meaning: "Helmet")
        case .city: LinearBSign(glyph: "\u{10021}", reading: "po", word: "πόλις", meaning: "City")
        case .palace: LinearBSign(glyph: "\u{10037}", reading: "wa", word: "wa-na-ka · ϝάναξ", meaning: "King")
        case .gate: LinearBSign(glyph: "\u{10036}", reading: "tu", word: "θύρα", meaning: "Door")
        case .graveCircle: LinearBSign(glyph: "\u{10013}", reading: "ku", word: "κύκλος", meaning: "Circle")
        case .tholos: LinearBSign(glyph: "\u{10035}", reading: "to", word: "θόλος", meaning: "Dome")
        case .chamberTombs: LinearBSign(glyph: "\u{10032}", reading: "ta", word: "τάφος", meaning: "Tomb")
        case .settlement: LinearBSign(glyph: "\u{1003A}", reading: "wo", word: "wo-ko · ϝοῖκος", meaning: "House")
        case .sanctuary: LinearBSign(glyph: "\u{10002}", reading: "i", word: "i-je-ro · ἱερόν", meaning: "Sacred place")
        case .temple: LinearBSign(glyph: "\u{10019}", reading: "na", word: "ναός", meaning: "Temple")
        case .theatre: LinearBSign(glyph: "\u{10033}", reading: "te", word: "θέατρον", meaning: "Theatre")
        case .stadium: LinearBSign(glyph: "\u{100CC}", reading: "*240", word: "i-qi-ja", meaning: "Chariot")
        case .agora: LinearBSign(glyph: "\u{10000}", reading: "a", word: "a-ko-ra · ἀγορά", meaning: "Gathering")
        case .gallery: LinearBSign(glyph: "\u{1000F}", reading: "ka", word: "καμάρα", meaning: "Vault")
        case .cistern: LinearBSign(glyph: "\u{10004}", reading: "u", word: "u-do-ro · ὑδρία", meaning: "Water jar")
        case .bridge: LinearBSign(glyph: "\u{10010}", reading: "ke", word: "γέφυρα", meaning: "Bridge")
        case .dam: LinearBSign(glyph: "\u{10012}", reading: "ko", word: "χῶμα", meaning: "Embankment")
        case .pyramid: LinearBSign(glyph: "\u{10022}", reading: "pu", word: "πυραμίς", meaning: "Pyramid")
        case .museum: LinearBSign(glyph: "\u{10018}", reading: "mu", word: "μουσεῖον", meaning: "Museum")
        case .villa: LinearBSign(glyph: "\u{10008}", reading: "do", word: "do-de · δόμος", meaning: "Household")
        case .cemetery: LinearBSign(glyph: "\u{1001A}", reading: "ne", word: "νεκρόπολις", meaning: "Burial ground")
        case .cave: LinearBSign(glyph: "\u{1001F}", reading: "pe", word: "σπήλαιον", meaning: "Hollow")
        case .church: LinearBSign(glyph: "\u{2627}", reading: "☧", word: "ναός", meaning: "Church")
        case .monastery: LinearBSign(glyph: "\u{2627}", reading: "☧", word: "μονή", meaning: "Monastery")
        case .basilica: LinearBSign(glyph: "\u{2627}", reading: "☧", word: "βασιλική", meaning: "Basilica")
        case .castle: LinearBSign(image: "sign-venice", reading: "Venezia", word: "Leone di San Marco", meaning: "Lion of Saint Mark")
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
        case .villa: "Villa"
        case .cemetery: "Cemetery"
        case .cave: "Sacred cave"
        case .church: "Church"
        case .monastery: "Monastery"
        case .basilica: "Basilica"
        case .castle: "Castle"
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
    let photos: [SitePhotoInfo]
    /// Other periods with remains at the site, for the timeline filter.
    let alsoIn: [Period]?
    /// What of the earlier phases can be seen on site today.
    let remains: LocalizedText?
    /// Region outside the Argolid; nil for the Argolid itself.
    let region: Region?
    /// Scholarly sources for the text, as full citations.
    let bibliography: [String]?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// The sign of its kind. A Cycladic place that only lived on under Mycenaean influence keeps the
    /// figurine; a Mycenaean one with older Cycladic remains does not get it.
    var sign: LinearBSign { period == .cycladic ? .cycladic : kind.sign }

    func belongs(to period: Period) -> Bool {
        self.period == period || (alsoIn ?? []).contains(period)
    }
}

nonisolated struct SitePhotoInfo: Codable, Hashable {
    /// Asset catalog name.
    let asset: String
    /// Missing for the photos taken by the app's author (assets named `own-…`).
    let credit: PhotoCredit?
    /// What the photo shows, where the page's name does not say it.
    let caption: LocalizedText?
    /// The part of an upright photo that is shown; missing where the whole photo is.
    let frame: PhotoFrame?

    /// The height shown, as a share of the photo's own.
    nonisolated var shownHeight: Double { frame.map { $0.bottom - $0.top } ?? 1 }
}

/// A band across the full width of a photo, from `top` to `bottom` as shares of its height,
/// chosen by eye for each photo so that it holds what the photo is about.
nonisolated struct PhotoFrame: Codable, Hashable {
    let top: Double
    let bottom: Double
}

/// Attribution of a photo from Wikimedia Commons: its licences require author, licence and a link.
nonisolated struct PhotoCredit: Codable, Hashable {
    let author: String
    let license: String
    let source: URL
}

/// Loads the bundled guide data once.
@Observable
final class SiteStore {
    let sites: [Site]
    let museums: [Museum]
    let reference: Reference
    /// Free online copies of sources, by the exact bibliography entry (sources.json).
    let openAccess: [String: URL]
    /// Hours, tickets and free days of the ticketed sites (visiting.json).
    let visiting: VisitGuide?
    /// What Pausanias wrote about the places of the guide, in the order of his books (pausanias.json).
    let passages: [Passage]

    // Lookups built once at launch. Views ask for a site's features, parent or museum finds on
    // every render; scanning all sites each time cost a pass over 174 entries per question.
    @ObservationIgnored private let byId: [Site.ID: Site]
    @ObservationIgnored private let featuresByParent: [Site.ID: [Site]]
    @ObservationIgnored private let exhibitsByPlace: [Site.ID: [Exhibit]]
    @ObservationIgnored private let museumBySite: [Site.ID: Museum]
    @ObservationIgnored private let museumByExhibit: [Exhibit.ID: Museum]
    @ObservationIgnored private let passagesBySite: [Site.ID: [Passage]]
    /// Top-level sites, and sites in the order the map clusters them (most important first).
    @ObservationIgnored let mainSites: [Site]
    @ObservationIgnored let sitesByRank: [Site]
    /// For each site, its names plus its kind, period and region in every language, folded for
    /// search, so «толос», «Μεσσηνία» or "gate" find what they name, and "Pausanias" the places he names.
    @ObservationIgnored private let searchKeys: [Site.ID: String]
    @ObservationIgnored private let argolidByPeriod: [Period: [Site]]
    @ObservationIgnored private let byRegion: [Region: [Site]]

    init(sites: [Site], museums: [Museum] = [],
         reference: Reference = .empty, openAccess: [String: URL] = [:], visiting: VisitGuide? = nil, passages: [Passage] = []) {
        self.openAccess = openAccess
        self.visiting = visiting
        self.passages = passages
        var quoted: [Site.ID: [Passage]] = [:]
        for passage in passages {
            for id in passage.sites { quoted[id, default: []].append(passage) }
        }
        passagesBySite = quoted
        self.sites = sites
        self.museums = museums
        self.reference = reference
        let main = sites.filter { $0.parent == nil }
        byId = Dictionary(sites.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        featuresByParent = Dictionary(grouping: sites.filter { $0.parent != nil }, by: { $0.parent! })
        mainSites = main
        argolidByPeriod = Dictionary(grouping: main.filter { $0.region == nil }, by: \.period)
        byRegion = Dictionary(grouping: main.filter { $0.region != nil }, by: { $0.region! })
        searchKeys = Self.searchKeys(for: sites, namedByPausanias: Set(quoted.keys))
        sitesByRank = sites.enumerated().sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }.map(\.element)
        var places: [Site.ID: [Exhibit]] = [:]
        var holders: [Exhibit.ID: Museum] = [:]
        for museum in museums {
            for exhibit in museum.exhibits {
                holders[exhibit.id] = museum
                if let place = exhibit.foundAt { places[place, default: []].append(exhibit) }
            }
        }
        exhibitsByPlace = places
        museumByExhibit = holders
        museumBySite = Dictionary(museums.map { ($0.siteId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    convenience init() {
        self.init(sites: Self.loadBundled("sites"), museums: Self.loadBundled("museums"),
                  reference: Self.loadOne("reference") ?? .empty, openAccess: Self.loadOne("sources") ?? [:], visiting: Self.loadOne("visiting"),
                  passages: Self.loadBundled("pausanias"))
    }

    /// The museum whose building is this point on the map.
    func museum(at site: Site) -> Museum? {
        museumBySite[site.id]
    }

    func museum(holding exhibit: Exhibit) -> Museum? {
        museumByExhibit[exhibit.id]
    }

    /// Exhibits found at this site or at one of its features, in catalogue order.
    func exhibits(foundAt site: Site) -> [Exhibit] {
        ([site] + features(of: site)).flatMap { exhibitsByPlace[$0.id] ?? [] }
    }

    /// What Pausanias wrote about this site, in the order of his books.
    func passages(about site: Site) -> [Passage] {
        passagesBySite[site.id] ?? []
    }

    func isNamedByPausanias(_ site: Site) -> Bool {
        passagesBySite[site.id] != nil
    }

    /// The sites named in one of his books, in his order, each with every place it is named there.
    func places(in book: PausaniasBook) -> [(site: Site, citations: [String])] {
        var found: [(site: Site, citations: [String])] = []
        for passage in passages where passage.book == book {
            for site in passage.sites.compactMap(site(id:)) {
                if let index = found.firstIndex(where: { $0.site.id == site.id }) {
                    found[index].citations.append(passage.citation)
                } else {
                    found.append((site, [passage.citation]))
                }
            }
        }
        return found
    }

    /// Sites and features matching every word of the query, in list order.
    func search(_ query: String) -> [Site] {
        let words = Self.fold(query).split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        return sites.filter { site in
            guard let key = searchKeys[site.id] else { return false }
            return words.allSatisfy(key.contains)
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    private static func searchKeys(for sites: [Site], namedByPausanias: Set<Site.ID>) -> [Site.ID: String] {
        // Titles in every language, whichever the app is showing: the English key, and the others
        // from the compiled catalogue.
        let others = ["uk", "el"].compactMap { Bundle.main.path(forResource: $0, ofType: "lproj").flatMap(Bundle.init(path:)) }
        func title(_ resource: LocalizedStringResource) -> String {
            let english = resource.key
            return ([english] + others.map { $0.localizedString(forKey: english, value: english, table: nil) }).joined(separator: " ")
        }
        func all(_ name: LocalizedText) -> [String] { [name.en, name.uk, name.el] }
        let names = Dictionary(sites.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        var keys: [Site.ID: String] = [:]
        for site in sites {
            var parts = all(site.name) + [site.greekName ?? "", title(site.kind.title), title(site.period.title)]
            parts.append(title(site.region?.title ?? "Argolid"))
            if let parent = site.parent.flatMap({ names[$0] }) { parts += all(parent) }
            if namedByPausanias.contains(site.id) { parts.append(title("Pausanias")) }
            keys[site.id] = fold(parts.joined(separator: " "))
        }
        return keys
    }

    func site(id: Site.ID) -> Site? {
        byId[id]
    }

    func features(of site: Site) -> [Site] {
        featuresByParent[site.id] ?? []
    }

    func parent(of site: Site) -> Site? {
        site.parent.flatMap(site(id:))
    }

    /// Argolid sites of a period (sites elsewhere are listed by region).
    func mainSites(in period: Period) -> [Site] {
        argolidByPeriod[period] ?? []
    }

    func mainSites(in region: Region) -> [Site] {
        byRegion[region] ?? []
    }

    static func loadOne<T: Decodable>(_ name: String) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func loadBundled<T: Decodable>(_ name: String) -> [T] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            assertionFailure("\(name).json is missing from the bundle")
            return []
        }
        do {
            return try JSONDecoder().decode([T].self, from: data)
        } catch {
            assertionFailure("\(name).json does not decode: \(error)")
            return []
        }
    }
}

/// Regions of the Aegean world beyond the Argolid, in rough order from the Argolid outwards.
enum Region: String, Codable, CaseIterable, Identifiable {
    case corinthia, attica, saronic, boeotia, euboea, central, thessaly, epirus, ionian, achaea
    case messenia, laconia, cyclades, crete, aegean, anatolia

    var id: String { rawValue }

    /// Short label for the quick-jump index beside the list of sites.
    var indexLabel: LocalizedStringResource {
        switch self {
        case .corinthia: "Cor"
        case .attica: "Att"
        case .saronic: "Sar"
        case .boeotia: "Boe"
        case .euboea: "Eub"
        case .central: "Pho"
        case .thessaly: "The"
        case .epirus: "Epi"
        case .ionian: "Ion"
        case .achaea: "Ach"
        case .messenia: "Mes"
        case .laconia: "Lac"
        case .cyclades: "Cyc"
        case .crete: "Cre"
        case .aegean: "Aeg"
        case .anatolia: "Ana"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .corinthia: "Corinthia"
        case .attica: "Attica"
        case .saronic: "Saronic Gulf"
        case .boeotia: "Boeotia"
        case .euboea: "Euboea"
        case .central: "Phocis, Locris and Phthiotis"
        case .thessaly: "Thessaly"
        case .epirus: "Epirus"
        case .ionian: "Ionian Islands"
        case .achaea: "Achaea and Elis"
        case .messenia: "Messenia"
        case .laconia: "Laconia and Mani"
        case .cyclades: "Cyclades"
        case .crete: "Crete"
        case .aegean: "Rhodes and Kythera"
        case .anatolia: "Western Anatolia"
        }
    }
}
