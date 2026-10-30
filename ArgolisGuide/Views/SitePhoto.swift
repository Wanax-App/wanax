import SwiftUI

/// Site photo shown in black and white to match the rest of the guide.
struct SitePhoto: View {
    let site: Site

    var body: some View {
        Color.secondary.opacity(0.15)
            .overlay {
                Image(site.photoAsset)
                    .resizable()
                    .scaledToFill()
                    .grayscale(1)
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Author, licence and source link, as CC BY and CC BY-SA require.
struct PhotoCreditLine: View {
    let credit: PhotoCredit

    var body: some View {
        Link(destination: credit.source) {
            Text("Photo: \(credit.author) · \(credit.license), converted to black and white")
                .font(.text(11, relativeTo: .caption2))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
        }
        .accessibilityHint(Text("Opens the photo page on Wikimedia Commons"))
    }
}

/// Small square photo or, without one, the site's Linear B sign.
struct SiteThumbnail: View {
    let site: Site
    var size: CGFloat = 56

    var body: some View {
        Group {
            if site.photo != nil {
                SitePhoto(site: site)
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
