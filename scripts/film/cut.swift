import AppKit
import CoreImage

// MARK: The cut
//
// The film is one visit to the app without a break: a section ends because the reader taps a marker, a tab or
// the back button, and the app itself changes the screen. No dissolves and no cuts between sections.
// - Around the phone only two things move: the phone, which changes sides when a new part of the app begins and
//   comes closer for a detail, and the caption, whose lines slide out from behind an edge and back again.
// - The moments come from the .marks files the takes leave, so a sound falls on the very touch it belongs to.

let hero = 1960.0, near = 2900.0
let centre = Pose(x: 1920, y: 1080, height: hero)
enum Side { case right, left
    var phone: Double { self == .right ? 2790 : 1050 }
    var text: Double { self == .right ? 300 : 1960 }
    var far: Pose { Pose(x: phone, y: 1080, height: hero) }
    func close(_ y: Double) -> Pose { Pose(x: phone, y: y, height: near) }
}

/// The times written down while a take was shot.
struct Marks { let take: String, lines: [(t: Double, text: String)], fits: [(Double, Double)]
    init(_ take: String) {
        var list: [(t: Double, text: String)] = []
        for line in try! String(contentsOfFile: takes + take + ".marks", encoding: .utf8).split(separator: "\n") {
            let words = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            list.append((t: Double(words[0])!, text: words[1].trimmingCharacters(in: .whitespaces)))
        }
        self.take = take; lines = list
        fits = (try? String(contentsOfFile: takes + take + ".fit", encoding: .utf8))?.split(separator: "\n").map { let p = $0.split(separator: " "); return (Double(p[0])!, Double(p[1])!) } ?? []
    }
    func at(_ text: String) -> Double { lines.first { $0.text == text || $0.text.hasPrefix(text + " ") }!.t }
    /// The drags between two marks, from the first frame that moves to the one where the page stands as it will stay.
    func drags(after a: String, before b: String) -> [(Double, Double)] {
        let from = at(a), to = b.isEmpty ? .infinity : at(b), all = lines.filter { $0.text == "drag" }
        return zip(all, fits).filter { $0.0.t > from && $0.0.t < to }.map { $0.1 }
    }
}
let atlas = Marks("atlas"), library = Marks("library"), places = Marks("places")

struct Sound {
    var after = 0.0
    let kind: String
    var length = 0.0, level = 0.0, pan = 0.0
}
extension Marks {
    /// The answer of the app to a tap, shot ten times slower: `seconds` of the take at ten times the speed or near it.
    func tap(_ name: String, _ seconds: Double, rate: Double = 10, _ more: [Sound] = []) -> Piece {
        let t = at("tap " + name) + 0.04
        return Piece(take: take, parts: [(t, t + seconds)], seconds: seconds / rate, sounds: [Sound(kind: "tap")] + more)
    }
    /// Opening a page: the tap and the page coming in.
    func push(_ name: String) -> Piece { tap(name, 7.4) }
    func back(_ n: Int) -> Piece {
        let t = lines.filter { $0.text.hasPrefix("tap back") }[n].t + 0.04
        return Piece(take: take, parts: [(t, t + 7)], seconds: 0.7, sounds: [Sound(kind: "tap")])
    }
    /// Markers flying apart as the map closes in.
    func zoom(_ name: String, _ seconds: Double, rate: Double = 7) -> Piece {
        let s = seconds / rate; return tap(name, seconds, rate: rate, [Sound(after: s * 0.42, kind: "burst", length: s * 0.4)])
    }
    /// One flick over everything the finger dragged between two marks.
    func flick(_ parts: [(Double, Double)], _ seconds: Double) -> Piece {
        Piece(take: take, parts: parts, seconds: seconds, curve: .flick)
    }
    func rest(_ t: Double, _ seconds: Double) -> Piece { Piece(take: take, parts: [(t, t)], seconds: seconds) }
    /// The page left where the last flick brought it. Not a later moment of the drag: the finger may have pulled
    /// the page past its end by then, and the page would jump.
    func hold(_ drags: [(Double, Double)], _ seconds: Double) -> Piece { rest(drags.last!.1, seconds) }
}

struct Scene { let name: String, label: String, headline: [String], text: [String], side: Side, camera: [(Double, Pose)], pieces: [Piece]
    var length: Double { pieces.reduce(0) { $0 + $1.seconds } } }

let scenes: [Scene] = {
    var s: [Scene] = []
    let a = atlas, l = library, p = places
    func drag(_ m: Marks, _ from: String, _ to: String) -> [(Double, Double)] { m.drags(after: from, before: to) }
    let pinch = a.at("pinch")
    s.append(Scene(name: "map", label: "Map", headline: ["The Mycenaean", "world on one map"], text: ["185 sites and museums in Greece", "and western Anatolia."], side: .right, camera: [(0.1, Side.right.far)], pieces: [
        a.rest(pinch - 0.2, 0.6),
        Piece(take: "atlas", parts: [(pinch + 0.2, pinch + 16.5)], seconds: 2.5, curve: .flick, sounds: [Sound(after: 1.1, kind: "burst", length: 0.8, level: -3)]),
        a.rest(a.at("tap group") - 0.2, 0.7), a.zoom("group", 12), a.rest(a.at("tap early") - 0.2, 0.2)]))

    let chips = drag(a, "tap early", "tap byzantium"), home = drag(a, "tap byzantium", "tap mycenaean")
    s.append(Scene(name: "periods", label: "Periods", headline: ["From the Bronze", "Age to Byzantium"], text: ["Pick a period and the map keeps only its sites."], side: .right, camera: [(0, Side.right.close(1440))], pieces: [
        a.rest(a.at("tap early") - 0.2, 0.75), a.tap("early", 6), a.rest(chips[0].0 - 0.4, 0.25), a.flick(chips, 0.95), a.rest(a.at("tap byzantium") - 0.1, 0.15),
        a.tap("byzantium", 6), a.rest(home[0].0 - 0.4, 0.4), a.flick(home, 0.8), a.rest(a.at("tap mycenaean") - 0.1, 0.15), a.tap("mycenaean", 6)]))

    let second = a.lines.contains { $0.text.hasPrefix("tap group 2") }
    s.append(Scene(name: "close", label: "Up close", headline: ["Every tomb,", "every gate"], text: ["A group of markers opens up as you zoom in."], side: .right, camera: [(0, Side.right.close(1080))], pieces: [
        a.rest(a.at("tap group 1") - 0.1, 0.45), a.zoom("group 1", 11.5, rate: 7.5)] + (second ? [a.rest(a.at("tap group 2") - 0.1, 0.2), a.zoom("group 2", 12, rate: 7.5)] : []) + [a.rest(a.at("tap pin") - 0.1, 0.35)]))

    let up = drag(a, "tap want", "tap tab Sites")
    s.append(Scene(name: "site", label: "Sites", headline: ["Scholarly texts", "with sources"], text: ["Excavations, dating and finds, with", "links to free copies of the literature."], side: .right, camera: [(0, Side.right.close(800)), (1.5, Side.right.close(1440))], pieces: [
        a.tap("pin", 7.5), a.rest(a.at("tap want") - 0.1, 0.45), a.tap("want", 4), a.rest(up[0].0 - 0.4, 0.15),
        Piece(take: "atlas", parts: [(up[0].0 - 0.15, up[0].0 + 8.2)], seconds: 1.15, curve: .flick), a.rest(up[1].0 - 0.5, 0.45),
        a.flick([up[1]], 1.35), a.rest(up[2].0 - 0.5, 0.3), a.flick([up[2]], 1.2), a.rest(up[3].0 - 0.5, 0.7),
        Piece(take: "atlas", parts: [(up[3].0 - 0.15, up[3].0 + 8)], seconds: 0.95, curve: .flick), a.rest(a.at("tap tab Sites") - 0.1, 0.1)]))

    let keys = a.lines.filter { $0.text.hasPrefix("tap key") }, typed = (keys.first!.t - 0.3, keys.last!.t + 1.2), typing = 2.1
    s.append(Scene(name: "search", label: "Search", headline: ["By name, type", "or region"], text: ["“Mycenae”, “tholos”, “Messenia”."], side: .left, camera: [(0, Side.left.far)], pieces: [
        a.tap("tab Sites", 5), a.rest(a.at("tap field") - 0.1, 0.65), a.tap("field", 6.5), a.rest(typed.0, 0.1),
        Piece(take: "atlas", parts: [typed], seconds: typing, sounds: keys.map { k in
            Sound(after: (k.t + 0.05 - typed.0) / (typed.1 - typed.0) * typing, kind: "key", pan: (Double(k.text.split(separator: " ")[3])! - 220) / 440 * 0.35) }),
        a.rest(a.at("tap result") - 0.1, 0.35), a.push("result"), a.rest(a.at("tap result") + 8.6, 0.35)]))

    // «Plan» and «Visiting» are the two stops of one long way down the page.
    let way = drag(a, "tap result", "tap directions"), half = way.indices.dropFirst().max { way[$0].0 - way[$0 - 1].1 < way[$1].0 - way[$1 - 1].1 }!
    let toPlan = Array(way[..<half]), toHours = Array(way[half...])
    s.append(Scene(name: "plan", label: "Plans", headline: ["Every feature,", "numbered"], text: ["Mycenae, Tiryns, Midea, Argos and Epidaurus."], side: .left, camera: [(0.2, Side.left.close(1440))], pieces: [
        a.flick(toPlan, 2.1), a.hold(toPlan, 1.5)]))
    s.append(Scene(name: "visit", label: "Visiting", headline: ["Opening hours", "and tickets"], text: ["By season, with free days. Directions", "open in Google Maps or Apple Maps."], side: .left, camera: [(0.9, Side.left.close(1240))], pieces: [
        a.flick(toHours, 2.2), a.hold(toHours, 1.0), a.tap("directions", 5.5), a.rest(a.at("tap directions") + 6.5, 0.9), a.tap("close", 4), a.rest(a.at("tap tab Map") - 0.1, 0.15)]))

    let dark = a.at("dark")
    s.append(Scene(name: "dark", label: "", headline: ["Light and dark"], text: [], side: .left, camera: [(0, Side.left.far)], pieces: [
        a.tap("tab Map", 4), a.rest(dark - 0.1, 0.55), Piece(take: "atlas", parts: [(dark + 0.15, dark + 6.5)], seconds: 0.65, sounds: [Sound(after: 0.05, kind: "dark")]), a.rest(a.at("tap tab Museums") - 0.1, 1.35)]))

    let hall = drag(l, "tap athens", "tap mask"), mask = drag(l, "tap mask", "tap tab Guide")
    s.append(Scene(name: "museums", label: "Museums", headline: ["From Athens", "to Crete"], text: ["74 exhibits in 14 museums,", "with findspots and dates."], side: .right, camera: [(0, Side.right.far), (4.0, Side.right.close(1440))], pieces: [
        a.tap("tab Museums", 5.5), l.rest(l.at("tap athens") - 0.2, 0.5), l.push("athens"), l.rest(hall[0].0 - 0.5, 0.25), l.flick(hall, 1.6), l.rest(l.at("tap mask") - 0.1, 0.3),
        l.push("mask"), l.rest(mask[0].0 - 0.5, 0.95), l.flick(mask, 1.3), l.rest(l.at("tap tab Guide") - 0.2, 0.5)]))

    let walk = drag(l, "tap route", "tap linear b"), signs = drag(l, "tap linear b", "tap chronology"), ages = drag(l, "tap chronology", "")
    s.append(Scene(name: "routes", label: "Routes", headline: ["Five day routes"], text: ["Numbered stops and the", "distances between them."], side: .left, camera: [(0, Side.left.far), (1.8, Side.left.close(1440))], pieces: [
        l.tap("tab Guide", 5), l.rest(l.at("tap route") - 0.2, 0.6), l.push("route"), l.rest(walk[0].0 - 0.5, 0.45), l.flick([walk[0]], 1.25), l.rest(walk[1].0 - 0.5, 0.25), l.flick([walk[1]], 1.2),
        l.hold(walk, 0.35), l.back(0)]))
    s.append(Scene(name: "signs", label: "Linear B", headline: ["The signs the", "palaces wrote with"], text: ["88 signs with their Bennett numbers."], side: .left, camera: [], pieces: [
        l.rest(l.at("tap linear b") - 0.2, 0.3), l.push("linear b"), l.rest(signs[0].0 - 0.5, 0.4), l.flick([signs[0]], 1.45), l.rest(signs[1].0 - 0.5, 0.2), l.flick([signs[1]], 1.45),
        l.hold(signs, 0.35), l.back(1)]))
    s.append(Scene(name: "chronology", label: "Chronology", headline: ["Sixteen periods,", "with dates"], text: ["From the Neolithic to Venice and the Ottomans."], side: .left, camera: [(0.2, Side.left.far)], pieces: [
        l.rest(l.at("tap chronology") - 0.2, 0.25), l.push("chronology"), l.rest(ages[0].0 - 0.5, 0.55), l.flick(ages, 1.15), l.hold(ages, 0.9)]))

    s.append(Scene(name: "places", label: "My places", headline: ["Where you’ve been", "and want to go"], text: ["Marks and folders, kept only on your phone."], side: .right, camera: [(0, Side.right.far)], pieces: [
        p.tap("tab Sites", 5.5), p.rest(p.at("tap my places") - 0.1, 0.35), p.push("my places"), p.rest(p.at("tap want") - 0.1, 0.75), p.tap("want", 6), p.rest(p.at("tap folders") - 0.1, 0.65), p.tap("folders", 6), p.rest(p.at("tap folder") - 0.1, 0.4),
        p.push("folder"), p.rest(p.at("tap folder") + 8, 1.2)]))
    return s
}()

// MARK: The clock

let beats = (wa: 0.6, na: 1.3, ka: 2.0, leave: 3.2, phone: 4.15)
let openAt = 5.0                                       // the launch screen gives way to the map
let starts: [Double] = scenes.reduce(into: [openAt]) { $0.append($0.last! + $1.length) }
let darkScene = scenes.firstIndex { $0.name == "dark" }!
let darkFrom = starts[darkScene] + scenes[darkScene].pieces[0].seconds + scenes[darkScene].pieces[1].seconds
let cardAt = starts[scenes.count], endAt = cardAt + 4.1, filmLength = endAt + 5.2

let shots: [Shot] = [Shot(start: 0, pieces: [Piece(take: "open", parts: [(2.4, 2.4)], seconds: openAt)], key: "logo")]
    + scenes.enumerated().map { Shot(start: starts[$0], pieces: $1.pieces, key: $1.name) }
let moves: [Move] = [Move(at: 0, pose: centre)] + scenes.enumerated().flatMap { i, s in s.camera.map { Move(at: starts[i] + $0.0, pose: $0.1) } }
    + [Move(at: cardAt - 0.05, pose: Pose(x: 2790, y: 3400, height: hero), over: 1.0)]
let captions: [Caption] = scenes.enumerated().map { i, s in
    let crosses = i == 0 || scenes[i - 1].side != s.side || s.name == "dark"
    let from = s.name == "dark" ? darkFrom + 0.3 : starts[i] + (crosses ? 0.62 : 0.3)
    let next = i + 1 < scenes.count && scenes[i + 1].name == "dark" ? starts[i + 1] : starts[i + 1] + 0.02
    return Caption(s.label, s.headline, s.text, from: from, to: next, x: s.side.text, dark: i >= darkScene)
}

// MARK: Opening and end

/// A line of type cut to its ink, so it can be placed by what is seen.
func ink(_ s: NSAttributedString) -> Block {
    let line = CTLineCreateWithAttributedString(s), box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    return Block(image: bitmap(box.width + 2 * Block.pad, box.height + 2 * Block.pad) { cg in
        cg.textPosition = CGPoint(x: Block.pad - box.minX, y: Block.pad - box.minY); CTLineDraw(line, cg)
    }, width: box.width, height: box.height)
}
func sign(_ s: String, white: Double) -> Block { ink(NSAttributedString(string: s, attributes: [.font: NSFont(name: "NotoSansLinearB-Regular", size: 1000)!, .foregroundColor: NSColor(white: white, alpha: 1)])) }
let wa = sign("\u{10037}", white: 0), na = sign("\u{10019}", white: 0), ka = sign("\u{1000F}", white: 0)
let readings = ["wa", "na", "ka"].map { type($0, newYork(76), white: 0.43) }

/// Where the sign stands on the launch screen inside the phone at `pose`: measured on the recording.
func launchSign(_ pose: Pose) -> (x: Double, y: Double, height: Double) {
    let k = pose.height / Phone.height
    return (pose.x + (659.5 - 660) * k, pose.y + (1331 - 1434) * k, 272 * k)
}
/// A sign struck like a drum: there at once, and settling.
func struck(_ t: Double, _ at: Double) -> (alpha: Double, size: Double) { (smooth((t - at) / 0.13), 1 + 0.06 * (1 - settle((t - at) / 0.7))) }

/// The king's title sign by sign, each on a beat of the drum; then its first sign goes to its place and the phone stands up around it.
func opening(_ t: Double, _ page: CIImage) -> CIImage {
    guard t < openAt else { return page }
    var page = page
    let tall = 360.0, y = 1000.0, gap = 620.0, gone = 1 - smooth((t - beats.leave) / 0.35)
    for (s, at, x) in [(na, beats.na, W / 2), (ka, beats.ka, W / 2 + gap)] {
        let k = struck(t, at); page = s.placed(x, y, height: tall * s.height / wa.height * k.size, alpha: k.alpha * gone, over: page)
    }
    for (r, at, x) in [(readings[0], beats.wa, -gap), (readings[1], beats.na, 0), (readings[2], beats.ka, gap)] {
        page = r.revealed(W / 2 + x - r.width / 2, y + 250, t: t, from: at + 0.06, to: beats.leave, over: page)
    }
    let target = launchSign(centre), g = glide((t - beats.leave - 0.05) / 1.05), k = struck(t, beats.wa)
    // Over the phone the sign hands over to the same sign on the launch screen.
    return wa.placed(mix(W / 2 - gap, target.x, g), mix(y, target.y, g), height: mix(tall * k.size, target.height, g), alpha: k.alpha * (1 - smooth((t - beats.phone - 0.45) / 0.15)), over: page)
}
func phoneAlpha(_ t: Double) -> Double { smooth((t - beats.phone) / 0.45) }

/// The lockup of the launch screen, sign, line and ϝάναξ in Charter, drawn large: the same proportions.
let lockup: (sign: Block, name: Block) = (sign("\u{10037}", white: 1), ink(NSAttributedString(string: "ϝάναξ", attributes: [.font: NSFont(name: "Charter-Roman", size: 900)!, .foregroundColor: NSColor.white])))
let tagline = type("A guide to Mycenaean Greece", newYork(84), white: 0.62), device = type("For iPhone", newYork(64), white: 0.45)
let promises = ["No ads.", "No account.", "No tracking."].map { type($0, playfair(210), white: 1, kern: -2) }, offline = type("Texts and photos work offline.", newYork(84), white: 0.55)

func ending(_ t: Double, _ page: CIImage) -> CIImage {
    guard t > cardAt else { return page }
    var page = page
    let gap = 62.0, whole = promises.reduce(-gap) { $0 + $1.width + gap }, close = endAt - 0.05
    var x = W / 2 - whole / 2
    for (i, p) in promises.enumerated() { page = p.revealed(x, 870, t: t, from: cardAt + 0.55 + Double(i) * 0.42, to: close, over: page); x += p.width + gap }
    page = offline.revealed(W / 2 - offline.width / 2, 1190, t: t, from: cardAt + 2.05, to: close, over: page)
    guard t > endAt else { return page }
    // Rows of the launch image: the sign 0–272, the line 333–335, the name 387–474.
    let k = 420.0 / 272, top = 480.0, at = endAt + 0.3, out = 1 - smooth((t - (filmLength - 0.6)) / 0.5), s = struck(t, at), half = 60.5 * k * settle((t - at - 0.25) / 0.8)
    page = lockup.sign.placed(W / 2, top + 136 * k, height: 272 * k * s.size, alpha: s.alpha * out, over: page)
    if half > 1 { page = grey(0.62).cropped(to: CGRect(x: (W / 2 - half) * S, y: (H - top - 336 * k) * S, width: 2 * half * S, height: 3 * k * S)).faded(out).composited(over: page) }
    page = lockup.name.scaled(to: 88 * k).revealed(W / 2 - lockup.name.width * 88 * k / lockup.name.height / 2, top + 386.5 * k, t: t, from: at + 0.4, to: .infinity, alpha: out, over: page)
    page = tagline.revealed(W / 2 - tagline.width / 2, 1380, t: t, from: at + 1.3, to: .infinity, alpha: out, over: page)
    return device.revealed(W / 2 - device.width / 2, 1530, t: t, from: at + 1.6, to: .infinity, alpha: out, over: page)
}

// MARK: The score

struct Cue: Codable { var t: Double, kind: String, pan: Double, to: Double, length: Double, level: Double }
struct Score: Codable { var length: Double, cues: [Cue], music: [Note] }

// The music, «Bronze»: a low drone on A, the note of the lyre at the end, and far, muffled gongs.
// Two chords over the drone take turns, A minor and F, as the user liked them between 0:43 and 0:57: that stretch keeps
// its notes, its loudness and its seeds. There is no tune and no beat, and no gong is higher than the F below the
// bass clef. The nearest one falls on the change to dark; before the lyre everything has died away.
struct Note: Codable { var t: Double, kind: String, pitch: Double, length: Double, level: Double, pan = 0.0, seed: Int }
let music: [Note] = {
    let a1 = 55.0, f2 = 87.34, a2 = 110.0, e3 = 164.81, f3 = 174.61, a3 = 220.0, c4 = 261.63, e4 = 329.63
    func at(_ name: String) -> Double { starts[scenes.firstIndex { $0.name == name }!] }
    var list: [Note] = [], seed = 2000
    func drone(_ from: Double, _ to: Double, _ voices: [(Double, Double)], seeds: [Int] = []) {
        for (i, v) in voices.enumerated() { seed += 17; list.append(Note(t: from, kind: "drone", pitch: v.0, length: to - from, level: v.1, seed: i < seeds.count ? seeds[i] : seed)) }
    }
    func minor(_ from: Double, _ to: Double, seeds: [Int] = []) { drone(from, to, [(e3, -7), (c4, -11)], seeds: seeds) }
    func major(_ from: Double, _ to: Double, seeds: [Int] = []) { drone(from, to, [(f3, -8), (c4, -11)], seeds: seeds) }
    let still = cardAt + 0.4, dark = darkFrom + 0.05
    drone(beats.leave - 0.6, still, [(a1, -5), (a2, -4)], seeds: [907, 924])
    minor(openAt, at("close")); major(at("close"), at("search")); minor(at("search"), at("visit")); major(at("visit"), dark)
    drone(dark - 2.6, dark - 0.2, [(a3, -6), (e4, -10)])        // the swell before the dark
    minor(dark, at("routes"), seeds: [1111, 1128]); major(at("routes"), at("signs"), seeds: [1145, 1162])
    minor(at("signs"), at("places")); major(at("places"), still)
    func gong(_ kind: String, _ t: Double, _ pitch: Double, _ level: Double, _ pan: Double, seed: Int) { list.append(Note(t: t, kind: kind, pitch: pitch, length: 0, level: level, pan: pan, seed: seed)) }
    gong("far", openAt, a1, -21, 0.1, seed: 31); gong("far", at("close"), f2, -23, -0.2, seed: 47); gong("far", at("search"), a1, -22, 0.2, seed: 59); gong("far", at("visit"), f2, -23, -0.2, seed: 71)
    gong("gong", dark, a1, -15, 0, seed: 752); gong("gong", at("routes") + 0.12, f2, -19, -0.2, seed: 765)
    gong("far", at("signs"), a1, -21, 0.2, seed: 83); gong("far", at("places"), f2, -22, 0.1, seed: 97)
    return list
}()
func score() -> Score {
    var cues: [Cue] = []
    func add(_ t: Double, _ kind: String, pan: Double = 0, to: Double? = nil, length: Double = 0, level: Double = 0) { cues.append(Cue(t: t, kind: kind, pan: pan, to: to ?? pan, length: length, level: level)) }
    func side(_ x: Double) -> Double { (x - W / 2) / (W / 2) * 0.85 }
    // Each sign on its own beat, from left to right. The lyre waits for the end.
    add(beats.wa, "wa", pan: -0.32, level: -2); add(beats.na, "na", level: -1); add(beats.ka, "ka", pan: 0.32, level: -2)
    add(beats.leave + 0.05, "glide", pan: -0.32, to: 0, length: 1.05, level: -2); add(beats.phone + 0.06, "place")
    for (i, s) in scenes.enumerated() {
        var t = starts[i]
        for p in s.pieces { for x in p.sounds { add(t + x.after, x.kind, pan: side(pose(at: t + x.after).x) + x.pan, length: x.length, level: x.level) }; t += p.seconds }
    }
    // The air belongs to the phone alone, and only when it changes sides; pages turn and scroll in silence.
    for (m, before) in zip(moves.dropFirst(), moves) where abs(m.pose.x - before.pose.x) > 200 || m.pose.y > H { add(m.at + 0.06, "glide", pan: side(before.pose.x), to: side(m.pose.x), length: m.over * 0.9) }
    // One sound for a caption: its headline.
    for c in captions { add(c.start + 0.07, "text", pan: c.x < W / 2 ? -0.42 : 0.42) }
    for i in 0..<3 { add(cardAt + 0.55 + Double(i) * 0.42, "text", pan: [-0.4, 0, 0.4][i], level: 2) }
    add(cardAt + 2.05, "text", level: -2); add(endAt + 0.3, "chord", level: -4); add(endAt + 1.6, "text", level: -3)
    return Score(length: filmLength, cues: cues.sorted { $0.t < $1.t }, music: music)
}
