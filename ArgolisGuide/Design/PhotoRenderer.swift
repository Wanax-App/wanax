import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Prepares catalogue photos for display: scaled down to the size they are shown at, turned black
/// and white once, and kept as one-byte-per-pixel grey bitmaps in a cache with a memory limit.
///
/// Before, every `SitePhoto` decoded the full 1000-pixel colour photo (about 3 MB) even for a
/// 40-point thumbnail, and SwiftUI's grayscale and contrast filters ran again on every frame.
nonisolated final class PhotoRenderer: @unchecked Sendable {
    static let shared = PhotoRenderer()

    /// NSCache is thread-safe and drops entries under memory pressure.
    private let cache = NSCache<NSString, UIImage>()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let grey = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!

    /// Contrast of the black-and-white conversion; a little above neutral, since photos lose
    /// punch without colour. The share card uses the same value.
    static let contrast: Float = 1.0

    private init() {
        cache.totalCostLimit = 48 * 1024 * 1024
    }

    /// The size of the part shown, in the photo's own pixels. Pages ask for no more than this, so a photo is never
    /// stretched beyond the pixels it has.
    static func pixelSize(of photo: SitePhotoInfo) -> CGSize? {
        guard let image = UIImage(named: photo.asset) else { return nil }
        return CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale * photo.shownHeight)
    }

    /// A photo already prepared at this size, so a row scrolled back into view needs no work.
    func cached(_ photo: SitePhotoInfo, pixels: Int) -> UIImage? {
        cache.object(forKey: key(photo, pixels))
    }

    /// Prepares the photo off the main thread. `pixels` is the longest side wanted on screen.
    func render(_ photo: SitePhotoInfo, pixels: Int) async -> UIImage? {
        if let hit = cached(photo, pixels: pixels) { return hit }
        let task = Task.detached(priority: .userInitiated) { [self] in make(photo, pixels: pixels) }
        guard let image = await task.value else { return nil }
        let cost = Int(image.size.width * image.size.height)
        cache.setObject(image, forKey: key(photo, pixels), cost: cost)
        return image
    }

    /// A photo has one frame wherever it is shown, so its name is enough.
    private func key(_ photo: SitePhotoInfo, _ pixels: Int) -> NSString {
        "\(photo.asset)@\(pixels)" as NSString
    }

    private func make(_ photo: SitePhotoInfo, pixels: Int) -> UIImage? {
        guard let source = UIImage(named: photo.asset) else { return nil }
        let width = source.size.width * source.scale
        let height = source.size.height * source.scale
        // Scale down first so the filter and the stored bitmap cover as few pixels as possible.
        let factor = min(1, CGFloat(pixels) / max(width, height * photo.shownHeight))
        let scaled = factor < 1
            ? source.preparingThumbnail(of: CGSize(width: (width * factor).rounded(), height: (height * factor).rounded())) ?? source
            : source
        guard let input = CIImage(image: scaled) else { return nil }
        let filter = CIFilter.colorControls()
        filter.inputImage = input
        filter.saturation = 0
        filter.contrast = Self.contrast
        guard let output = filter.outputImage else { return nil }
        var shown = output.extent
        if let frame = photo.frame {
            // Core Image counts from the bottom.
            shown.origin.y += (shown.height * (1 - frame.bottom)).rounded()
            shown.size.height = (shown.height * photo.shownHeight).rounded()
        }
        guard let cg = context.createCGImage(output, from: shown, format: .L8, colorSpace: grey) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: scaled.imageOrientation)
    }
}
