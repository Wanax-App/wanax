import SwiftUI

/// Site photo shown in black and white to match the rest of the guide.
struct SitePhoto: View {
    let site: Site

    var body: some View {
        Color.clear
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
                .font(.twCaption)
                .foregroundStyle(Theme.faded)
                .multilineTextAlignment(.leading)
                .underline(pattern: .dot)
        }
        .accessibilityHint(Text("Opens the photo page on Wikimedia Commons"))
    }
}
