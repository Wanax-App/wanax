import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// A site shared as a picture card: the photo, the name and the guide's mark, in black and white.
/// The card is drawn only when someone actually shares it, not when the page opens.
struct SiteShareCard: Transferable {
    let site: Site

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            try await card.png()
        }
        .suggestedFileName { $0.site.name.resolved }
    }

    @MainActor private func png() throws -> Data {
        let renderer = ImageRenderer(content: ShareCardView(site: site))
        renderer.scale = 1
        guard let data = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
        return data
    }

    /// Text that travels with the card: name, one line about it, and where it is.
    var message: String {
        let place = "https://maps.apple.com/?ll=\(site.latitude),\(site.longitude)&q=\(site.name.resolved.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
        return "\(site.name.resolved) — \(site.summary.resolved)\n\(place)"
    }
}

/// The card itself, 1080 × 1350 pixels, laid out like a page of the guide.
private struct ShareCardView: View {
    let site: Site

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let photo = site.photos.first {
                    Image(photo.asset)
                        .resizable()
                        .scaledToFill()
                        .grayscale(1)
                        .contrast(0.85)
                } else {
                    Text(site.kind.sign.glyph)
                        .font(.system(size: 260))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(white: 0.93))
                }
            }
            .frame(width: 1080, height: 760)
            .clipped()

            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 18) {
                    Text(site.kind.sign.glyph)
                        .font(.system(size: 34))
                        .frame(width: 64, height: 64)
                        .overlay(Circle().strokeBorder(Color.black, lineWidth: 2))
                    Text((String(localized: site.kind.title.chosen) + " · " + site.dating.resolved).uppercased())
                        .font(.system(size: 26, design: .serif))
                        .tracking(3)
                        .foregroundStyle(Color(white: 0.35))
                        .lineLimit(2)
                }
                Text(site.name.resolved)
                    .font(.custom(Theme.Typeface.display, size: 82))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                if let greek = site.greekName {
                    Text(greek)
                        .font(.system(size: 40, design: .serif).italic())
                        .foregroundStyle(Color(white: 0.35))
                }
                Spacer(minLength: 0)
                Rectangle().frame(width: 72, height: 2)
                Text("Wanax · A guide to Mycenaean Greece")
                    .font(.system(size: 26, design: .serif))
                    .tracking(2)
            }
            .padding(64)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .foregroundStyle(Color.black)
        .frame(width: 1080, height: 1350)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

/// The share button for a site page's toolbar.
struct ShareSiteButton: View {
    let site: Site

    var body: some View {
        let card = SiteShareCard(site: site)
        ShareLink(item: card, subject: Text(site.name.resolved), message: Text(card.message),
                  preview: SharePreview(site.name.resolved, image: previewImage)) {
            Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel(Text("Share"))
    }

    private var previewImage: Image {
        // The black-and-white photo already prepared for the page, when there is one.
        if let asset = site.photos.first?.asset, let grey = PhotoRenderer.shared.cached(asset, pixels: 1000) {
            Image(uiImage: grey)
        } else if let asset = site.photos.first?.asset {
            Image(asset)
        } else {
            Image(systemName: "building.columns")
        }
    }
}
