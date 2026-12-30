import AppKit
import AVFoundation
import CoreImage
import VideoToolbox

// film out.mov S fps [t0 t1]      renders the film
// film still prefix S t1 t2 …     writes single frames
// film cues out.json              the sounds and their moments, for sound.swift
// film joins                      where the page jumps between two pieces of the film, in pixels of the phone
CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: repo + "ArgolisGuide/Resources/Fonts/PlayfairDisplay-Variable.ttf") as CFURL, .process, nil)
let args = CommandLine.arguments
let S = args[1] == "cues" || args[1] == "joins" ? 1 : Double(args[args[1] == "still" ? 3 : 2])!
let context = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull(), .cacheIntermediates: false])
let pageRect = CGRect(x: 0, y: 0, width: W * S, height: H * S)

func grey(_ v: Double) -> CIImage { CIImage(color: CIColor(red: v, green: v, blue: v)).cropped(to: pageRect) }
func progress(_ t: Double, _ at: Double, _ over: Double) -> Double { clamp((t - at) / over) }

func pose(at t: Double) -> Pose {
    moves.dropFirst().reduce(moves[0].pose) { p, m in t > m.at ? p.to(m.pose, glide((t - m.at) / m.over)) : p }
}
/// The page turns dark together with the app on it.
func darkness(at t: Double) -> Double { smooth((t - darkFrom) / 0.5) }

struct Shot { let start: Double, pieces: [Piece], key: String
    func screen(at t: Double) -> CIImage {
        var s = max(0, t - start), i = 0
        while i < pieces.count - 1, s >= pieces[i].seconds - 0.001 { s -= pieces[i].seconds; i += 1 }
        return Take.named(key + "\(i)", pieces[i].take).frame(at: pieces[i].source(s))
    }
}

func screen(at t: Double) -> CIImage {
    let i = shots.lastIndex { t >= $0.start - 0.004 }!
    // The app's own fade from its launch screen, the only one in the film.
    if i == 1, t < openAt + 0.4 { return shots[0].screen(at: t).dissolved(to: shots[1].screen(at: t), smooth((t - openAt) / 0.4)) }
    if i > 0 { for k in shots[i - 1].pieces.indices { Take.close(shots[i - 1].key + "\(k)") } }
    return shots[i].screen(at: t)
}

func phone(_ screen: CIImage, pose p: Pose, dark: Double) -> CIImage {
    let k = p.height / Phone.height * S
    let shown = screen.applyingFilter("CIBlendWithAlphaMask", parameters: ["inputBackgroundImage": CIImage.empty(), "inputMaskImage": Phone.mask])
        .moved(Phone.pad + Phone.band + Phone.border, Phone.pad + Phone.band + Phone.border)
    let w = (Phone.width + 2 * Phone.pad) * k, h = (Phone.height + 2 * Phone.pad) * k
    return Phone.light.dissolved(to: Phone.dark, dark).composited(over: shown).scaled(k).moved(p.x * S - w / 2, (H - p.y) * S - h / 2)
}

func page(at t: Double) -> CIImage {
    let dark = darkness(at: t), a = phoneAlpha(t)
    var page = grey(1 - dark)
    if a > 0.002, t < cardAt + 1 { page = phone(screen(at: t), pose: pose(at: t), dark: dark).faded(a).composited(over: page) }
    for c in captions { page = c.draw(at: t, over: page) }
    return ending(t, opening(t, page)).cropped(to: pageRect)
}

if args[1] == "cues" { try! JSONEncoder().encode(score()).write(to: URL(fileURLWithPath: args[2])); exit(0) }
if args[1] == "joins" {
    // Every row of the screen as a few averages: enough to find how far a page stands from where it stood.
    let w = 1320, h = 2868, bands = 12
    func rows(_ image: CIImage) -> [Float] {
        var g = [UInt8](repeating: 0, count: w * h), out = [Float](repeating: 0, count: h * bands)
        context.render(image, toBitmap: &g, rowBytes: w, bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .R8, colorSpace: nil)
        for y in 0..<h { for b in 0..<bands { var n = 0; for x in stride(from: b * 110, to: (b + 1) * 110, by: 2) { n += Int(g[y * w + x]) }; out[y * bands + b] = Float(n) / 55 } }
        return out
    }
    func away(_ a: [Float], _ b: [Float], _ shift: Int) -> Float {
        var n: Float = 0
        for y in stride(from: 700, to: 2200, by: 2) { for x in 0..<bands { n += abs(a[y * bands + x] - b[(y + shift) * bands + x]) } }
        return n / Float(750 * bands)
    }
    /// The take is opened at the moment itself: playing it through takes a minute.
    func rows(_ take: String, _ t: Double) -> [Float] { autoreleasepool { defer { Take.close("joins") }; return rows(Take.named("joins", take).frame(at: t)) } }
    var last: (rows: [Float], name: String)?, bad = 0
    for (i, scene) in scenes.enumerated() {
        var t = starts[i]
        for (n, p) in scene.pieces.enumerated() {
            for (k, part) in p.parts.enumerated() {
                let first = rows(p.take, part.0)
                if let last {
                    let best = (-400...400).min { away(last.rows, first, $0) + Float(abs($0)) * 0.0001 < away(last.rows, first, $1) + Float(abs($1)) * 0.0001 }!
                    let still = away(last.rows, first, 0), moved = away(last.rows, first, best)
                    if best != 0 || still > 1.5 { bad += 1; print(String(format: "%6.2f  %@ %d.%d after %@: %+d px, difference %.2f, as it stands %.2f", t, scene.name, n, k, last.name, best, moved, still)) }
                }
                last = (rows(p.take, part.1), "\(scene.name) \(n).\(k)")
            }
            t += p.seconds
        }
        fflush(stdout)
    }
    print(bad, "joins where the picture differs"); exit(0)
}
if args[1] == "still" {
    for (i, s) in scenes.enumerated() { print(s.name, String(format: "%.2f", starts[i])) }; print("card", cardAt, "end", endAt, "length", filmLength)
    for s in args[4...] {
        let t = Double(s)!
        let cg = context.createCGImage(page(at: t), from: pageRect, format: .BGRA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)!
        try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2] + String(format: "%06.2f", t) + ".png"))
    }
    exit(0)
}

let fps = Int32(args[3])!, from = args.count > 5 ? Double(args[4])! : 0, to = args.count > 5 ? Double(args[5])! : filmLength
let url = URL(fileURLWithPath: args[1])
try? FileManager.default.removeItem(at: url)
let writer = try! AVAssetWriter(outputURL: url, fileType: .mp4)
let big = S > 0.9
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: big ? AVVideoCodecType.hevc : AVVideoCodecType.h264, AVVideoWidthKey: Int(W * S), AVVideoHeightKey: Int(H * S),
    AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: big ? 28_000_000 : 12_000_000, AVVideoExpectedSourceFrameRateKey: Int(fps), AVVideoMaxKeyFrameIntervalKey: Int(fps) * 2]])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: Int(W * S), kCVPixelBufferHeightKey as String: Int(H * S),
    kCVPixelBufferMetalCompatibilityKey as String: true])
writer.shouldOptimizeForNetworkUse = true
writer.add(input); writer.startWriting(); writer.startSession(atSourceTime: .zero)
let count = Int((to - from) * Double(fps)), began = Date()
for i in 0..<count {
    autoreleasepool {
        while !input.isReadyForMoreMediaData { usleep(1000) }
        var b: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &b)
        context.render(page(at: from + Double(i) / Double(fps)), to: b!, bounds: pageRect, colorSpace: nil)
        adaptor.append(b!, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps))
        if i % 600 == 599 { print(i + 1, "/", count, String(format: "%.0f s", Date().timeIntervalSince(began))); fflush(stdout) }
    }
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
print(writer.status == .completed ? "done" : "failed \(String(describing: writer.error))", String(format: "%.0f s", Date().timeIntervalSince(began)))
