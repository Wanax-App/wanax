import SwiftUI

/// What Pausanias wrote about a place: the Greek text, for English readers the translation too,
/// and links to both.
struct PausaniasQuotes: View {
    /// The heading's identity, for scrolling to it: the section itself is often taller than the screen.
    static let heading = "pausanias"
    let site: Site
    let passages: [Passage]

    var body: some View {
        if !passages.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                Text("In Pausanias’s words")
                    .font(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                    .id(Self.heading)
                VStack(alignment: .leading, spacing: 32) {
                    ForEach(passages) { passage in
                        quote(passage)
                    }
                }
            }
            .pageMargin()
        }
    }

    private func quote(_ passage: Passage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(passage.greekText)
                .font(.reading)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            if AppLanguage.code == "en" {
                Text(passage.english)
                    .font(.reading)
                    .lineSpacing(4)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = passage.notes?[site.id] {
                Text(note.resolved)
                    .font(.italicDetail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Pausanias, Description of Greece \(passage.citation)")
                    .font(.label)
                    .foregroundStyle(.secondary)
                source(passage.greekSource, String(localized: "Greek text on Perseus", bundle: .chosen))
                source(passage.translationSource, String(localized: "English translation by J. G. Frazer, 1898", bundle: .chosen))
            }
        }
    }

    private func source(_ url: URL, _ title: String) -> some View {
        Link(destination: url) {
            Label(title, systemImage: "arrow.up.right")
                .labelStyle(TrailingIconLabelStyle())
                .font(.label.weight(.medium))
                .multilineTextAlignment(.leading)
        }
        .foregroundStyle(.primary)
    }
}

/// The mark of a place that Pausanias names, wherever the place appears: his initial in a ring.
struct PausaniasMark: View {
    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 16

    var body: some View {
        Text(verbatim: "Π")
            .font(.system(size: size * 0.62, weight: .bold, design: .serif))
            .frame(width: size, height: size)
            .overlay { Circle().strokeBorder(lineWidth: 1.2) }
            // Beside a line of text the ring sits on its middle, not on its baseline.
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + size * 0.32 }
            .accessibilityLabel(Text("Mentioned by Pausanias"))
    }
}

/// Fourth tab: every place of the guide that Pausanias names, in the order of his books.
struct PausaniasView: View {
    @Environment(SiteStore.self) private var store

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pausanias travelled through Greece in the 2nd century AD and described it in ten books. These are the places of this guide that he names, in the order of his books. Each page quotes him in Greek and in the English translation of J. G. Frazer, with links to both.")
                        .font(.reading)
                        .lineSpacing(4)
                    Text("Words in ⟨ ⟩ were added by the editor of the Greek text, those in [ ] he took for a mistake, and […] marks our own cuts.")
                        .font(.label)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .listRowSeparator(.hidden)
            }
            ForEach(PausaniasBook.allCases) { book in
                let places = store.places(in: book)
                if !places.isEmpty {
                    Section {
                        ForEach(places, id: \.site.id) { place in
                            NavigationLink(value: place.site) {
                                row(place.site, citations: place.citations)
                            }
                        }
                    } header: {
                        Text(verbatim: "\(book.numeral). \(String(localized: book.title.chosen))")
                            .font(.sectionTitle)
                            .foregroundStyle(Color.primary)
                            .textCase(nil)
                    }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(String(localized: "Pausanias", bundle: .chosen))
    }

    private func row(_ site: Site, citations: [String]) -> some View {
        HStack(spacing: 14) {
            SiteThumbnail(site: site)
            VStack(alignment: .leading, spacing: 2) {
                Text(site.name.resolved)
                    .font(.rowTitle)
                    // Under a sign in place of a photo the line would start at the sign.
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                Text(verbatim: citations.joined(separator: ", "))
                    .font(.detail)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
