import CoreLocation
import MapKit
import SwiftUI

/// Fourth tab: day routes and reference material.
struct ReferenceTab: View {
    @Environment(SiteStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.reference.routes) { route in
                        NavigationLink(value: route) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(route.name.resolved)
                                    .font(.rowTitle)
                                Text(route.summary.resolved)
                                    .font(.detail)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                } header: { header("Day routes") }

                Section {
                    NavigationLink { ChronologyView() } label: { Text("Chronology").font(.rowTitle) }
                    NavigationLink { SyllabaryView() } label: { Text("Linear B").font(.rowTitle) }
                    NavigationLink { GlossaryView() } label: { Text("Glossary").font(.rowTitle) }
                    NavigationLink { SignLegendView() } label: { Text("Signs on the map").font(.rowTitle) }
                } header: { header("Reference") }

                Section {
                    LanguagePicker()
                } header: { header("Language") }
            }
            .listStyle(.plain)
            .displayTitle(String(localized: "Guide"))
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .guideDestinations()
        }
    }

    private func header(_ title: LocalizedStringResource) -> some View {
        Text(title)
            .font(.sectionTitle)
            .foregroundStyle(.primary)
            .textCase(nil)
    }
}

/// A route on a small map with numbered stops, then the stops with distances between them.
struct RouteView: View {
    @Environment(SiteStore.self) private var store
    let route: Route

    private var stops: [Site] { route.stops.compactMap(store.site(id:)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(route.name.resolved)
                        .font(.siteTitle)
                    Text(route.summary.resolved)
                        .font(.reading)
                        .foregroundStyle(.secondary)
                    Text("Total about \(Int(totalKilometres.rounded())) km in a straight line")
                        .font(.label)
                        .tracking(1.2)
                }
                .padding(.horizontal, 20)

                Map(initialPosition: .region(.fitting(stops))) {
                    MapPolyline(coordinates: stops.map(\.coordinate))
                        .stroke(Color.primary.opacity(0.6), lineWidth: 2)
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, site in
                        Annotation(site.name.resolved, coordinate: site.coordinate) {
                            PlanNumber(number: index + 1)
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .monochromeMap()
                .frame(height: 320)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, site in
                        if index > 0 {
                            Text("\(String(format: "%.1f", distance(stops[index - 1], site))) km")
                                .font(.label)
                                .foregroundStyle(.secondary)
                                .padding(.leading, 66)
                                .padding(.vertical, 2)
                        }
                        NavigationLink(value: site) {
                            FeatureRow(number: index + 1, site: site)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 24)
        }
        .displayTitle(route.name.resolved)
    }

    private func distance(_ a: Site, _ b: Site) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)) / 1000
    }

    private var totalKilometres: Double {
        zip(stops, stops.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
    }
}

struct ChronologyView: View {
    @Environment(SiteStore.self) private var store

    var body: some View {
        List(store.reference.chronology, id: \.self) { phase in
            HStack(alignment: .firstTextBaseline) {
                Text(phase.name.resolved)
                    .font(.rowTitle)
                Spacer()
                Text(phase.dates.resolved)
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
            }
            .padding(.vertical, 4)
        }
        .listStyle(.plain)
        .displayTitle(String(localized: "Chronology"))
    }
}

/// The Linear B syllabary as a grid of signs with their readings.
struct SyllabaryView: View {
    @Environment(SiteStore.self) private var store
    private let columns = [GridItem(.adaptive(minimum: 64), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Linear B was written from left to right in about 90 syllabic signs and many ideograms. Each sign has a Bennett number (B008) and a sound value (a). The script recorded an early form of Greek; Michael Ventris deciphered it in 1952.")
                    .font(.reading)
                    .lineSpacing(4)
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(store.reference.syllabary, id: \.self) { sign in
                        VStack(spacing: 4) {
                            Text(sign.glyph)
                                .font(.system(size: 30))
                            Text(sign.reading)
                                .font(.display(15, semibold: true, relativeTo: .subheadline))
                            Text(sign.number)
                                .font(.label)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(20)
        }
        .displayTitle(String(localized: "Linear B"))
    }
}

struct GlossaryView: View {
    @Environment(SiteStore.self) private var store

    var body: some View {
        List(store.reference.glossary, id: \.self) { item in
            VStack(alignment: .leading, spacing: 4) {
                Text(item.term.resolved)
                    .font(.rowTitle)
                Text(item.text.resolved)
                    .font(.detail)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)
        }
        .listStyle(.plain)
        .displayTitle(String(localized: "Glossary"))
    }
}

/// Switches the app between Russian and English. iOS applies the choice at the next launch.
struct LanguagePicker: View {
    @State private var choice = AppLanguage.isRussian ? "ru" : "en"
    @State private var changed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(String(localized: "Language"), selection: $choice) {
                Text(verbatim: "Русский").tag("ru")
                Text(verbatim: "English").tag("en")
            }
            .pickerStyle(.segmented)
            .onChange(of: choice) { _, code in
                UserDefaults.standard.set([code], forKey: "AppleLanguages")
                changed = true
            }
            if changed {
                Text(verbatim: "Перезапустите приложение · Restart the app to apply")
                    .font(.label)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }
}
