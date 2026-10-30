import SwiftUI

struct SiteListView: View {
    @Environment(SiteStore.self) private var store
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(Period.allCases) { period in
                    let sites = matching(store.sites(in: period))
                    if !sites.isEmpty {
                        Section {
                            ForEach(sites) { site in
                                NavigationLink(value: site) { SiteRow(site: site) }
                            }
                        } header: {
                            Eyebrow(text: String(localized: period.title))
                        }
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if !query.isEmpty && matching(store.sites).isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: Text("Search sites"))
            .typewriterTitle(String(localized: "Sites"))
            .navigationDestination(for: Site.self) { SiteDetailView(site: $0) }
        }
    }

    /// Matches either language and the Greek name, so a Russian speaker can type "Tiryns" too.
    private func matching(_ sites: [Site]) -> [Site] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return sites }
        return sites.filter { site in
            [site.name.ru, site.name.en, site.greekName].contains {
                $0.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }
}

struct SiteRow: View {
    let site: Site

    @ScaledMetric(relativeTo: .headline) private var thumbnail: CGFloat = 56

    var body: some View {
        HStack(spacing: 14) {
            if site.photo != nil {
                SitePhoto(site: site)
                    .frame(width: thumbnail, height: thumbnail)
                    .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: Theme.hairline))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(site.name.resolved)
                    .font(.twHeadline)
                Text(site.dating.resolved)
                    .font(.twCaption)
                    .foregroundStyle(Theme.faded)
            }
        }
        .padding(.vertical, 6)
    }
}
