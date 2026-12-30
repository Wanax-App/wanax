import SwiftUI

/// The privacy policy, readable offline inside the app. The same text is published on the support
/// site (`docs/privacy.html`), whose address App Store Connect requires; the two must stay in step.
struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Updated 17 December 2026")
                    .font(.label)
                    .foregroundStyle(.secondary)
                Group {
                    Text("WANAX is an archaeological guide. The app does not collect, store or share personal data.")
                    Text("**Location.** If you tap the My Location button and allow access, the app shows your position on the map. Location is used only on the device and is never sent anywhere. You can turn access off in iOS Settings.")
                    Text("**Maps.** Maps are provided by Apple MapKit; Apple's privacy policy applies when they load.")
                    Text("**My places and settings.** Your “Want to visit” and “Been here” marks, your folders, the chosen language and map layers are stored only on your device and are deleted with the app. They are included in your iPhone backup but are never available to the developer.")
                    Text("**Analytics and advertising.** None. The app uses no tracking, cookies or third-party SDKs.")
                    Text("**Directions and links.** The Directions button opens Google Maps or Apple Maps, and links to sources open in your browser; the privacy policies of those services apply there. Google Maps receives the coordinates of the places you ask directions to.")
                    Text("**Questions.** Write to us through the project's issue tracker on GitHub.")
                }
                .font(.reading)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 10) {
                    Link(destination: GuideLinks.issues) {
                        Label { Text(verbatim: "github.com/Wanax-App/wanax/issues") } icon: { Image(systemName: "arrow.up.right") }
                            .labelStyle(TrailingIconLabelStyle())
                    }
                    Link(destination: GuideLinks.privacy) {
                        Label(String(localized: "The policy on the web", bundle: .chosen), systemImage: "arrow.up.right")
                            .labelStyle(TrailingIconLabelStyle())
                    }
                }
                .font(.detail.weight(.medium))
                .foregroundStyle(.primary)
                .padding(.top, 4)
            }
            .padding(Theme.margin)
        }
        .navigationTitle(String(localized: "Privacy policy", bundle: .chosen))
        .navigationBarTitleDisplayMode(.inline)
    }
}
