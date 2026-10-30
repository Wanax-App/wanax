import MapKit
import SwiftUI

/// Direction "Plan": an excavation plan. One site at a time with numbered points and a
/// legend, like the plans in archaeological reports. SF Pro with SF Mono numerals.
struct PlanDirection: View {
    @Environment(SiteStore.self) private var store
    @State private var focusID: Site.ID = "mycenae"
    @State private var position: MapCameraPosition = .region(.argolid)
    @State private var detail: Site?

    private var focused: Site? { store.site(id: focusID) }
    private var features: [Site] { focused.map(store.features(of:)) ?? [] }

    var body: some View {
        Map(position: $position) {
            ForEach(store.mainSites.filter { $0.id != focusID }) { site in
                Annotation(site.name.resolved, coordinate: site.coordinate) {
                    Button { focusID = site.id } label: {
                        Image(systemName: site.kind.symbol)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(.gray))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            if let focused {
                Annotation(focused.name.resolved, coordinate: focused.coordinate) {
                    PlanPin(text: nil, symbol: focused.kind.symbol) { detail = focused }
                }
                .annotationTitles(.hidden)
            }
            ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                Annotation(feature.name.resolved, coordinate: feature.coordinate) {
                    PlanPin(text: "\(index + 1)", symbol: nil) { detail = feature }
                }
                .annotationTitles(.hidden)
            }
        }
        .monochromeMap()
        .mapControls {
            MapCompass()
            MapScaleView()
        }
        .safeAreaInset(edge: .top) { picker }
        .safeAreaInset(edge: .bottom) { legend }
        .onAppear { fit(animated: false) }
        .onChange(of: focusID) { fit(animated: true) }
        .sheet(item: $detail) { site in
            NavigationStack {
                SiteDetailView(site: site)
                    .navigationDestination(for: Site.self) { SiteDetailView(site: $0) }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var picker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(store.mainSites) { site in
                    if site.id == focusID {
                        Button(site.name.resolved) { focusID = site.id }
                            .buttonStyle(.glassProminent)
                            .tint(.black)
                    } else {
                        Button(site.name.resolved) { focusID = site.id }
                            .buttonStyle(.glass)
                    }
                }
            }
            .padding(.horizontal)
        }
        .scrollIndicators(.hidden)
        .padding(.top, 4)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let focused {
                Button { detail = focused } label: {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(focused.name.resolved)
                                .font(.title3.bold())
                            Text(focused.dating.resolved)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "info.circle")
                            .font(.title3)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(16)
            }
            if !features.isEmpty {
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(features.enumerated()), id: \.element.id) { index, feature in
                            Button { detail = feature } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text("\(index + 1)")
                                        .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                                        .frame(width: 26, alignment: .trailing)
                                    Text(feature.name.resolved)
                                        .font(.body)
                                    Spacer(minLength: 8)
                                    Text(feature.dating.resolved)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 210)
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    private func fit(animated: Bool) {
        guard let focused else { return }
        let region = MKCoordinateRegion.fitting([focused] + features)
        if animated {
            withAnimation(Theme.spring) { position = .region(region) }
        } else {
            position = .region(region)
        }
    }
}

/// Numbered black disc, the plan's point marker.
private struct PlanPin: View {
    let text: String?
    let symbol: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let text {
                    Text(text)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                } else if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .bold))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(Circle().fill(.black))
            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Plan") {
    PlanDirection()
        .environment(SiteStore())
}
