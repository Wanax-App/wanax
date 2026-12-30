import CoreLocation
import MapKit
import SwiftUI

/// Last tab: day routes and reference material.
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
                            VStack(alignment: .leading, spacing: 2) {
                                Text(route.name.resolved)
                                    .font(.rowTitle)
                                Text(route.summary.resolved)
                                    .font(.detail)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } header: { Text("Day routes") }

                Section {
                    NavigationLink(value: ReferencePage.chronology) { Text("Chronology") }
                    NavigationLink(value: ReferencePage.syllabary) { Text("Linear B") }
                    NavigationLink(value: ReferencePage.glossary) { Text("Glossary") }
                    NavigationLink(value: ReferencePage.signs) { Text("Signs on the map") }
                    NavigationLink(value: ReferencePage.credits) { Text("Sources and licences") }
                } header: { Text("Reference") }

                Section {
                    LanguagePicker(language: $language)
                } header: { Text("Language") }

                Section {
                    Link(destination: GuideLinks.issues) {
                        Label(String(localized: "Report an error", bundle: .chosen), systemImage: "exclamationmark.bubble")
                    }
                    // Read in the app, offline; the page also links to the published copy.
                    NavigationLink(value: ReferencePage.privacy) {
                        Label(String(localized: "Privacy policy", bundle: .chosen), systemImage: "hand.raised")
                    }
                    // No terms of our own: Apple's standard licence agreement covers the app.
                    Link(destination: GuideLinks.terms) {
                        Label(String(localized: "Terms of use", bundle: .chosen), systemImage: "doc.text")
                    }
                } header: {
                    Text("About")
                } footer: {
                    Text("Version \(GuideLinks.version)")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(String(localized: "Guide", bundle: .chosen))
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .navigationDestination(for: ReferencePage.self) { page in
                switch page {
                case .chronology: ChronologyView()
                case .syllabary: SyllabaryView()
                case .glossary: GlossaryView()
                case .signs: SignLegendView()
                case .credits: CreditsView()
                case .privacy: PrivacyPolicyView()
                }
            }
            .guideDestinations()
        }
        .onAppear {
            guard path.isEmpty else { return }
            switch ScreenshotScene.current {
            case .route: if let route = store.reference.routes.first { path.append(route) }
            case .syllabary: path.append(ReferencePage.syllabary)
            case .chronology: path.append(ReferencePage.chronology)
            default: break
            }
        }
    }
}

/// The pages of the Guide tab. They are pushed by value: in a stack with a path, a page pushed by
/// its view comes back on top of whatever is opened from it.
enum ReferencePage: Hashable {
    case chronology, syllabary, glossary, signs, credits, privacy
}

/// A route on a small map with numbered stops, then the stops with distances between them.
struct RouteView: View {
    @Environment(SiteStore.self) private var store
    let route: Route
    @State private var headlineBottom = CGFloat.infinity

    private var stops: [Site] { route.stops.compactMap(store.site(id:)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(route.name.resolved)
                        .font(.siteTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .headline(bottom: $headlineBottom)
                        .accessibilityAddTraits(.isHeader)
                    Text(route.summary.resolved)
                        .font(.reading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Total about \(Int(totalKilometres.rounded())) km in a straight line")
                        .font(.detail)
                        .foregroundStyle(.secondary)
                    RouteLinks(stops: stops)
                        .padding(.top, 10)
                }
                .pageMargin()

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
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.map, style: .continuous))
                .pageMargin()

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, site in
                        if index > 0 {
                            // The leg between two stops, on the line that joins their discs.
                            HStack(spacing: 14) {
                                Rectangle()
                                    .fill(Color.secondary.opacity(0.5))
                                    .frame(width: 1, height: 22)
                                    .frame(width: PlanDisc.size)
                                distanceLabel(distance(stops[index - 1], site))
                                    .font(.label)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .pageMargin()
                        }
                        NavigationLink(value: site) {
                            FeatureRow(number: index + 1, site: site)
                                .pageMargin()
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 48)
            .coordinateSpace(.named(Theme.pageSpace))
        }
        .pageTitle(route.name.resolved, headlineBottom: headlineBottom)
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
        List {
            phases(of: nil, title: "Mainland Greece")
            phases(of: .crete, title: "Crete")
            phases(of: .cyclades, title: "Cyclades")
        }
        .listStyle(.plain)
        .navigationTitle(String(localized: "Chronology", bundle: .chosen))
    }

    private func phases(of area: Reference.Phase.Area?, title: LocalizedStringKey) -> some View {
        Section {
            ForEach(store.reference.chronology.filter { $0.area == area }, id: \.self) { phase in
                HStack(alignment: .firstTextBaseline) {
                    Text(phase.name.resolved)
                    Spacer()
                    Text(phase.dates.resolved)
                        .font(.detail)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
            }
        } header: {
            Text(title)
        }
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
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(store.reference.syllabary, id: \.self) { sign in
                        VStack(spacing: 4) {
                            Text(sign.glyph)
                                .font(.system(size: 30))
                            // Signs without a sound value are still undeciphered.
                            Text(sign.reading.isEmpty ? "?" : sign.reading)
                                .font(.system(.subheadline, design: .serif, weight: .semibold))
                                .foregroundStyle(sign.reading.isEmpty ? .secondary : .primary)
                            Text(sign.number)
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(Theme.margin)
        }
        .navigationTitle(String(localized: "Linear B", bundle: .chosen))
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
            .padding(.vertical, 2)
        }
        .listStyle(.plain)
        .navigationTitle(String(localized: "Glossary", bundle: .chosen))
    }
}

/// Switches the language of the app in place; iOS keeps the choice for the next launch.
struct LanguagePicker: View {
    @Binding var language: String
    @State private var choice = AppLanguage.code

    var body: some View {
        Picker(String(localized: "Language", bundle: .chosen), selection: $choice) {
            ForEach(AppLanguage.all, id: \.code) { Text(verbatim: $0.name).tag($0.code) }
        }
        .pickerStyle(.segmented)
        .onChange(of: choice) { _, code in
            AppLanguage.use(code)
            Theme.styleSystemBars() // Greek has its own face for large titles
            // Let the segmented control finish its slide, then redraw everything in the new language.
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                withAnimation(.easeInOut(duration: 0.3)) { language = code }
            }
        }
    }
}

/// Attributions the licences require: map data, elevation model, fonts and photos, and the editions quoted.
struct CreditsView: View {
    var body: some View {
        List {
            Section {
                credit("Apple Maps", "Map tiles and directions © Apple and its data providers.")
                credit("Copernicus DEM GLO-30", "The outline of the Argive plain is derived from Copernicus WorldDEM-30 © DLR e.V. 2010–2014 and © Airbus Defence and Space GmbH 2014–2018, provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme do not incur any liability for any use of the data.")
                credit("Wikidata", "Site coordinates from Wikidata (CC0).")
            } header: { Text("Data") }
            Section {
                credit(String(localized: "Pausanias", bundle: .chosen), "Greek text edited by F. Spiro (Leipzig, 1903), after the Perseus Digital Library. English translation by J. G. Frazer (London, 1898), after the copy at the Internet Archive. Both are in the public domain.")
            } header: { Text("Texts") }
            Section {
                credit("Playfair Display", "© The Playfair Display Project Authors. SIL Open Font License 1.1.")
                credit("Noto Sans Linear B", "Linear B signs and the app icon. © Google. SIL Open Font License 1.1.")
            } header: { Text("Fonts") }
            Section {
                Text("Photos marked as the app author’s were taken for this guide. The others come from Wikimedia Commons under CC0, CC BY or CC BY-SA, with the author, licence and a link to the original under each photo. All are shown in black and white.")
                    .font(.detail)
            } header: { Text("Photos") }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(String(localized: "Sources and licences", bundle: .chosen))
    }

    private func credit(_ title: String, _ text: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: title).font(.rowTitle)
            Text(text).font(.detail).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

/// Addresses outside the app: the project's issue tracker and its GitHub Pages site.
enum GuideLinks {
    static let issues = URL(string: "https://github.com/Wanax-App/wanax/issues")!
    static let privacy = URL(string: "https://wanax-app.github.io/wanax/privacy.html")!
    /// Apple's Licensed Application End User License Agreement, which applies when an app has none of its own.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
