import Foundation

/// A passage of Pausanias's «Description of Greece» about places in this guide (pausanias.json).
/// The Greek is F. Spiro's text (Teubner, 1903), the English J. G. Frazer's translation (Macmillan,
/// 1898), both out of copyright. Later translations are not, so there is none in Ukrainian or Greek.
struct Passage: Codable, Hashable, Identifiable {
    /// Book, chapter and section, such as "2.16.5" or "2.16.6–7".
    let ref: String
    let greek: String
    let english: String
    /// Page of the first volume of Frazer's edition.
    let page: Int
    let sites: [Site.ID]
    /// How sure it is that he means this place, or what the passage led to, by site.
    let notes: [Site.ID: LocalizedText]?

    var id: String { ref + greek }

    private var numbers: [String] { ref.split(separator: ".").map(String.init) }

    var book: PausaniasBook { PausaniasBook(rawValue: Int(numbers[0]) ?? 0) ?? .corinth }

    /// The reference as the texts of the guide give it, with the book in Roman numerals: II.16.5.
    var citation: String { ([book.numeral] + numbers.dropFirst()).joined(separator: ".") }

    /// The first of the quoted sections in the Perseus Digital Library.
    var greekSource: URL {
        let section = numbers[2].split(separator: "–")[0]
        return URL(string: "https://www.perseus.tufts.edu/hopper/text?doc=Perseus:text:1999.01.0159:book=\(numbers[0]):chapter=\(numbers[1]):section=\(section)")!
    }

    /// The page of Frazer's book at the Internet Archive.
    var translationSource: URL {
        URL(string: "https://archive.org/details/pausaniassdescri01pausuoft/page/\(page)/mode/1up")!
    }

    /// The Greek text marked as Greek, so VoiceOver reads it with a Greek voice in every language.
    var greekText: AttributedString {
        var text = AttributedString(greek)
        text.languageIdentifier = "el"
        return text
    }
}

/// The books of the «Description of Greece».
enum PausaniasBook: Int, CaseIterable, Identifiable {
    case attica = 1, corinth, laconia, messenia, elis, elisSecond, achaia, arcadia, boeotia, phocis

    var id: Int { rawValue }

    var numeral: String { ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][rawValue - 1] }

    var title: LocalizedStringResource {
        switch self {
        case .attica: "Attica"
        case .corinth: "Corinth and the Argolid"
        case .laconia: "Laconia"
        case .messenia: "Messenia"
        case .elis, .elisSecond: "Elis"
        case .achaia: "Achaia"
        case .arcadia: "Arcadia"
        case .boeotia: "Boeotia"
        case .phocis: "Phocis"
        }
    }
}
