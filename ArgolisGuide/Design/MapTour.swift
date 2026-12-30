#if DEBUG || MAP_TOUR
import MapKit
import QuartzCore
import SwiftUI

/// A fixed flight over the map, for measuring how smoothly it runs: launch with `-mapTour`.
/// The same zooms and pans every time, so two builds can be compared by numbers rather than by eye.
/// At the end it prints frame statistics and the time spent laying out the pins.
/// Debug builds, and release builds made with `SWIFT_ACTIVE_COMPILATION_CONDITIONS=MAP_TOUR`;
/// never in the App Store build.
enum MapTour {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-mapTour")

    private struct Step {
        let latitude: Double, longitude: Double, span: Double, seconds: Double
    }

    /// Into Mycenae and out, into Tiryns and out to all Greece, back, then a pan to Epidaurus and back.
    private static let steps = [
        Step(latitude: 37.731, longitude: 22.756, span: 0.012, seconds: 2.5),
        Step(latitude: 37.63, longitude: 22.80, span: 0.5, seconds: 2.5),
        Step(latitude: 37.600, longitude: 22.800, span: 0.02, seconds: 2.5),
        Step(latitude: 38.2, longitude: 23.2, span: 6, seconds: 3),
        Step(latitude: 37.63, longitude: 22.80, span: 0.5, seconds: 3),
        Step(latitude: 37.60, longitude: 23.07, span: 0.3, seconds: 1.5),
        Step(latitude: 37.63, longitude: 22.80, span: 0.3, seconds: 1.5),
    ]

    static func run(_ position: Binding<MapCameraPosition>) async {
        // Let the first tiles and pins settle.
        try? await Task.sleep(for: .seconds(3))
        let monitor = FrameMonitor()
        LayoutClock.reset()
        monitor.start()
        for step in steps {
            let region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: step.latitude, longitude: step.longitude),
                span: MKCoordinateSpan(latitudeDelta: step.span * 0.8, longitudeDelta: step.span))
            withAnimation(.easeInOut(duration: step.seconds)) { position.wrappedValue = .region(region) }
            try? await Task.sleep(for: .seconds(step.seconds + 0.5))
        }
        monitor.stop()
        print("MAPTOUR " + monitor.report + " | " + LayoutClock.report)
        // On a device the console is a pipe: without a flush the line can be lost when the app is closed.
        fflush(stdout)
    }
}

/// Time spent in `GuideMap.updateLayout()` during a tour.
enum LayoutClock {
    private static var total = Duration.zero
    private static var longest = Duration.zero
    private static var count = 0

    static func reset() { total = .zero; longest = .zero; count = 0 }

    static func measure<T>(_ work: () -> T) -> T {
        guard MapTour.isOn else { return work() }
        let start = ContinuousClock.now
        let result = work()
        let spent = ContinuousClock.now - start
        total += spent
        longest = max(longest, spent)
        count += 1
        return result
    }

    static var report: String {
        let ms = { (d: Duration) in String(format: "%.2f", Double(d.components.attoseconds) / 1e15 + Double(d.components.seconds) * 1000) }
        return "layouts \(count), total \(ms(total)) ms, longest \(ms(longest)) ms"
    }
}

/// Counts frames that came late: a frame is a hitch when it took more than one and a half frame times.
final class FrameMonitor: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var began: CFTimeInterval = 0
    private var frames = 0
    private var hitches = 0
    private var hitchTime: CFTimeInterval = 0
    private var longest: CFTimeInterval = 0
    private var budget: CFTimeInterval = 1.0 / 60

    func start() {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        defer { last = link.timestamp }
        budget = link.targetTimestamp - link.timestamp
        guard last > 0 else { began = link.timestamp; return }
        let frame = link.timestamp - last
        frames += 1
        longest = max(longest, frame)
        if frame > budget * 1.5 {
            hitches += 1
            hitchTime += frame - budget
        }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    var report: String {
        let seconds = max(last - began, 0.001)
        return String(format: "%.1f s, %d frames (%.0f fps, budget %.1f ms), hitches %d, hitch time %.0f ms (%.1f ms/s), longest frame %.0f ms",
                      seconds, frames, Double(frames) / seconds, budget * 1000, hitches, hitchTime * 1000,
                      hitchTime * 1000 / seconds, longest * 1000)
    }
}
#endif
