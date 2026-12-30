import Foundation

/// Reference material: routes, chronology, the Linear B syllabary and a glossary.
struct Reference: Codable {
    struct Sign: Codable, Hashable {
        let glyph: String
        /// Bennett number, such as B008.
        let number: String
        let reading: String
    }

    struct Phase: Codable, Hashable {
        let name: LocalizedText
        let dates: LocalizedText
        /// Crete and the Cyclades have phases of their own; nil for the mainland.
        let area: Area?

        enum Area: String, Codable { case crete, cyclades }
    }

    struct Term: Codable, Hashable {
        let term: LocalizedText
        let text: LocalizedText
    }

    let syllabary: [Sign]
    let chronology: [Phase]
    let glossary: [Term]
    let routes: [Route]

    static let empty = Reference(syllabary: [], chronology: [], glossary: [], routes: [])
}

/// A day route: an ordered list of sites.
struct Route: Codable, Identifiable, Hashable {
    let id: String
    let name: LocalizedText
    let summary: LocalizedText
    let stops: [Site.ID]
}
