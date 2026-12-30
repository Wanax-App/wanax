import SwiftUI

/// A photo shown in black and white, with contrast eased so sunlit stone keeps its detail.
/// The grey bitmap is prepared once at the size it is shown (see `PhotoRenderer`) and fades in.
struct SitePhoto: View {
    let photo: SitePhotoInfo
    /// Longest side in pixels; thumbnails ask for far less than the full photo.
    let pixels: Int
    /// The prepared bitmap with the photo it was made from: the same view may be handed another photo,
    /// as when the reader goes from pin to pin, and must not go on showing the first.
    @State private var prepared: Prepared?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(photo: SitePhotoInfo, pixels: Int) {
        self.photo = photo
        self.pixels = pixels
        // A photo prepared earlier shows at once, without a fade, when its row scrolls back in.
        _prepared = State(initialValue: PhotoRenderer.shared.cached(photo, pixels: pixels).map {
            Prepared(key: Self.key(photo, pixels), image: $0)
        })
    }

    private struct Prepared {
        let key: String
        let image: UIImage
    }

    private static func key(_ photo: SitePhotoInfo, _ pixels: Int) -> String { "\(photo.asset)@\(pixels)" }

    var body: some View {
        let key = Self.key(photo, pixels)
        Color.secondary.opacity(0.15)
            .overlay {
                if let prepared, prepared.key == key {
                    Image(uiImage: prepared.image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            .task(id: key) {
                guard prepared?.key != key else { return }
                let rendered = await PhotoRenderer.shared.render(photo, pixels: pixels)
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) {
                    prepared = rendered.map { Prepared(key: key, image: $0) }
                }
            }
            .accessibilityHidden(true)
    }
}

/// A photo across the full width of the page. Photos taken upright show the part chosen for each
/// of them in the data (`SitePhotoInfo.frame`), so none is taller than it is wide.
struct PagePhoto: View {
    let photo: SitePhotoInfo

    var body: some View {
        let size = PhotoRenderer.pixelSize(of: photo) ?? CGSize(width: 1100, height: 825)
        VStack(alignment: .leading, spacing: 8) {
            SitePhoto(photo: photo, pixels: Int(max(size.width, size.height)))
                .aspectRatio(size.width / size.height, contentMode: .fit)
            PhotoCreditLine(photo: photo)
                .pageMargin()
        }
    }
}

/// The text of a page with its second photo halfway through; the first one opens the page.
struct PageText: View {
    let paragraphs: [String]
    let photos: [SitePhotoInfo]

    var body: some View {
        // With an odd number of paragraphs the longer part comes before the photo.
        let half = photos.count > 1 ? (paragraphs.count + 1) / 2 : paragraphs.count
        VStack(alignment: .leading, spacing: 24) {
            text(paragraphs.prefix(half))
            if photos.count > 1 { PagePhoto(photo: photos[1]) }
            if half < paragraphs.count { text(paragraphs.dropFirst(half)) }
        }
    }

    private func text(_ part: ArraySlice<String>) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(part, id: \.self) { paragraph in
                Text(paragraph)
                    .font(.reading)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .pageMargin()
    }
}

/// What the photo shows, if the page's name does not say it, then author, licence and source link,
/// as CC BY and CC BY-SA require, or a note that the app's author took it.
struct PhotoCreditLine: View {
    let photo: SitePhotoInfo

    var body: some View {
        Group {
            if let credit = photo.credit {
                Link(destination: credit.source) {
                    line(Text("Photo: \(credit.author) · \(credit.license), converted to black and white"))
                        // A link centres its lines unless the text itself says otherwise.
                        .multilineTextAlignment(.leading)
                }
                .accessibilityHint(Text("Opens the photo page on Wikimedia Commons"))
            } else {
                line(Text("Photo by the app’s author"))
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.leading)
    }

    private func line(_ credit: Text) -> Text {
        guard let caption = photo.caption?.resolved else { return credit }
        return Text("\(Text(caption).foregroundStyle(.primary)) · \(credit)")
    }
}

/// Small square photo or, without one, the site's Linear B sign.
struct SiteThumbnail: View {
    let site: Site
    var size: CGFloat = 56
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Group {
            if let photo = site.photos.first {
                // Half as much again, since a wide photo fills the square with its shorter side.
                SitePhoto(photo: photo, pixels: Int(size * displayScale * 1.5))
            } else {
                SignGlyph(sign: site.kind.sign, size: size * 0.42)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.secondary.opacity(0.12))
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size, height: size)
    }
}
