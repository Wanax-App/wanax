// One App Store screenshot, 1320 × 2868, no transparency: a small label, a headline in Playfair Display,
// a line or two in New York, and the simulator shot inside a drawn iPhone, on pure white or pure black.
//
//     swiftc -O -o compose scripts/compose_screenshot.swift
//     compose playfair.ttf raw.png out.png "Label" "Headline" "Text" 0|1      (1: black page)
import AppKit
import CoreText

let a = CommandLine.arguments
CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: a[1]) as CFURL, .process, nil)
let raw = NSImage(contentsOfFile: a[2])!, out = a[3]
let dark = a[7] == "1"
/// A one- or two-letter word («з», «й», «η», «to») never ends a line.
func tie(_ s: String) -> String {
    s.replacingOccurrences(of: #"(?<=^|\s)(\p{L}{1,2}) "#, with: "$1\u{00A0}", options: .regularExpression)
}
let label = a[4], headline = tie(a[5]), text = tie(a[6])

let W = 1320.0, H = 2868.0
let ground = dark ? NSColor.black : NSColor.white
let ink = dark ? NSColor.white : NSColor.black
let quiet = dark ? NSColor(white: 0.53, alpha: 1) : NSColor(white: 0.43, alpha: 1)

func newYork(_ size: Double, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    return NSFont(descriptor: base.fontDescriptor.withDesign(.serif)!, size: size)!
}
func block(_ string: String, _ font: NSFont, _ color: NSColor, lineHeight: Double, kern: Double = 0) -> NSAttributedString {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    para.lineHeightMultiple = lineHeight
    para.lineBreakStrategy = .standard
    return NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: para, .kern: kern])
}

let cg = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                   space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
ground.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()

// Text, from the top down. `y` is the distance from the top edge.
var y = 170.0
func draw(_ s: NSAttributedString, width: Double, after gap: Double) {
    y += gap
    func height(_ w: Double) -> Double {
        s.boundingRect(with: NSSize(width: w, height: 1000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height
    }
    // Balanced lines: the narrowest width that still needs no more lines than the full width,
    // so a line never ends with one lonely word.
    let full = height(width)
    var low = width / 3, high = width
    while high - low > 2 {
        let mid = (low + high) / 2
        if height(mid) > full + 1 { low = mid } else { high = mid }
    }
    let box = NSSize(width: high, height: full)
    s.draw(with: NSRect(x: (W - box.width) / 2, y: H - y - box.height, width: box.width, height: box.height),
           options: [.usesLineFragmentOrigin, .usesFontLeading])
    y += box.height
}
draw(block(label, newYork(46, .semibold), quiet, lineHeight: 1), width: W - 200, after: 0)
// Playfair has no Greek. A headline takes two lines at most: a long one is set smaller.
let greek = headline.range(of: #"\p{Greek}"#, options: .regularExpression) != nil
func display(_ size: Double) -> NSFont { greek ? newYork(size * 0.95, .regular) : NSFont(name: "PlayfairDisplay-Regular", size: size)! }
func lines(_ size: Double) -> Double {
    func height(_ s: String) -> Double { block(s, display(size), ink, lineHeight: 0.92, kern: -1).boundingRect(with: NSSize(width: W - 170, height: 2000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height }
    return (height(headline) / height("X")).rounded()
}
let size = stride(from: 116.0, through: 70, by: -2).first { lines($0) <= 2 } ?? 70
draw(block(headline, display(size), ink, lineHeight: 0.92, kern: -1), width: W - 170, after: 22)
draw(block(text, newYork(48, .regular), quiet, lineHeight: 1.12), width: W - 280, after: 30)

// The phone: a thin metal band, a black border, the screen, the Dynamic Island and the side buttons.
let phoneWidth = 920.0, band = 7.0, border = 26.0
let screenWidth = phoneWidth - 2 * (band + border)
let screenHeight = screenWidth * 2868 / 1320
let phoneHeight = screenHeight + 2 * (band + border)
// The phone stands at the same place on every banner, whatever the length of the text above it.
let phoneTop = H - 120 - phoneHeight
let phone = NSRect(x: (W - phoneWidth) / 2, y: H - phoneTop - phoneHeight, width: phoneWidth, height: phoneHeight)
let screenRadius = screenWidth * 0.142
let metal = dark ? NSColor(white: 0.30, alpha: 1) : NSColor(white: 0.72, alpha: 1)
let metalEdge = dark ? NSColor(white: 0.42, alpha: 1) : NSColor(white: 0.60, alpha: 1)

// Buttons sit behind the band: action and volume on the left, side button and camera control on the right.
metal.setFill()
let button = 9.0
for (top, length) in [(0.185, 0.045), (0.265, 0.085), (0.375, 0.085)] {
    NSBezierPath(roundedRect: NSRect(x: phone.minX - button + 2, y: phone.maxY - phoneHeight * (top + length), width: button + 4, height: phoneHeight * length), xRadius: 4, yRadius: 4).fill()
}
for (top, length) in [(0.30, 0.13), (0.62, 0.075)] {
    NSBezierPath(roundedRect: NSRect(x: phone.maxX - 6, y: phone.maxY - phoneHeight * (top + length), width: button + 4, height: phoneHeight * length), xRadius: 4, yRadius: 4).fill()
}
let outer = NSBezierPath(roundedRect: phone, xRadius: screenRadius + band + border, yRadius: screenRadius + band + border)
metal.setFill(); outer.fill()
metalEdge.setStroke(); outer.lineWidth = 2; outer.stroke()
let inner = phone.insetBy(dx: band, dy: band)
NSColor.black.setFill()
NSBezierPath(roundedRect: inner, xRadius: screenRadius + border, yRadius: screenRadius + border).fill()
let screen = inner.insetBy(dx: border, dy: border)
let screenPath = NSBezierPath(roundedRect: screen, xRadius: screenRadius, yRadius: screenRadius)
NSGraphicsContext.saveGraphicsState()
screenPath.addClip()
NSGraphicsContext.current?.imageInterpolation = .high
raw.draw(in: screen)
NSGraphicsContext.restoreGraphicsState()
// Dynamic Island, to scale with a 440-point-wide screen.
let unit = screenWidth / 440
let island = NSRect(x: screen.midX - 63 * unit, y: screen.maxY - 11 * unit - 37 * unit, width: 126 * unit, height: 37 * unit)
NSColor.black.setFill()
NSBezierPath(roundedRect: island, xRadius: island.height / 2, yRadius: island.height / 2).fill()

NSGraphicsContext.restoreGraphicsState()
let rep = NSBitmapImageRep(cgImage: cg.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
