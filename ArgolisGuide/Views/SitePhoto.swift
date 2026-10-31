import SwiftUI

/// A photo shown in black and white, with contrast eased so sunlit stone keeps its detail.
struct SitePhoto: View {
    let asset: String

    var body: some View {
        Color.secondary.opacity(0.15)
            .overlay {
                Image(asset)
                    .resizable()
                    .scaledToFill()
                    .grayscale(1)
                    .contrast(0.85)
            }
            .clipped()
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

    var body: some View {
        Group {
            if let photo = site.photos.first {
                SitePhoto(asset: photo.asset)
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
