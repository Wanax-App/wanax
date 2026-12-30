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
                    let size = PhotoRenderer.pixelSize(of: photo) ?? CGSize(width: 1080, height: 760)
                    let scale = max(1080 / size.width, 760 / size.height)
                    let height = size.height * scale
                    // The part of the photo that the page shows, filled to the card's width.
                    Image(photo.asset)
                        .resizable()
                        .frame(width: size.width * scale, height: height / photo.shownHeight)
                        .offset(y: -(photo.frame?.top ?? 0) * height / photo.shownHeight)
                        .frame(width: size.width * scale, height: height, alignment: .top)
                        .grayscale(1)
                        .contrast(Double(PhotoRenderer.contrast))
                } else {
                    SignGlyph(sign: site.kind.sign, size: 260)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(white: 0.93))
                }
            }
            .frame(width: 1080, height: 760)
            .clipped()

            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 18) {
                    SignGlyph(sign: site.kind.sign, size: 34)
                        .frame(width: 64, height: 64)
                        .overlay(Circle().strokeBorder(Color.black, lineWidth: 2))
                    Text(String(localized: site.kind.title.chosen) + " · " + site.dating.resolved)
                        .font(.system(size: 30))
                        .foregroundStyle(Color(white: 0.35))
                        .lineLimit(2)
                }
                Text(site.name.resolved)
                    .font(AppLanguage.isGreek ? .system(size: 82, design: .serif) : .custom(Theme.Typeface.display, size: 82))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                if let greek = site.greekName, !AppLanguage.isGreek {
                    Text(greek)
                        .font(.system(size: 40, design: .serif).italic())
                        .foregroundStyle(Color(white: 0.35))
                }
                Spacer(minLength: 0)
                Text("WANAX · A guide to Mycenaean Greece")
                    .font(.system(size: 28, weight: .medium))
            }
            .padding(64)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        // The card is drawn outside the app's screens, so it does not get their typeface by itself.
        .fontDesign(.serif)
        .foregroundStyle(Color.black)
        .frame(width: 1080, height: 1350)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

/// The share button for a site page's toolbar.
struct ShareSiteButton: View {
    let site: Site
    /// The photo in black and white for the share sheet, ready a moment after the page opens.
    @State private var preview: UIImage?

    var body: some View {
        let card = SiteShareCard(site: site)
        ShareLink(item: card, subject: Text(site.name.resolved), message: Text(card.message),
                  preview: SharePreview(site.name.resolved, image: previewImage)) {
            Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel(Text("Share"))
        .task(id: site.id) {
            preview = nil
            guard let photo = site.photos.first else { return }
            preview = await PhotoRenderer.shared.render(photo, pixels: 400)
        }
    }

    private var previewImage: Image {
        if let preview { Image(uiImage: preview) } else { Image(systemName: "building.columns") }
    }
}
