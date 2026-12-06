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

    private init() {
        cache.totalCostLimit = 48 * 1024 * 1024
    }

    /// A photo already prepared at this size, so a row scrolled back into view needs no work.
    func cached(_ asset: String, pixels: Int) -> UIImage? {
        cache.object(forKey: key(asset, pixels))
    }

    /// Prepares the photo off the main thread. `pixels` is the longest side wanted on screen.
    func render(_ asset: String, pixels: Int) async -> UIImage? {
        if let hit = cached(asset, pixels: pixels) { return hit }
        let task = Task.detached(priority: .userInitiated) { [self] in make(asset, pixels: pixels) }
        guard let image = await task.value else { return nil }
        let cost = Int(image.size.width * image.size.height)
        cache.setObject(image, forKey: key(asset, pixels), cost: cost)
        return image
    }

    private func key(_ asset: String, _ pixels: Int) -> NSString {
        "\(asset)@\(pixels)" as NSString
    }

    private func make(_ asset: String, pixels: Int) -> UIImage? {
        guard let source = UIImage(named: asset) else { return nil }
        let width = source.size.width * source.scale
        let height = source.size.height * source.scale
        // Scale down first so the filter and the stored bitmap cover as few pixels as possible.
        let factor = min(1, CGFloat(pixels) / max(width, height))
        let scaled = factor < 1
            ? source.preparingThumbnail(of: CGSize(width: (width * factor).rounded(), height: (height * factor).rounded())) ?? source
            : source
        guard let input = CIImage(image: scaled) else { return nil }
        let filter = CIFilter.colorControls()
        filter.inputImage = input
        filter.saturation = 0
        // The contrast is eased so sunlit stone keeps its detail, as the app did before.
        filter.contrast = 0.85
        guard let output = filter.outputImage,
              let cg = context.createCGImage(output, from: output.extent, format: .L8, colorSpace: grey) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: scaled.imageOrientation)
    }
}
