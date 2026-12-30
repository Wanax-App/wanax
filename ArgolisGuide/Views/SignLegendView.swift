import SwiftUI

/// Explains the signs used on the map.
struct SignLegendView: View {
    @Environment(\.dismiss) private var dismiss

    /// One row per sign; the citadel and fortification kinds share the helmet.
    private var kinds: [SiteKind] {
        var seen = Set<String>()
        return SiteKind.allCases.filter { seen.insert($0.sign.image ?? $0.sign.glyph).inserted }
    }

    var body: some View {
        List {
            Section {
                Text("Each kind of site is marked with a sign of Linear B, the syllabic script of the Mycenaean palaces in the 14th–13th centuries BC. The sign is the first syllable of the Greek word for the place; where the tablets record the Mycenaean word itself, it is given. The helmet and the chariot are ideograms.")
                    .font(.reading)
                    .lineSpacing(4)
                    .listRowSeparator(.hidden)
                Text("Byzantine sites are marked with the chi-rho, the early Christian monogram of Christ, and the Venetian fortresses with the winged lion of Saint Mark, the emblem of Venice.")
                    .font(.reading)
                    .lineSpacing(4)
                    .listRowSeparator(.hidden)
            }
            Section {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    PausaniasMark()
                    Text("This small mark on a sign means that Pausanias names the place. His words are on its page.")
                        .font(.reading)
                        .lineSpacing(4)
                }
                .accessibilityElement(children: .combine)
                .listRowSeparator(.hidden)
                ForEach(kinds, id: \.self) { kind in
                    HStack(spacing: 18) {
                        SignBadge(kind: kind, size: 48, filled: false)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(kind.title.chosen)
                                .font(.rowTitle)
                            Text(kind.sign.word)
                                .font(.system(.subheadline, design: .serif).italic())
                            Text("\(kind.sign.reading) · \(Text(kind.sign.meaning.chosen))")
                        }
                        .font(.detail)
                        .foregroundStyle(.primary)
                        // Under the text in every row; left to itself the line starts at the first type it finds,
                        // and a drawn sign is not type.
                        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(String(localized: "Signs on the map", bundle: .chosen))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
