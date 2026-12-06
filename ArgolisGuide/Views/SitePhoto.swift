import SwiftUI

/// A photo shown in black and white, with contrast eased so sunlit stone keeps its detail.
/// The grey bitmap is prepared once at the size it is shown (see `PhotoRenderer`) and fades in.
struct SitePhoto: View {
    let asset: String
    /// Longest side in pixels; thumbnails ask for far less than the full photo.
    let pixels: Int
    @State private var image: UIImage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(asset: String, pixels: Int = 1000) {
        self.asset = asset
        self.pixels = pixels
        // A photo prepared earlier shows at once, without a fade, when its row scrolls back in.
        _image = State(initialValue: PhotoRenderer.shared.cached(asset, pixels: pixels))
    }

    var body: some View {
        Color.secondary.opacity(0.15)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            .task(id: "\(asset)@\(pixels)") {
                guard image == nil else { return }
                let rendered = await PhotoRenderer.shared.render(asset, pixels: pixels)
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { image = rendered }
            }
            .accessibilityHidden(true)
    }
}

/// Paged photos for a site page, each with its credit.
struct PhotoGallery: View {
    let photos: [SitePhotoInfo]
    @State private var page = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TabView(selection: $page) {
                ForEach(Array(photos.enumerated()), id: \.offset) { index, photo in
                    SitePhoto(asset: photo.asset)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .always : .never))
            .aspectRatio(4 / 5, contentMode: .fit)
            if photos.indices.contains(page) {
                PhotoCreditLine(credit: photos[page].credit)
                    .padding(.horizontal, 20)
            }
        }
    }
}

/// Author, licence and source link, as CC BY and CC BY-SA require.
struct PhotoCreditLine: View {
    let credit: PhotoCredit

    var body: some View {
        Group {
            if let license = credit.license, let source = credit.source {
                Link(destination: source) {
                    Text("Photo: \(credit.author) · \(license), converted to black and white")
                }
                .accessibilityHint(Text("Opens the photo page on Wikimedia Commons"))
            } else {
                Text("Photo: \(credit.author)")
            }
        }
        .font(.text(11, relativeTo: .caption2))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.leading)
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
                SitePhoto(asset: photo.asset, pixels: Int(size * displayScale))
            } else {
                Text(site.kind.sign.glyph)
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.secondary.opacity(0.12))
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size, height: size)
        .clipped()
    }
}
