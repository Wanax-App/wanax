// Lays out one App Store screenshot: a caption in Playfair Display over the raw simulator shot,
// on a white page (black for the dark-mode shot), 1320 × 2868 without transparency.
//
//     swiftc -O -o compose scripts/compose_screenshot.swift
//     compose font.ttf raw.png out.png "Caption" 0|1
import AppKit
import CoreText

let a = CommandLine.arguments
CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: a[1]) as CFURL, .process, nil)
let raw = NSImage(contentsOfFile: a[2])!, out = a[3], caption = a[4], dark = a[5] == "1"
let W = 1320.0, H = 2868.0
let bg = dark ? NSColor.black : NSColor.white, fg = dark ? NSColor.white : NSColor.black
let cg = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                   space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
bg.setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
// Caption: Playfair Display, centred, up to two lines.
let font = NSFont(name: "PlayfairDisplay-Regular", size: 92) ?? NSFont.systemFont(ofSize: 92)
let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineHeightMultiple = 1.0
let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: fg, .paragraphStyle: para]
let text = NSAttributedString(string: caption, attributes: attrs)
let box = text.boundingRect(with: NSSize(width: W - 200, height: 400), options: [.usesLineFragmentOrigin])
let top = 560.0
text.draw(with: NSRect(x: 100, y: H - 150 - (top - 150 + box.height) / 2 - 20, width: W - 200, height: box.height), options: [.usesLineFragmentOrigin])
// A thin rule under the caption, as on the app's pages.
fg.setFill(); NSRect(x: W / 2 - 40, y: H - top + 10, width: 80, height: 3).fill()
// The screenshot below, scaled, with rounded corners and a hairline border.
let sh = H - top - 70, sw = sh * 1320 / 2868
let frame = NSRect(x: (W - sw) / 2, y: 70, width: sw, height: sh)
let path = NSBezierPath(roundedRect: frame, xRadius: 70, yRadius: 70)
NSGraphicsContext.saveGraphicsState(); path.addClip(); raw.draw(in: frame); NSGraphicsContext.restoreGraphicsState()
(dark ? NSColor(white: 1, alpha: 0.25) : NSColor(white: 0, alpha: 0.18)).setStroke(); path.lineWidth = 3; path.stroke()
NSGraphicsContext.restoreGraphicsState()
let rep = NSBitmapImageRep(cgImage: cg.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
