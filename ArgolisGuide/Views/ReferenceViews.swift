import CoreLocation
import MapKit
import SwiftUI

/// Fourth tab: day routes and reference material.
struct ReferenceTab: View {
    @Environment(SiteStore.self) private var store
    @Binding var language: String
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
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
                    NavigationLink { CreditsView() } label: { Text("Sources and licences").font(.rowTitle) }
                } header: { header("Reference") }

                Section {
                    LanguagePicker(language: $language)
                } header: { header("Language") }

                Section {
                    Link(destination: GuideLinks.issues) {
                        Label(String(localized: "Report an error", bundle: .chosen), systemImage: "exclamationmark.bubble")
                            .font(.rowTitle)
                    }
                    Link(destination: GuideLinks.privacy) {
                        Label(String(localized: "Privacy policy", bundle: .chosen), systemImage: "hand.raised")
                            .font(.rowTitle)
                    }
                    Text("Version \(GuideLinks.version)")
                        .font(.detail)
                        .foregroundStyle(.secondary)
                } header: { header("About") }
            }
            .listStyle(.plain)
            .displayTitle(String(localized: "Guide", bundle: .chosen))
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .navigationDestination(for: ReferencePage.self) { _ in SyllabaryView() }
            .guideDestinations()
        }
        .onAppear {
            guard path.isEmpty else { return }
            switch ScreenshotScene.current {
            case .route: if let route = store.reference.routes.first { path.append(route) }
            case .syllabary: path.append(ReferencePage.syllabary)
            default: break
            }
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
                    RouteLinks(stops: stops)
                        .padding(.top, 6)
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
                            distanceLabel(distance(stops[index - 1], site))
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
                        .buttonStyle(PressableStyle())
                    }
                }
            }
            .padding(.vertical, 24)
        }
        .displayTitle(route.name.resolved)
    }

    /// Metres, rounded to ten, under a kilometre; tenths of a kilometre above.
    private func distanceLabel(_ kilometres: Double) -> Text {
        if kilometres < 1 {
            Text("\(max(10, Int((kilometres * 100).rounded()) * 10)) m")
        } else {
            Text("\(String(format: "%.1f", kilometres)) km")
        }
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
        .displayTitle(String(localized: "Chronology", bundle: .chosen))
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
                            // Signs without a sound value are still undeciphered.
                            Text(sign.reading.isEmpty ? "?" : sign.reading)
                                .font(.display(15, semibold: true, relativeTo: .subheadline))
                                .foregroundStyle(sign.reading.isEmpty ? .secondary : .primary)
                            Text(sign.number)
                                .font(.label)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                        .edgeFade()
                    }
                }
            }
            .padding(20)
        }
        .displayTitle(String(localized: "Linear B", bundle: .chosen))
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
        .displayTitle(String(localized: "Glossary", bundle: .chosen))
    }
}

/// Switches the app between Russian and English. iOS applies the choice at the next launch.
struct LanguagePicker: View {
    @Binding var language: String
    @State private var choice = AppLanguage.code

    var body: some View {
        Picker(String(localized: "Language", bundle: .chosen), selection: $choice) {
            Text(verbatim: "Русский").tag("ru")
            Text(verbatim: "English").tag("en")
        }
        .pickerStyle(.segmented)
        .padding(.vertical, 6)
        .onChange(of: choice) { _, code in
            AppLanguage.use(code)
            // Let the segmented control finish its slide, then redraw everything in the new language.
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                withAnimation(.easeInOut(duration: 0.3)) { language = code }
            }
        }
    }
}

/// Attributions the licences require: map data, elevation model, fonts and photos.
struct CreditsView: View {
    var body: some View {
        List {
            Section {
                credit("Apple Maps", "Map tiles and directions © Apple and its data providers.")
                credit("Copernicus DEM GLO-30", "The plain outline and the shoreline of about 1250 BC are derived from Copernicus WorldDEM-30 © DLR e.V. 2010–2014 and © Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme do not incur any liability for any use of the data.")
                credit("Wikidata", "Site coordinates from Wikidata (CC0).")
            } header: { Text("Data").font(.sectionTitle).textCase(nil) }
            Section {
                credit("Playfair Display", "© The Playfair Display Project Authors. SIL Open Font License 1.1.")
                credit("Noto Sans Linear B", "Linear B signs and the app icon. © Google. SIL Open Font License 1.1.")
            } header: { Text("Fonts").font(.sectionTitle).textCase(nil) }
            Section {
                Text("Photos come from Wikimedia Commons under CC0, CC BY or CC BY-SA, shown in black and white. The author, licence and a link to the original are given under each photo.")
                    .font(.detail)
            } header: { Text("Photos").font(.sectionTitle).textCase(nil) }
        }
        .listStyle(.plain)
        .displayTitle(String(localized: "Sources and licences", bundle: .chosen))
    }

    private func credit(_ title: String, _ text: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title).font(.rowTitle)
            Text(text).font(.detail).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

/// Addresses outside the app: the project's issue tracker and its GitHub Pages site.
enum GuideLinks {
    static let issues = URL(string: "https://github.com/Wanax-App/wanax/issues")!
    static let privacy = URL(string: "https://wanax-app.github.io/wanax/privacy.html")!

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
