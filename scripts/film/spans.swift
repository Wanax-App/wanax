// spans take.mov … : when something moves in a take, for choosing the pieces in cut.swift.
// Looks at the middle of the screen only, without the bars, the scroll indicator and the edges, and prints
// for every movement: start–end in seconds, the number of frames, the longest pause and the total change.
import AVFoundation
import CoreImage

let context = CIContext(options: [.workingColorSpace: NSNull()])
let size = CGSize(width: 165, height: 358), area = (x: 12..<145, y: 50..<300)

let sem = DispatchSemaphore(value: 0)
Task {
    for path in CommandLine.arguments.dropFirst() {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        let track = try! await asset.loadTracks(withMediaType: .video)[0]
        let reader = try! AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        reader.add(output); reader.startReading()
        var all: [Double] = [], last: [UInt8] = [], moves: [(t: Double, before: Double, change: Double)] = [], clock = 0.0
        while let s = output.copyNextSampleBuffer() {
            guard let px = CMSampleBufferGetImageBuffer(s) else { continue }
            let t = CMSampleBufferGetPresentationTimeStamp(s).seconds
            var g = [UInt8](repeating: 0, count: Int(size.width * size.height) * 4)
            let small = CIImage(cvPixelBuffer: px).transformed(by: CGAffineTransform(scaleX: size.width / 1320, y: size.height / 2868))
            context.render(small, toBitmap: &g, rowBytes: Int(size.width) * 4, bounds: CGRect(origin: .zero, size: size), format: .BGRA8, colorSpace: nil)
            if !last.isEmpty {
                var sum = 0
                for y in area.y { for x in area.x { let i = (y * Int(size.width) + x) * 4 + 1; sum += abs(Int(g[i]) - Int(last[i])) } }
                let change = Double(sum) / Double(area.x.count * area.y.count)
                if change > 0.06 { moves.append((t, clock, change)) }
            }
            last = g; clock = t; all.append(t)
        }
        print("==", (path as NSString).lastPathComponent)
        var i = 0
        while i < moves.count {
            var j = i
            while j + 1 < moves.count, moves[j + 1].t - moves[j].t < 0.35 { j += 1 }
            if j - i > 4 {
                let inside = all.filter { $0 >= moves[i].before && $0 <= moves[j].t }
                let gaps = zip(inside, inside.dropFirst()).map { ($0, $1 - $0) }, long = gaps.filter { $0.1 > 0.07 }
                print(String(format: "%6.2f – %6.2f  %5.2f s  %4d frames  longest pause %3.0f ms  change %.0f", moves[i].before, moves[j].t, moves[j].t - moves[i].before, inside.count, (gaps.map { $0.1 }.max() ?? 0) * 1000, moves[i...j].reduce(0) { $0 + $1.change }),
                      long.isEmpty ? "" : "  pauses: " + long.map { String(format: "%.2f+%.0f", $0.0, $0.1 * 1000) }.joined(separator: " "))
            }
            i = j + 1
        }
    }
    sem.signal()
}
sem.wait()
