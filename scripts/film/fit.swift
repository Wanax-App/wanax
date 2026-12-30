// fit folder take … : where every drag of a take really begins and ends.
// A drag is marked when the finger goes down and when it lifts; the page starts a little later, and at the end it
// may spring back. So the screen at rest before and after the drag is looked for among the frames of the drag: the
// first frame that moves, and the frame where the page first stands as it will stand in the end. Written to
// <take>.fit as «start end» for each drag, read by cut.swift.
import AVFoundation
import CoreImage

let context = CIContext(options: [.workingColorSpace: NSNull()])
let w = 165, h = 358
typealias Small = [UInt8]
/// The body of the page without its bars and the scroll indicator, or the band of period chips on the map.
enum Area { case body, chips
    var rows: Range<Int> { self == .body ? 48..<300 : 22..<43 }
    var columns: Range<Int> { 10..<150 }
}
func difference(_ a: Small, _ b: Small, _ area: Area) -> Double {
    var sum = 0
    for y in area.rows { for x in area.columns { let i = y * w + x; sum += abs(Int(a[i]) - Int(b[i])) } }
    return Double(sum) / Double(area.rows.count * area.columns.count)
}

setbuf(stdout, nil)
let sem = DispatchSemaphore(value: 0)
Task {
    let folder = CommandLine.arguments[1]
    for take in CommandLine.arguments.dropFirst(2) {
        // A read can be interrupted; it is simply tried again.
        var text: String?
        while text == nil { text = try? String(contentsOf: URL(fileURLWithPath: "\(folder)/\(take).marks"), encoding: .utf8) }
        let marks = text!.split(separator: "\n").map { line -> (Double, String) in
            let p = line.split(separator: " ", maxSplits: 1); return (Double(p[0])!, p[1].trimmingCharacters(in: .whitespaces)) }
        let drags = marks.indices.filter { marks[$0].1 == "drag" }.map { (down: marks[$0].0, up: marks[$0 + 1].0, next: marks[$0 + 2].0) }
        let asset = AVURLAsset(url: URL(fileURLWithPath: "\(folder)/\(take).mov")), track = try! await asset.loadTracks(withMediaType: .video)[0]
        func open(_ from: Double) -> (AVAssetReader, AVAssetReaderTrackOutput) {
            let reader = try! AVAssetReader(asset: asset), output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            reader.timeRange = CMTimeRange(start: CMTime(seconds: from, preferredTimescale: 60000), duration: .positiveInfinity)
            reader.add(output); reader.startReading(); return (reader, output)
        }
        var (reader, output) = open(0), clock = 0.0
        /// The next frame. The decoder of a busy Mac gives up now and then; it goes on from where it was.
        func next() -> CMSampleBuffer? {
            while true {
                if let b = output.copyNextSampleBuffer() { let t = CMSampleBufferGetPresentationTimeStamp(b).seconds; if t <= clock, clock > 0 { continue }; clock = t; return b }
                guard reader.status == .failed else { return nil }
                print(take, "decoder stopped at", clock); (reader, output) = open(clock)
            }
        }
        var frames: [(t: Double, small: Small)] = [], done: [String] = [], n = 0
        while n < drags.count { autoreleasepool {
            let d = drags[n], buffer = next(), t = buffer.map { CMSampleBufferGetPresentationTimeStamp($0).seconds } ?? .infinity
            if t < d.next - 0.04 {
                guard let px = CMSampleBufferGetImageBuffer(buffer!) else { return }
                var g = Small(repeating: 0, count: w * h)
                context.render(CIImage(cvPixelBuffer: px).transformed(by: CGAffineTransform(scaleX: Double(w) / 1320, y: Double(h) / 2868)), toBitmap: &g, rowBytes: w, bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .R8, colorSpace: nil)
                // Before the drag only the last frame matters: the screen at rest.
                if t < d.down { frames = [(t, g)] } else { frames.append((t, g)) }
                return
            }
            let before = frames.first!.small, after = frames.last!.small
            let area: Area = difference(before, after, .chips) > 4 * difference(before, after, .body) ? .chips : .body
            let moves = frames.first { $0.t > d.down && difference($0.small, before, area) >= 0.25 }?.t ?? d.down, start = moves - 0.01
            let inside = frames.filter { $0.t > start && $0.t <= d.up }, scores = inside.map { difference($0.small, after, area) }, best = scores.min() ?? 0
            let end = zip(inside, scores).first { $0.1 <= best + 0.15 }?.0.t ?? d.up
            done.append(String(format: "%.3f %.3f", start, end))
            print(take, n, String(format: "%.2f–%.2f → %.2f–%.2f, off by %.2f", d.down, d.up, start, end, best), area)
            if let last = frames.last { frames = [last] }
            n += 1
            if let px = buffer.flatMap(CMSampleBufferGetImageBuffer) {
                var g = Small(repeating: 0, count: w * h)
                context.render(CIImage(cvPixelBuffer: px).transformed(by: CGAffineTransform(scaleX: Double(w) / 1320, y: Double(h) / 2868)), toBitmap: &g, rowBytes: w, bounds: CGRect(x: 0, y: 0, width: w, height: h), format: .R8, colorSpace: nil)
                frames.append((t, g))
                if n < drags.count, t < drags[n].down { frames = [(t, g)] }
            }
        } }
        try! (done.joined(separator: "\n") + "\n").write(toFile: "\(folder)/\(take).fit", atomically: true, encoding: .utf8)
    }
    sem.signal()
}
sem.wait()
