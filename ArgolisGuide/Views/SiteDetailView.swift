import MapKit
import SwiftUI

/// The page for one site or feature. Pushed onto whatever navigation stack shows it.
struct SiteDetailView: View {
    @Environment(SiteStore.self) private var store
    let site: Site
    /// In the map's sheet the name and the actions come first, so the half-height sheet shows them;
    /// a pushed page opens on the photo.
    var photoFirst = true
    /// Feature tapped on the plan; opens its page.
    @State private var planTarget: Site?
    @State private var headlineBottom = CGFloat.infinity
    @ScaledMetric(relativeTo: .title3) private var signSize: CGFloat = 20

    /// Where a section scrolled to comes to rest: a little below the top, so its title has room
    /// under the navigation bar.
    private static let belowBar = UnitPoint(x: 0.5, y: 0.1)

    private var features: [Site] { store.features(of: site) }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if photoFirst { photo }
                VStack(alignment: .leading, spacing: 20) {
                    header { withAnimation(Theme.spring) { proxy.scrollTo(PausaniasQuotes.heading, anchor: Self.belowBar) } }
                    PlaceMarkBar(site: site)
                }
                if !photoFirst { photo }
                PageText(paragraphs: site.description.resolved, photos: site.photos)
                PausaniasQuotes(site: site, passages: store.passages(about: site))
                museumLink
                plan
                featureList
                FindsInMuseums(exhibits: store.exhibits(foundAt: site))
                VStack(alignment: .leading, spacing: 16) {
                    VisitCard(site: site)
                        .id("visit")
                    DirectionsButton(site: site)
                }
                LiteratureList(sources: site.bibliography ?? [])
            }
            .padding(.top, photoFirst ? 0 : 8)
            .padding(.bottom, 48)
            .coordinateSpace(.named(Theme.pageSpace))
        }
        .task {
            guard ScreenshotScene.current == .visiting, site.id == "mycenae" else { return }
            try? await Task.sleep(for: .seconds(1))
            proxy.scrollTo("visit", anchor: Self.belowBar)
        }
        }
        .pageTitle(site.name.resolved, headlineBottom: headlineBottom)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { ShareSiteButton(site: site) }
        }
        .navigationDestination(item: $planTarget) { SiteDetailView(site: $0) }
    }

    @ViewBuilder private var photo: some View {
        if let photo = site.photos.first { PagePhoto(photo: photo) }
    }

    /// On a museum's own point, a way into its exhibit guide.
    @ViewBuilder private var museumLink: some View {
        if let museum = store.museum(at: site) {
            NavigationLink(value: museum) {
                HStack {
                    Text("Exhibit guide")
                        .font(.rowTitle)
                    Spacer()
                    Text("\(museum.exhibits.count) exhibits")
                        .font(.detail)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .groupBox()
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .pageMargin()
        }
    }

    private func header(showPausanias: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                SignGlyph(sign: site.kind.sign, size: signSize)
                    .accessibilityHidden(true)
                Text(String(localized: site.kind.title.chosen) + " · " + String(localized: site.period.title.chosen))
                    .font(.detail)
                    .foregroundStyle(.secondary)
            }
            Text(site.name.resolved)
                .font(.siteTitle)
                .fixedSize(horizontal: false, vertical: true)
                .headline(bottom: $headlineBottom)
                .accessibilityAddTraits(.isHeader)
            if let greek = site.greekName, !AppLanguage.isGreek {
                Text(greek)
                    .font(.system(.title3, design: .serif).italic())
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(site.dating.resolved)
                    .font(.detail)
                if let remains = site.remains {
                    Text(remains.resolved)
                        .font(.italicDetail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VisitStatusLine(site: site)
                // The first page of the map's own card is on the map already.
                if photoFirst {
                    ShowOnMapButton(site: site)
                        .padding(.top, 2)
                }
                if store.isNamedByPausanias(site) {
                    Button(action: showPausanias) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            PausaniasMark()
                                .lineIcon()
                                .accessibilityHidden(true)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("Mentioned by Pausanias")
                                Image(systemName: "chevron.down")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .font(.detail.weight(.medium))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                    .accessibilityHint(Text("Goes to the quotation on this page"))
                }
                if let parent = store.parent(of: site) {
                    PageLink(value: parent, text: Text(parent.name.resolved))
                        .padding(.top, 2)
                }
            }
            .padding(.top, 6)
        }
        .pageMargin()
    }

    /// A small map of the site with its features numbered, like a plan in an excavation report.
    @ViewBuilder private var plan: some View {
        if !features.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Plan")
                    .font(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                Map(initialPosition: .region(.fitting([site] + features)), interactionModes: [.pan, .zoom]) {
                    Annotation(site.name.resolved, coordinate: site.coordinate) {
                        SignBadge(kind: site.kind, size: 26)
                    }
                    .annotationTitles(.hidden)
                    ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                        Annotation(feature.name.resolved, coordinate: feature.coordinate) {
                            Button { planTarget = feature } label: {
                                PlanNumber(number: index + 1)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(feature.name.resolved))
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .monochromeMap()
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.map, style: .continuous))
            }
            .pageMargin()
        }
    }

    @ViewBuilder private var featureList: some View {
        if !features.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("On site")
                    .font(.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                    .pageMargin()
                    .padding(.bottom, 4)
                ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                    NavigationLink(value: feature) {
                        FeatureRow(number: index + 1, site: feature)
                            .pageMargin()
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(PressableStyle())
                    if index < features.count - 1 {
                        Divider().padding(.leading, Theme.margin + PlanDisc.size + 14)
                    }
                }
            }
        }
    }
}

/// The black numbered disc of a site plan, shared by the plan and its key.
struct PlanDisc: View {
    static let size: CGFloat = 24
    let number: Int

    var body: some View {
        Text("\(number)")
            .font(.caption.weight(.bold))
            .monospacedDigit()
            .minimumScaleFactor(0.7)
            .foregroundStyle(Color(uiColor: .systemBackground))
            .frame(width: Self.size, height: Self.size)
            .background(Circle().fill(Color.primary))
    }
}

/// Numbered disc on a site plan, with a white edge that keeps it apart from the map and a full-size target.
struct PlanNumber: View {
    let number: Int

    var body: some View {
        PlanDisc(number: number)
            .overlay(Circle().strokeBorder(Color(uiColor: .systemBackground), lineWidth: 1.5))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// Numbered row for a feature; the disc matches the one on the plan.
struct FeatureRow: View {
    let number: Int
    let site: Site

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            PlanDisc(number: number)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(site.name.resolved)
                    .font(.rowTitle)
                Text(site.summary.resolved)
                    .font(.detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .padding(.top, 3)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

/// Press feedback for rows and cards outside a list: dims on touch-down, springs back on release.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(configuration.isPressed ? nil : Theme.spring, value: configuration.isPressed)
    }
}
