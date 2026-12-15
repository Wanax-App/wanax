import SwiftUI

/// Explains the Linear B signs used on the map.
struct SignLegendView: View {
    @Environment(\.dismiss) private var dismiss

    /// One row per sign; the citadel and fortification kinds share the helmet.
    private var kinds: [SiteKind] {
        var seen = Set<String>()
        return SiteKind.allCases.filter { seen.insert($0.sign.glyph).inserted }
    }

    var body: some View {
        List {
            Section {
                Text("Each kind of site is marked with a sign of Linear B, the syllabic script of the Mycenaean palaces in the 14th–13th centuries BC. The sign is the first syllable of the Greek word for the place; where the tablets record the Mycenaean word itself, it is given. The helmet and the chariot are ideograms.")
                    .font(.reading)
                    .lineSpacing(4)
                    .listRowSeparator(.hidden)
                Text("Byzantine and Venetian sites are marked with the chi-rho, the early Christian monogram of Christ.")
                    .font(.reading)
                    .lineSpacing(4)
                    .listRowSeparator(.hidden)
            }
            Section {
                Text("Dashed: Mycenaean road, reconstructed. Only its bridges and culverts survive; they are marked as points.")
                Text("Dotted: shoreline of about 1250 BC, an approximate reconstruction.")
            } header: {
                Text("Lines on the map")
                    .font(.sectionTitle)
                    .foregroundStyle(.primary)
                    .textCase(nil)
            }
            .font(.detail)
            Section {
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
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .listStyle(.plain)
        .displayTitle(String(localized: "Signs on the map", bundle: .chosen))
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
