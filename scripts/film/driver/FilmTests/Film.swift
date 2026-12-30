import XCTest

/// Drives the installed app for the film: taps, flicks and pinches with pauses, and tells the host
/// when to record through files in `sync`.
final class Film: XCTestCase {
    static let sync = (ProcessInfo.processInfo.environment["FILM_SYNC"] ?? "/tmp/wanax-film") + "/"
    let app = XCUIApplication(bundleIdentifier: "app.wanax.guide")
    var take = ""
    var t0 = Date()

    var rolling = false
    override func setUp() { continueAfterFailure = false }
    /// A take that failed half-way still stops its recording, so the next one starts clean.
    override func tearDown() { if rolling { cut() } }

    func launch(_ scene: String?, lang: String = "en") {
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(\(lang))", "-AppleLocale", "\(lang)_GR"] + (scene.map { ["-screenshot", $0] } ?? [])
        app.launch()
    }
    func put(_ file: String, _ text: String = "") { try? text.write(toFile: Self.sync + file, atomically: true, encoding: .utf8) }
    func wait(for file: String) {
        for _ in 0..<200 { if FileManager.default.fileExists(atPath: Self.sync + file) { return }; usleep(50_000) }
        XCTFail("no \(file)")
    }
    /// The host starts recording and answers with a file holding the moment it began.
    func roll(_ name: String) {
        take = name
        try? FileManager.default.removeItem(atPath: Self.sync + name + ".on")
        try? FileManager.default.removeItem(atPath: Self.sync + name + ".off")
        put("start", name); rolling = true
        wait(for: name + ".on")
        if let s = try? String(contentsOfFile: Self.sync + name + ".on", encoding: .utf8), let v = Double(s.trimmingCharacters(in: .whitespacesAndNewlines)) { t0 = Date(timeIntervalSince1970: v) }
        marks = []
    }
    var marks: [String] = []
    func mark(_ s: String) { marks.append(String(format: "%7.2f  %@", Date().timeIntervalSince(t0), s)); put(take + ".marks", marks.joined(separator: "\n") + "\n") }
    func cut() { rolling = false; mark("cut"); put("stop"); wait(for: take + ".off") }
    /// A still kept next to the marks, to see where a take stood.
    func shot(_ name: String) { try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: Self.sync + name + ".png")) }
    func rest(_ s: Double) { Thread.sleep(forTimeInterval: s) }

    let screen = CGSize(width: 440, height: 956)          // iPhone 18 Pro Max, in points

    func tap(_ p: CGPoint, _ note: String) {
        mark(String(format: "tap %@ %.0f %.0f", note, p.x, p.y))
        XCTAssertTrue(Touch.play([[[p.x, p.y, 0], [p.x, p.y, 0.07]].map { $0.map { NSNumber(value: Double($0)) } }]), note)
    }
    /// The element is looked up while the screen is still; the touch itself needs no look.
    func tap(_ e: XCUIElement, _ note: String, up: Double = 0) {
        XCTAssertTrue(e.waitForExistence(timeout: 8), note)
        let f = e.frame; tap(CGPoint(x: f.midX, y: f.midY - up), note)
    }
    /// Two fingers coming together on the map, from all over the screen: out of the Argolid to all of Greece.
    func pinchOut(seconds: Double) {
        mark("pinch")
        func point(_ y: Double, _ t: Double) -> [NSNumber] { [220, NSNumber(value: y), NSNumber(value: t)] }
        XCTAssertTrue(Touch.play([[point(190, 0), point(430, seconds), point(430, seconds + 0.4)],
                                  [point(770, 0), point(510, seconds), point(510, seconds + 0.4)]]), "pinch")
        mark("pinch end")
    }
    /// An even, slow drag with a stop at the end, so the page does not run on by itself. In screen fractions.
    /// Down the left margin of the page, where there is nothing to press: neither a card nor the map of a plan.
    func drag(y: Double, to end: Double, seconds: Double = 12, stop: Bool = true) { drag(from: CGPoint(x: 0.035, y: y), to: CGPoint(x: 0.035, y: end), seconds, stop) }
    func dragSheet(y: Double, to end: Double, seconds: Double) { drag(from: CGPoint(x: 0.5, y: y), to: CGPoint(x: 0.5, y: end), seconds, false) }
    func drag(x: Double, to end: Double, y: Double, seconds: Double = 9) { drag(from: CGPoint(x: x, y: y), to: CGPoint(x: end, y: y), seconds, true) }
    private func drag(from a: CGPoint, to b: CGPoint, _ seconds: Double, _ stop: Bool) {
        mark("drag")
        // The system fills in the points between the two ends.
        func point(_ p: CGPoint, _ t: Double) -> [NSNumber] { [NSNumber(value: Double(p.x * screen.width)), NSNumber(value: Double(p.y * screen.height)), NSNumber(value: t)] }
        let path = [point(a, 0), point(b, seconds)] + (stop ? [point(b, seconds + 0.4)] : [])
        XCTAssertTrue(Touch.play([path]), "drag"); mark("drag end")
    }
}
