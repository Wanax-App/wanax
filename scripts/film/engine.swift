import AppKit
import AVFoundation
import CoreImage
import CoreText

// The page is 3840 × 2160; everything is laid out in these units and scaled by `S` when rendering.
let W = 3840.0, H = 2160.0
/// Run from the root of the repository, see scripts/film.sh.
let repo = FileManager.default.currentDirectoryPath + "/"
let takes = repo + "appstore/raw/film/"

// MARK: Motion

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(max(x, a), b) }
/// Slow start, long settle: the way a camera move ends.
func glide(_ x: Double) -> Double {
    let t = clamp(x)
    return t < 0.5 ? 8 * t * t * t * t : 1 - pow(-2 * t + 2, 4) / 2
}
func smooth(_ x: Double) -> Double { let t = clamp(x); return t * t * (3 - 2 * t) }
/// There almost at once, then settling for a long time.
func settle(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 4) }
func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }

/// Centre of the phone on the page (y down) and its height.
struct Pose { var x, y, height: Double
    func to(_ p: Pose, _ k: Double) -> Pose { Pose(x: mix(x, p.x, k), y: mix(y, p.y, k), height: exp(mix(log(height), log(p.height), k))) }
}
struct Move { var at: Double, pose: Pose, over: Double = 1.2 }

// MARK: Recorded takes

/// Pieces of a take shown in `seconds` of the film, and the sounds that go with them.
/// Takes are shot in slow motion; an animation keeps its own curve, a page dragged at an even pace
/// gets one here: a quick start and a long settle, like a flick.
struct Piece {
    enum Curve { case even, flick }
    /// Several stretches of a take run on as one: a long way down a page is more than one drag.
    var take: String, parts: [(Double, Double)], seconds: Double, curve = Curve.even, sounds: [Sound] = []
    func source(_ s: Double) -> Double {
        var t = clamp(s / seconds)
        if curve == .flick { let e = t * t * (3 - 2 * t); t = 1 - pow(1 - e, 1.9) }
        var left = t * parts.reduce(0) { $0 + $1.1 - $1.0 }
        for p in parts.dropLast() { if left < p.1 - p.0 { return p.0 + left }; left -= p.1 - p.0 }
        return min(parts.last!.0 + left, parts.last!.1)
    }
}

/// Reads a take forwards; a step back opens it again.
final class Take {
    private static var cache: [String: Take] = [:]
    static func named(_ key: String, _ name: String) -> Take { if let t = cache[key] { return t }; let t = Take(name); cache[key] = t; return t }
    static func close(_ key: String) { cache[key]?.reader?.cancelReading(); cache[key] = nil }
    private let asset: AVURLAsset
    private let track: AVAssetTrack
    private var reader: AVAssetReader?
    private var output: AVAssetReaderTrackOutput?
    private var current: CMSampleBuffer?, next: CMSampleBuffer?
    private init(_ name: String) {
        asset = AVURLAsset(url: URL(fileURLWithPath: takes + "\(name).mov"))
        var t: AVAssetTrack?
        let s = DispatchSemaphore(value: 0)
        let a = asset
        Task.detached { t = try! await a.loadTracks(withMediaType: .video)[0]; s.signal() }
        s.wait(); track = t!; self.name = name
    }
    /// When each frame of a file came, so a reader can start at the frame it needs.
    private static var clocks: [String: [Double]] = [:]
    private var name = ""
    private var clock: [Double] {
        if let c = Take.clocks[name] { return c }
        let r = try! AVAssetReader(asset: asset), o = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        r.add(o); r.startReading()
        var c: [Double] = []
        while let s = o.copyNextSampleBuffer() { let t = CMSampleBufferGetPresentationTimeStamp(s); if t.isValid, CMSampleBufferGetNumSamples(s) > 0 { c.append(t.seconds) } }
        c.sort(); Take.clocks[name] = c
        return c
    }
    private func open(at t: Double) {
        reader?.cancelReading()
        reader = try! AVAssetReader(asset: asset)
        let first = clock.last { $0 <= t + 0.0005 } ?? 0
        reader!.timeRange = CMTimeRange(start: CMTime(seconds: first, preferredTimescale: 60000), duration: .positiveInfinity)
        output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferMetalCompatibilityKey as String: true])
        output!.alwaysCopiesSampleData = false
        reader!.add(output!); reader!.startReading()
        current = output!.copyNextSampleBuffer(); next = after()
    }
    /// The decoder of a busy Mac gives up now and then: the take is opened again where it was.
    private func after() -> CMSampleBuffer? {
        if let b = output!.copyNextSampleBuffer() { return b }
        guard reader!.status == .failed, let current else { return nil }
        let t = time(current); print(name, "decoder stopped at", t)
        open(at: t); return next
    }
    private func time(_ b: CMSampleBuffer?) -> Double { b.map { CMSampleBufferGetPresentationTimeStamp($0).seconds } ?? .infinity }
    private func picture(_ b: CMSampleBuffer) -> CIImage { CIImage(cvPixelBuffer: CMSampleBufferGetImageBuffer(b)!) }
    /// The screen at `t`: the recorded frame nearest to it, sharp. Where the recorder missed a tenth of a second
    /// of a movement, a mix of the two around it, so the movement goes on. A longer gap is a screen at rest.
    private func moment(_ t: Double) -> CIImage {
        while time(next) <= t { current = next; next = after() }
        let a = time(current), b = time(next)
        guard let next, b - a < 0.4, t > a else { return picture(current!) }
        if b - a < 0.05 { return picture(t - a < b - t ? current! : next) }
        return picture(current!).dissolved(to: picture(next), (t - a) / (b - a))
    }
    func frame(at t: Double) -> CIImage {
        if reader == nil || time(current) > t + 0.002 { open(at: t) }
        // The recording's white is 253; on a white page it has to be 255.
        let g = 255.0 / 253
        return moment(t)
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: g, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: g, z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0, z: 255.0 / 252, w: 0)])
            .applyingFilter("CIColorClamp")
    }
}

// MARK: Pictures

func bitmap(_ w: Double, _ h: Double, _ draw: (CGContext) -> Void) -> CIImage {
    let cg = CGContext(data: nil, width: Int(w.rounded(.up)), height: Int(h.rounded(.up)), bitsPerComponent: 8, bytesPerRow: 0,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
    draw(cg)
    NSGraphicsContext.restoreGraphicsState()
    return CIImage(cgImage: cg.makeImage()!, options: [.colorSpace: NSNull()])
}

/// The phone around a 1320 × 2868 screen, with a hole for the screen. Same drawing as on the App Store pages.
enum Phone {
    static let screen = CGSize(width: 1320, height: 2868)
    static let band = 11.0, border = 40.0, buttons = 14.0, pad = 20.0
    static let width = 1320 + 2 * (band + border), height = 2868 + 2 * (band + border)
    static let radius = 1320 * 0.142
    static func body(dark: Bool) -> CIImage {
        bitmap(width + 2 * pad, height + 2 * pad) { cg in
            let phone = NSRect(x: pad, y: pad, width: width, height: height)
            let metal = dark ? NSColor(white: 0.30, alpha: 1) : NSColor(white: 0.72, alpha: 1)
            let edge = dark ? NSColor(white: 0.42, alpha: 1) : NSColor(white: 0.60, alpha: 1)
            metal.setFill()
            for (top, length) in [(0.185, 0.045), (0.265, 0.085), (0.375, 0.085)] {
                NSBezierPath(roundedRect: NSRect(x: phone.minX - buttons + 3, y: phone.maxY - height * (top + length), width: buttons + 6, height: height * length), xRadius: 6, yRadius: 6).fill()
            }
            for (top, length) in [(0.30, 0.13), (0.62, 0.075)] {
                NSBezierPath(roundedRect: NSRect(x: phone.maxX - 9, y: phone.maxY - height * (top + length), width: buttons + 6, height: height * length), xRadius: 6, yRadius: 6).fill()
            }
            let outer = NSBezierPath(roundedRect: phone, xRadius: radius + band + border, yRadius: radius + band + border)
            metal.setFill(); outer.fill(); edge.setStroke(); outer.lineWidth = 3; outer.stroke()
            NSColor.black.setFill()
            NSBezierPath(roundedRect: phone.insetBy(dx: band, dy: band), xRadius: radius + border, yRadius: radius + border).fill()
            cg.setBlendMode(.clear)
            NSBezierPath(roundedRect: phone.insetBy(dx: band + border, dy: band + border), xRadius: radius, yRadius: radius).fill()
        }
    }
    static let light = body(dark: false), dark = body(dark: true)
    static let mask = bitmap(1320, 2868) { _ in
        NSColor.white.setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 1320, height: 2868).insetBy(dx: -1, dy: -1), xRadius: radius, yRadius: radius).fill()
    }
}

extension CIImage {
    func faded(_ a: Double) -> CIImage {
        a >= 0.999 ? self : applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: a)])
    }
    func moved(_ x: Double, _ y: Double) -> CIImage { transformed(by: CGAffineTransform(translationX: x, y: y)) }
    func scaled(_ s: Double) -> CIImage { transformed(by: CGAffineTransform(scaleX: s, y: s), highQualityDownsample: true) }
    /// `b` over this picture's place, `k` from 0 to 1.
    func dissolved(to b: CIImage, _ k: Double) -> CIImage {
        k <= 0 ? self : k >= 1 ? b : applyingFilter("CIDissolveTransition", parameters: ["inputTargetImage": b, "inputTime": k])
    }
}

// MARK: Type

func newYork(_ size: Double, _ weight: NSFont.Weight = .regular, italic: Bool = false) -> NSFont {
    var d = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor.withDesign(.serif)!
    if italic { d = d.withSymbolicTraits(.italic) }
    return NSFont(descriptor: d, size: size)!
}
func playfair(_ size: Double) -> NSFont { NSFont(name: "PlayfairDisplay-Regular", size: size)! }

/// A block of type, set once. `height` excludes the padding.
struct Block { let image: CIImage, width: Double, height: Double
    static let pad = 60.0 }

func type(_ string: String, _ font: NSFont, white: Double, kern: Double = 0) -> Block {
    let s = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: NSColor(white: white, alpha: 1), .kern: kern]), size = s.size()
    return Block(image: bitmap(size.width + 2 * Block.pad, size.height + 2 * Block.pad) { _ in s.draw(at: NSPoint(x: Block.pad, y: Block.pad)) }, width: size.width, height: size.height)
}

extension Block {
    /// This drawing with its centre at `x`, `y`, `size` units high.
    func placed(_ x: Double, _ y: Double, height size: Double, alpha: Double = 1, over page: CIImage) -> CIImage {
        guard alpha > 0.003 else { return page }
        let k = size / height * S
        return image.moved(-(width / 2 + Block.pad), -(height / 2 + Block.pad)).transformed(by: CGAffineTransform(scaleX: k, y: k), highQualityDownsample: true)
            .moved(x * S, (H - y) * S).faded(alpha).composited(over: page)
    }
    func scaled(to size: Double) -> Block {
        let k = size / height
        return Block(image: image.moved(-Block.pad, -Block.pad).transformed(by: CGAffineTransform(scaleX: k, y: k), highQualityDownsample: true).moved(Block.pad, Block.pad), width: width * k, height: size)
    }
    /// A line that slides up from behind its own lower edge at `from` and leaves behind the upper one at `to`.
    /// `x`, `y` is its upper left corner.
    func revealed(_ x: Double, _ y: Double, t: Double, from: Double, to: Double, alpha: Double = 1, over page: CIImage) -> CIImage {
        guard t > from, t < to + 0.34 else { return page }
        let away = pow(clamp((t - to) / 0.34), 2.2), drop = (1 - settle((t - from) / 0.85)) * (height + 24) - away * (height + 24)
        let window = CGRect(x: (x - Block.pad) * S, y: (H - y - height - 12) * S, width: (width + 2 * Block.pad) * S, height: (height + 24) * S)
        return image.moved(x - Block.pad, H - y - height - Block.pad - drop).transformed(by: CGAffineTransform(scaleX: S, y: S)).cropped(to: window).faded(alpha).composited(over: page)
    }
}

/// Label, headline and a line or two of text; their lines come one after another.
final class Caption {
    let start: Double, end: Double, x: Double
    let lines: [(block: Block, y: Double, delay: Double)]
    init(_ label: String, _ headline: [String], _ text: [String], from start: Double, to end: Double, x: Double, dark: Bool) {
        let ink = dark ? 1.0 : 0.0, quiet = dark ? 0.55 : 0.43
        var list: [(block: Block, y: Double, delay: Double)] = [], y = 700.0, delay = 0.0
        if !label.isEmpty { list.append((type(label, newYork(64, .semibold), white: quiet), y, delay)); delay += 0.07 }
        y += 104
        for h in headline { list.append((type(h, playfair(180), white: ink, kern: -1.6), y, delay)); y += 216; delay += 0.08 }
        y += 60
        for s in text { list.append((type(s, newYork(72), white: quiet), y, delay)); y += 94; delay += 0.06 }
        lines = list; self.start = start; self.end = end; self.x = x
    }
    func draw(at t: Double, over page: CIImage) -> CIImage {
        guard t > start, t < end + 0.5 else { return page }
        return lines.reduce(page) { page, l in l.block.revealed(x, l.y, t: t, from: start + l.delay, to: end + l.delay * 0.3, over: page) }
    }
}
