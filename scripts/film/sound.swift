// The sound of the film, made from nothing, without samples: a frame drum for the three signs of the opening, soft
// touches and keys, the phone crossing the page, lines of type appearing and a lyre at the end; music if asked for.
//
//     sound render cues.json out.wav       cues come from the cut: `film cues cues.json`
//     sound render cues.json out.wav music the same with the music under it
//     sound mux film.mp4 sound.m4a out.mp4 puts the two together without touching the picture
import AVFoundation
import Foundation

let rate = 48000.0
typealias Wave = [Double]

// MARK: Tools

/// Repeatable noise: every render of the film sounds the same.
struct Noise { var s: UInt64
    init(_ seed: Int) { s = UInt64(truncatingIfNeeded: seed &* 2654435761 &+ 88172645463325252) | 1 }
    mutating func next() -> Double { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Double(Int64(bitPattern: s)) / Double(Int64.max) }
    mutating func between(_ a: Double, _ b: Double) -> Double { a + (b - a) * (next() + 1) / 2 }
}
func dB(_ x: Double) -> Double { pow(10, x / 20) }
func length(_ seconds: Double) -> Int { Int(seconds * rate) }
func peak(_ w: Wave) -> Double { w.reduce(0) { max($0, abs($1)) } }
/// Scaled so that its highest point lies at `level` decibels.
func at(_ level: Double, _ w: Wave) -> Wave { let p = peak(w); return p > 0 ? w.map { $0 / p * dB(level) } : w }
func mix(_ a: Wave, _ b: Wave, _ gain: Double = 1, delay: Double = 0) -> Wave {
    let d = length(delay); var out = a
    if out.count < b.count + d { out += Wave(repeating: 0, count: b.count + d - out.count) }
    for i in b.indices { out[i + d] += b[i] * gain }
    return out
}
func lowpass(_ w: Wave, _ f: Double) -> Wave { let k = 1 - exp(-2 * .pi * f / rate); var y = 0.0; return w.map { y += k * ($0 - y); return y } }
func highpass(_ w: Wave, _ f: Double) -> Wave { zip(w, lowpass(w, f)).map { $0 - $1 } }

/// A band of frequencies whose centre can move: the state variable filter.
func band(_ w: Wave, q: Double, centre: (Double) -> Double) -> Wave {
    var low = 0.0, mid = 0.0
    return w.indices.map { i in
        let g = tan(.pi * min(centre(Double(i) / rate), 18000) / rate), k = 1 / q
        let high = (w[i] - low - (g + k) * mid) / (1 + g * (g + k))
        let m = g * high + mid, l = g * m + low
        mid = g * high + m; low = g * m + l
        return m * k
    }
}
/// Something struck: a few dying tones.
func struck(_ modes: [(f: Double, decay: Double, gain: Double)], seconds: Double, attack: Double = 0.0006, bend: Double = 0) -> Wave {
    var phase = modes.map { _ in 0.0 }; let count = length(seconds), end = length(min(0.03, seconds * 0.25))
    return (0..<count).map { i in
        let t = Double(i) / rate; var y = 0.0
        for (n, m) in modes.enumerated() {
            phase[n] += 2 * .pi * m.f * (1 + bend * exp(-t / 0.035)) / rate
            y += sin(phase[n]) * exp(-t / m.decay) * m.gain
        }
        return y * min(1, t / attack) * min(1, Double(count - i) / Double(end))
    }
}
func hiss(_ seconds: Double, _ seed: Int) -> Wave { var n = Noise(seed); return (0..<length(seconds)).map { _ in n.next() } }
/// Softer noise, with more below than above.
func breath(_ seconds: Double, _ seed: Int) -> Wave {
    var n = Noise(seed), a = 0.0, b = 0.0, c = 0.0
    return (0..<length(seconds)).map { _ in let x = n.next(); a = 0.997 * a + 0.0297 * x; b = 0.963 * b + 0.0743 * x; c = 0.57 * c + 0.1526 * x; return a + b + c + x * 0.03 }
}

// MARK: Instruments

/// A gut string, plucked by a finger: a travelling wave that loses its edge at every pass (Karplus and Strong).
func string(_ f: Double, seconds: Double, ring: Double, soft: Double, seed: Int) -> Wave {
    let period = rate / f, n = Int(period - 0.5), fraction = period - 0.5 - Double(n), tune = (1 - fraction) / (1 + fraction)
    // The finger: a short breath of noise, dull, and missing the overtones that have a node where it plucks.
    var line = lowpass(lowpass(hiss(Double(n + 1) / rate, seed), soft), soft * 1.6).prefix(n).map { $0 }
    let place = max(1, Int(Double(n) * 0.21)); let raw = line
    for i in 0..<n { line[i] = raw[i] - 0.9 * raw[(i + n - place) % n] }
    let mean = line.reduce(0, +) / Double(n); line = line.map { $0 - mean }
    let loss = pow(10, -3 / (f * ring))
    var i = 0, before = 0.0, inAP = 0.0, outAP = 0.0
    let out = (0..<length(seconds)).map { _ -> Double in
        let x = line[i], smooth = 0.56 * x + 0.44 * before; before = x
        let y = tune * smooth + inAP - tune * outAP; inAP = smooth; outAP = y
        line[i] = y * loss; i = (i + 1) % n
        return x
    }
    let fade = length(0.004)
    return out.enumerated().map { $1 * min(1, Double($0) / Double(fade) * 0.7 + 0.3) }
}
/// The lyre: two strings a hair apart, and the hollow of the tortoise shell answering them.
func lyre(_ f: Double, seconds: Double = 5, ring: Double = 3.2, soft: Double = 2600, seed: Int) -> (l: Wave, r: Wave) {
    let a = string(f * 0.9996, seconds: seconds, ring: ring, soft: soft, seed: seed), b = string(f * 1.0005, seconds: seconds, ring: ring * 0.92, soft: soft * 0.9, seed: seed + 7)
    func shell(_ w: Wave) -> Wave {
        var out = w.map { $0 * 0.62 }
        for (f, q, g) in [(118.0, 5.0, 0.5), (236, 7, 0.55), (395, 8, 0.42), (640, 7, 0.3), (1150, 5, 0.16)] { out = mix(out, band(w, q: q) { _ in f }, g) }
        return lowpass(out, 6500)
    }
    let touch = at(-26, lowpass(zip(hiss(0.02, seed + 3), 0...).map { $0 * exp(-Double($1) / rate / 0.004) }, 1800))
    let left = mix(mix(shell(a), shell(b), 0.45, delay: 0.0035), touch), right = mix(mix(shell(b), shell(a), 0.45, delay: 0.0029), touch)
    return (left, right)
}
/// A frame drum under the fingertips: deep, short, barely there. It stands under the lyre at the end.
func drum(_ f: Double, seed: Int) -> Wave {
    let skin = struck([(f, 0.34, 1), (f * 1.593, 0.16, 0.42), (f * 2.135, 0.1, 0.26), (f * 2.65, 0.06, 0.16), (f * 3.5, 0.035, 0.08)], seconds: 2.4, attack: 0.002, bend: 0.1)
    let finger = lowpass(zip(hiss(0.06, seed), 0...).map { $0 * exp(-Double($1) / rate / 0.009) }, 700)
    return mix(skin, finger, 1.1)
}
/// A sign of the opening: a great drum under a cloth, struck far down a stone hall, and low bronze waking after it.
/// The drum is the same three times; the bronze climbs from A to E to the next A, the notes the music stands on.
func heavy(_ bronze: Double, seed: Int) -> (l: Wave, r: Wave) {
    var n = Noise(seed)
    func skin() -> Wave {                                       // each ear hears a slightly different drum: that is its size
        let k = n.between(0.985, 1.015)
        return lowpass(lowpass(struck([(55 * k, 0.3, 1), (87 * k, 0.22, 0.6), (117 * k, 0.18, 0.5), (146 * k, 0.15, 0.4), (196 * k, 0.11, 0.3), (262 * k, 0.08, 0.18)], seconds: 7, attack: 0.012, bend: 0.12), 330), 330)
    }
    // The bronze is let go of soon, so each stroke still stands apart from the one before it.
    let metal = far(bronze, seed: seed + 5), g = 0.36 / max(peak(metal.l), peak(metal.r))
    func waking(_ w: Wave) -> Wave { w.prefix(length(7)).enumerated().map { $1 * g * exp(-Double($0) / rate / 1.3) } }
    let l = mix(at(0, skin()), waking(metal.l)), r = mix(at(0, skin()), waking(metal.r))
    var hall = Room(seconds: 3.4, damping: 1300, size: 1.5, before: 0.045); hall.low = 60
    let wet = hall.play(l, r), left = mix(l, wet.l, 0.58), right = mix(r, wet.r, 0.58)
    // Wide, but not so wide that one loudspeaker would lose it.
    return (mix(left, right, 0.25), mix(right, left, 0.25))
}
/// Something soft touched by something soft: `f` is the body, all of it low, and the start is rounded off.
func felt(_ f: Double, _ seed: Int, dull: Double) -> Wave {
    var n = Noise(seed); let k = n.between(0.95, 1.06)
    return lowpass(lowpass(struck([(f * k, 0.034, 1), (f * 1.9 * k, 0.02, 0.5), (f * 3.1 * k, 0.011, 0.2)], seconds: 0.3, attack: 0.006, bend: 0.12), dull), dull)
}
/// A fingertip on cloth over wood.
func touch(_ seed: Int) -> Wave { felt(165, seed, dull: 620) }
/// A key of the on-screen keyboard, lighter, each a little different.
func key(_ seed: Int) -> Wave { var n = Noise(seed + 9); return felt(225 * n.between(0.92, 1.1), seed, dull: 760) }
/// Air moved by the phone: as loud and as bright as the phone is fast. Left and right breathe separately, which is
/// what makes it wide.
func air(_ seconds: Double, low: Double, high: Double, seed: Int, speed: @escaping (Double) -> Double) -> (l: Wave, r: Wave) {
    func side(_ seed: Int) -> Wave {
        let w = breath(seconds + 0.05, seed)
        let wind = band(w, q: 0.75) { low + (high - low) * pow(max(0, speed($0 / seconds)), 1.2) }
        let weight = highpass(lowpass(lowpass(w, 190), 190), 80)
        return highpass(highpass(wind.indices.map { i in
            let v = max(0, speed(Double(i) / rate / seconds)); return (wind[i] + weight[i] * 0.28) * pow(v, 1.5)
        }, 85), 85)
    }
    let a = side(seed), b = side(seed + 101)
    return (mix(a, b, 0.35), mix(b, a, 0.35))
}

// MARK: The room

/// Eight delays that feed one another through a mirror, with the treble dying first: a hall of stone or a small room.
struct Room {
    let seconds: Double, damping: Double, size: Double, before: Double
    var low = 130.0                                             // nothing deeper goes into the echo
    func play(_ left: Wave, _ right: Wave) -> (l: Wave, r: Wave) {
        let lines = [1499, 1777, 2003, 2269, 2593, 2939, 3433, 3989].map { max(40, Int(Double($0) * size)) }
        let gain = lines.map { pow(10, -3 * Double($0) / rate / seconds) }
        var store = lines.map { Wave(repeating: 0, count: $0) }, at = [Int](repeating: 0, count: 8), dull = Wave(repeating: 0, count: 8)
        let k = exp(-2 * .pi * damping / rate), wait = length(before)
        func smear(_ w: Wave, _ lengths: [Int]) -> Wave {
            lengths.reduce(w) { w, n in
                var buffer = Wave(repeating: 0, count: n), i = 0
                return w.map { x in let d = buffer[i], y = d - 0.62 * x; buffer[i] = x + 0.62 * y; i = (i + 1) % n; return y }
            }
        }
        let l = smear(highpass(left, low), [229, 347, 113].map { max(7, Int(Double($0) * size)) }), r = smear(highpass(right, low), [251, 313, 127].map { max(7, Int(Double($0) * size)) })
        // The first echoes off the walls, different for each ear.
        let nearL = [(0.0071, 0.5), (0.0139, -0.36), (0.0227, 0.3), (0.0331, -0.2), (0.0433, 0.15)].map { (length($0.0 * size * 1.4), $0.1) }
        let nearR = [(0.0089, 0.48), (0.0157, -0.34), (0.0203, 0.28), (0.0367, -0.22), (0.0471, 0.14)].map { (length($0.0 * size * 1.4), $0.1) }
        var outL = Wave(repeating: 0, count: l.count), outR = outL
        for i in l.indices {
            var y = (0..<8).map { store[$0][at[$0]] }
            for n in 0..<8 { dull[n] = y[n] * (1 - k) + dull[n] * k; y[n] = dull[n] * gain[n] }
            let sum = y.reduce(0, +) / 4
            let inL = i >= wait ? l[i - wait] : 0, inR = i >= wait ? r[i - wait] : 0
            for n in 0..<8 { store[n][at[n]] = y[n] - sum + (n % 2 == 0 ? inL : inR) * 0.35; at[n] = (at[n] + 1) % lines[n] }
            var a = y[0] - y[2] + y[4] - y[6] + 0.4 * (y[1] - y[5]), b = y[1] - y[3] + y[5] - y[7] + 0.4 * (y[2] - y[6])
            for (d, g) in nearL where i >= d { a += left[i - d] * g * 0.5 }
            for (d, g) in nearR where i >= d { b += right[i - d] * g * 0.5 }
            outL[i] = a; outR[i] = b
        }
        return (outL, outR)
    }
}

// MARK: The score

struct Cue: Codable { var t: Double, kind: String, pan: Double, to: Double, length: Double, level: Double }

final class Desk {
    var dry: (l: Wave, r: Wave), hall: (l: Wave, r: Wave), room: (l: Wave, r: Wave)
    init(_ seconds: Double) { let z = Wave(repeating: 0, count: length(seconds)); dry = (z, z); hall = (z, z); room = (z, z) }
    /// `pan` from -1, left, to 1: the farther ear hears it quieter, duller and a third of a millisecond later.
    func add(_ l: Wave, _ r: Wave, at t: Double, pan: Double = 0, dry d: Double = 1, hall h: Double = 0, room m: Double = 0) {
        let start = Int(t * rate), p = max(-1, min(1, pan)) * 0.75
        let gl = cos((p + 1) * .pi / 4) * 1.414, gr = sin((p + 1) * .pi / 4) * 1.414
        let lateL = p > 0 ? Int(p * 16) : 0, lateR = p < 0 ? Int(-p * 16) : 0
        for i in 0..<max(l.count, r.count) {
            let a = start + i + lateL, b = start + i + lateR
            if i < l.count, a >= 0, a < dry.l.count { let x = l[i] * gl; dry.l[a] += x * d; hall.l[a] += x * h; room.l[a] += x * m }
            if i < r.count, b >= 0, b < dry.r.count { let x = r[i] * gr; dry.r[b] += x * d; hall.r[b] += x * h; room.r[b] += x * m }
        }
    }
    func add(_ w: Wave, at t: Double, pan: Double = 0, dry d: Double = 1, hall h: Double = 0, room m: Double = 0) { add(w, w, at: t, pan: pan, dry: d, hall: h, room: m) }
    func add(_ s: (l: Wave, r: Wave), level: Double, at t: Double, pan: Double = 0, dry d: Double = 1, hall h: Double = 0, room m: Double = 0) {
        let p = max(peak(s.l), peak(s.r)), g = p > 0 ? dB(level) / p : 0
        add(s.l.map { $0 * g }, s.r.map { $0 * g }, at: t, pan: pan, dry: d, hall: h, room: m)
    }
}

/// A sound that crosses the room while it lasts.
func crossing(_ s: (l: Wave, r: Wave), from a: Double, to b: Double) -> (l: Wave, r: Wave) {
    func gain(_ i: Int, _ side: Double) -> Double {
        let x = Double(i) / Double(s.l.count), p = (a + (b - a) * x * x * (3 - 2 * x)) * 0.75
        return (side < 0 ? cos((p + 1) * .pi / 4) : sin((p + 1) * .pi / 4)) * 1.414
    }
    return (s.l.indices.map { s.l[$0] * gain($0, -1) }, s.r.indices.map { s.r[$0] * gain($0, 1) })
}

/// The bronze under the three signs.
let metals = ["wa": 55.0, "na": 82.41, "ka": 110]

func play(_ c: Cue, _ n: Int, on desk: Desk) {
    let seed = n * 31 + 17
    switch c.kind {
    case "wa", "na", "ka": desk.add(heavy(metals[c.kind]!, seed: seed), level: -15 + c.level, at: c.t, pan: c.pan)
    case "chord":                                              // four strings brushed from the lowest, and the drum under them; the very strings the user approved
        for (i, f) in [110.0, 164.81, 220, 329.63].enumerated() {
            desk.add(lyre(f, seconds: 6, ring: 4.5, soft: 1900, seed: 3024 + i), level: -15 - Double(i) * 1.2 + c.level, at: c.t + Double(i) * 0.085, pan: -0.35 + 0.25 * Double(i), dry: 0.75, hall: 0.6)
        }
        desk.add(at(-20 + c.level, drum(73, seed: 3024)), at: c.t, dry: 0.8, hall: 0.5)
    // Nothing here has an edge: the ear should feel that something was touched, not hear a click.
    case "tap": desk.add(at(-27 + c.level, touch(seed)), at: c.t, pan: c.pan * 0.6, dry: 0.8, hall: 0.22, room: 0.4)
    case "key": desk.add(at(-33 + c.level, key(seed)), at: c.t, pan: c.pan * 0.6, dry: 0.8, hall: 0.15, room: 0.4)
    case "glide":                                              // the phone or the sign crossing the page, from side to side: a low breath
        let wind = air(c.length, low: 110, high: 340, seed: seed) { let t = min(max($0, 0), 1); return pow(sin(.pi * t), 2) }
        desk.add(crossing((lowpass(wind.l, 500), lowpass(wind.r, 500)), from: c.pan * 1.2, to: c.to * 1.2), level: -35 + c.level, at: c.t, dry: 0.5, hall: 0.7)
    case "burst":                                              // markers flying apart: a few fingertips on cloth
        var r = Noise(seed)
        for i in 0..<6 {
            let t = c.t + c.length * pow(Double(i) / 6, 0.8) + r.between(0, 0.03)
            desk.add(at(-41 + c.level - Double(i) + r.between(-1.5, 1.5), felt(r.between(230, 340), seed + i, dull: 700)), at: t, pan: c.pan + r.between(-0.4, 0.4), dry: 0.6, hall: 0.5, room: 0.4)
        }
    case "text": desk.add(at(-37 + c.level, struck([(147, 0.09, 1), (294, 0.05, 0.3)], seconds: 0.6, attack: 0.03)), at: c.t + 0.04, pan: c.pan, dry: 0.5, hall: 0.5)
    case "place": desk.add(at(-26 + c.level, struck([(62, 0.26, 1), (124, 0.14, 0.4)], seconds: 1.8, attack: 0.02, bend: 0.15)), at: c.t, dry: 0.7, hall: 0.6)
    case "dark": desk.add(at(-24 + c.level, struck([(55, 0.6, 1), (110, 0.35, 0.4)], seconds: 3.4, attack: 0.06, bend: 0.5)), at: c.t, dry: 0.7, hall: 0.6)
    default: fatalError("no sound for \(c.kind)")
    }
}

// MARK: Music

struct Note: Codable { var t: Double, kind: String, pitch: Double, length: Double, level: Double, pan: Double, seed: Int }

/// One steady tone; its loudness is asked for two hundred times a second.
func tone(_ f: Double, phase: Double, _ count: Int, into out: inout Wave, _ loud: (Double) -> Double) {
    let step = 240, turn = (cos(2 * .pi * f / rate), sin(2 * .pi * f / rate))
    var x = cos(phase), y = sin(phase), a = loud(0), i = 0
    while i < count {
        let b = loud(Double(i + step) / rate), slope = (b - a) / Double(step)
        for _ in 0..<min(step, count - i) { out[i] += y * a; a += slope; (x, y) = (x * turn.0 - y * turn.1, x * turn.1 + y * turn.0); i += 1 }
        a = b; let m = 1 / (x * x + y * y).squareRoot(); x *= m; y *= m
    }
}
func rise(_ x: Double) -> Double { let t = min(max(x, 0), 1); return t * t * (3 - 2 * t) }

/// A bronze gong under a soft beater. Its tones come in pairs a hair apart, so they beat against each other; the high
/// ones wake up after the low ones and die sooner. The lower the gong, the longer it rings.
func gong(_ f: Double, seed: Int) -> (l: Wave, r: Wave) {
    var n = Noise(seed); let ring = 1.5 * pow(220 / f, 0.55), count = length(ring * 5.5)
    var l = Wave(repeating: 0, count: count), r = l
    for (i, ratio) in [1, 1.5, 2, 2.52, 3, 3.61, 4.22, 5.04, 5.93, 6.81, 7.92, 9.13, 10.6, 12.2, 14.1, 16.3].enumerated() {
        let tuned = ratio * f * (i < 3 ? 1 : n.between(0.988, 1.012)), decay = ring * pow(ratio, -0.62)
        let gain = pow(ratio, -0.75) * exp(-tuned / 1500) * n.between(0.65, 1), wake = i < 2 ? 0.014 : 0.03 + 0.016 * ratio
        for side in 0..<2 {
            let split = n.between(0.15, 0.55) * (side == 0 ? 1 : -1), left = n.between(0.35, 1), right = n.between(0.35, 1), p = n.between(0, 6.28)
            func loud(_ t: Double) -> Double { gain * (1 - exp(-t / wake)) * exp(-t / decay) * rise((ring * 5.5 - t) / 0.4) }
            tone(tuned + split, phase: p, count, into: &l) { loud($0) * left }
            tone(tuned + split, phase: p + n.between(-0.5, 0.5), count, into: &r) { loud($0) * right }
        }
    }
    // The felt of the beater, and the metal hissing for a moment.
    let felt = lowpass(lowpass(zip(hiss(0.12, seed + 5), 0...).map { $0 * exp(-Double($1) / rate / 0.022) }, 260), 260)
    func wash(_ s: Int) -> Wave { zip(band(hiss(2.6, s), q: 0.8) { _ in 1700 }, 0...).map { let t = Double($1) / rate; return $0 * (1 - exp(-t / 0.16)) * exp(-t / 0.55) * 0.03 } }
    return (mix(mix(l, felt, 1.2), wash(seed + 6)), mix(mix(r, felt, 1.2), wash(seed + 7)))
}

/// The same bronze from the far end of a hall: no stroke, only the metal starting to sound. Nothing above the voice of
/// a man is left, and every tone is a small crowd of tones, so it neither rings like a bell nor beats like a machine.
func far(_ f: Double, seed: Int) -> (l: Wave, r: Wave) {
    var n = Noise(seed); let ring = 2.1 * pow(110 / f, 0.35), whole = ring * 5, count = length(whole)
    var l = Wave(repeating: 0, count: count), r = l
    for ratio in [1, 1.5, 2, 2.52, 3, 3.61, 4.22, 5.04, 5.93, 6.81] {
        let gain = pow(ratio, -0.6) * exp(-ratio * f / 260), decay = ring * pow(ratio, -0.5), wake = 0.09 + 0.05 * ratio
        for _ in 0..<5 {
            let tone1 = ratio * f * n.between(0.994, 1.006), g = gain * n.between(0.3, 1), left = n.between(0.25, 1), right = n.between(0.25, 1), p = n.between(0, 6.28), late = wake * n.between(0.7, 1.6)
            func loud(_ t: Double) -> Double { let up = 1 - exp(-t / late); return g * up * up * exp(-t / decay) * rise((whole - t) / 1.2) }
            tone(tone1, phase: p, count, into: &l) { loud($0) * left }
            tone(tone1, phase: p + n.between(-1.2, 1.2), count, into: &r) { loud($0) * right }
        }
    }
    return (l, r)
}

/// A sheet of bronze under a bow: overtones that swell one after another, each a pair beating slowly, and the
/// friction of the bow as two thin bands of noise. It comes in and goes out over the voices next to it.
func bowed(_ f: Double, seconds: Double, seed: Int) -> (l: Wave, r: Wave) {
    var n = Noise(seed); let come = 2.4, go = 2.8, whole = seconds + go, count = length(whole)
    func shape(_ t: Double) -> Double { rise(t / come) * rise((whole - t) / go) }
    var l = Wave(repeating: 0, count: count), r = l
    for h in 1...7 {
        let gain = pow(Double(h), -1.15) * exp(-f * Double(h) / 1300)
        for side in 0..<2 {
            let split = n.between(0.06, 0.22) * (side == 0 ? 1 : -1), slow = n.between(0.045, 0.13), p = n.between(0, 6.28), left = n.between(0.45, 1), right = n.between(0.45, 1), q = n.between(0, 6.28)
            func loud(_ t: Double) -> Double { shape(t) * gain * (0.62 + 0.38 * sin(2 * .pi * slow * t + p)) }
            tone(f * Double(h) + split, phase: q, count, into: &l) { loud($0) * left }
            tone(f * Double(h) + split, phase: q + n.between(-0.9, 0.9), count, into: &r) { loud($0) * right }
        }
    }
    for (k, g) in [(2.0, 0.5), (4, 0.22)] where f * k < 1500 {
        func bow(_ s: Int) -> Wave { zip(band(hiss(whole, s), q: 45) { _ in f * k }, 0...).map { $0 * shape(Double($1) / rate) * g * 6 } }
        l = mix(l, bow(seed + Int(k))); r = mix(r, bow(seed + 50 + Int(k)))
    }
    return (l, r)
}

/// How far the music steps back, in decibels: a little before a touch, a key or a line of type, and slowly up again.
func room(for cues: [Cue], _ count: Int) -> Wave {
    var down = Wave(repeating: 0, count: count)
    for c in cues {
        let steps: [String: Double] = ["tap": 1.5, "key": 1]; guard let depth = steps[c.kind] else { continue }
        let hold = 0.1 + c.length, from = c.t - 0.06
        for i in max(0, Int(from * rate))..<min(count, Int((c.t + hold + 0.6) * rate)) {
            let t = Double(i) / rate; down[i] = max(down[i], depth * min(rise((t - from) / 0.06), rise((c.t + hold + 0.6 - t) / 0.6)))
        }
    }
    return down
}

func music(_ notes: [Note], under cues: [Cue], seconds: Double) -> (l: Wave, r: Wave) {
    let desk = Desk(seconds), lock = NSLock()
    // Each voice is worked out on its own core and then put on the desk in order.
    var made = [Int: (l: Wave, r: Wave)]()
    DispatchQueue.concurrentPerform(iterations: notes.count) { i in
        let n = notes[i], w = n.kind == "gong" ? gong(n.pitch, seed: n.seed) : n.kind == "far" ? far(n.pitch, seed: n.seed) : bowed(n.pitch, seconds: n.length, seed: n.seed)
        lock.lock(); made[i] = w; lock.unlock()
    }
    for (i, n) in notes.enumerated() {
        let w = made[i]!
        if n.kind == "gong" { desk.add(w, level: n.level, at: n.t, pan: n.pan, dry: 0.6, hall: 0.7) } else if n.kind == "far" { desk.add(w, level: n.level, at: n.t, pan: n.pan, dry: 0.45, hall: 1.1) } else { desk.add(w, level: -27 + n.level, at: n.t, pan: 0, dry: 0.75, hall: 0.35) }
    }
    let hall = Room(seconds: 4.2, damping: 2800, size: 1.25, before: 0.03).play(desk.hall.l, desk.hall.r), down = room(for: cues, desk.dry.l.count)
    func whole(_ dry: Wave, _ wet: Wave) -> Wave { dry.indices.map { (dry[$0] + wet[$0] * 0.5) * dB(-down[$0]) } }
    return (whole(desk.dry.l, hall.l), whole(desk.dry.r, hall.r))
}

// MARK: Files

let arguments = CommandLine.arguments
if arguments[1] == "render" {
    struct Score: Codable { var length: Double, cues: [Cue], music: [Note] }
    let score = try! JSONDecoder().decode(Score.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[2])))
    let desk = Desk(score.length)
    for (n, c) in score.cues.enumerated() { play(c, n, on: desk) }
    let hall = Room(seconds: 2.8, damping: 4200, size: 1, before: 0.022).play(desk.hall.l, desk.hall.r)
    let room = Room(seconds: 0.55, damping: 5200, size: 0.42, before: 0.004).play(desk.room.l, desk.room.r)
    var l = desk.dry.l, r = desk.dry.r
    for i in l.indices { l[i] += hall.l[i] * 0.5 + room.l[i] * 0.35; r[i] += hall.r[i] * 0.5 + room.r[i] * 0.35 }
    if arguments.count > 4, arguments[4] == "music" {
        let bed = music(score.music, under: score.cues, seconds: score.length)
        for i in l.indices { l[i] += bed.l[i]; r[i] += bed.r[i] }
    }
    l = highpass(l, 24); r = highpass(r, 24)
    // The last half second fades with the picture.
    let fade = length(0.5); for i in 0..<fade { let g = Double(i) / Double(fade); l[l.count - 1 - i] *= g; r[r.count - 1 - i] *= g }
    let top = max(peak(l), peak(r)); print(String(format: "highest point %.1f dB, %d sounds", 20 * log10(top), score.cues.count))
    let file = try! AVAudioFile(forWriting: URL(fileURLWithPath: arguments[3]), settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 24, AVLinearPCMIsFloatKey: false])
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(l.count))!
    buffer.frameLength = AVAudioFrameCount(l.count)
    for i in l.indices { buffer.floatChannelData![0][i] = Float(l[i]); buffer.floatChannelData![1][i] = Float(r[i]) }
    try! file.write(from: buffer)
} else {
    let done = DispatchSemaphore(value: 0)
    Task {
        let picture = AVURLAsset(url: URL(fileURLWithPath: arguments[2])), sound = AVURLAsset(url: URL(fileURLWithPath: arguments[3]))
        let both = AVMutableComposition(), length = try! await picture.load(.duration)
        for (asset, type) in [(picture, AVMediaType.video), (sound, .audio)] {
            let track = try! await asset.loadTracks(withMediaType: type)[0]
            try! both.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid)!.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: track, at: .zero)
        }
        let export = AVAssetExportSession(asset: both, presetName: AVAssetExportPresetPassthrough)!
        export.shouldOptimizeForNetworkUse = true
        try! await export.export(to: URL(fileURLWithPath: arguments[4]), as: .mp4)
        done.signal()
    }
    done.wait()
}
