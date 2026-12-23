#!/usr/bin/env swift
// Generates Resources/AppIcon.icns. Usage: swift Scripts/make-icon.swift [--preview path.png]
import AppKit
import CoreGraphics

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// All coordinates are 1024-canvas values from the top-left, scaled by size/1024.
func drawIcon(in ctx: CGContext, size: CGFloat) {
    let s = size / 1024
    ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
    // Flip once so coordinates are top-left based.
    ctx.translateBy(x: 0, y: size)
    ctx.scaleBy(x: 1, y: -1)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let body = CGPath(roundedRect: CGRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s),
                      cornerWidth: 185 * s, cornerHeight: 185 * s, transform: nil)

    // Shadow pass (flipped context: positive y offset in user space is downward on screen).
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12 * s), blur: 24 * s, color: color(0x000000, 0.3))
    ctx.setFillColor(color(0x2F6BFF))
    ctx.addPath(body)
    ctx.fillPath()
    ctx.restoreGState()

    // Gradient body.
    ctx.saveGState()
    ctx.addPath(body)
    ctx.clip()
    let grad = CGGradient(colorsSpace: space,
                          colors: [color(0x5AA9FF), color(0x2F6BFF), color(0x3A4FE0)] as CFArray,
                          locations: [0, 0.6, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 100 * s), end: CGPoint(x: 0, y: 924 * s), options: [])
    ctx.restoreGState()

    // Glyph. Offsets shift the shared top-left so the large window is centered on the body.
    let small = size <= 32
    let thick: CGFloat = small ? 1.5 : 1
    let ox: CGFloat = 252 * s, oy: CGFloat = 252 * s
    // Large window is 390 tall; shift glyph down 65 px so it is vertically centered on the body.
    ctx.translateBy(x: 0, y: 65 * s)

    func strokeRect(w: CGFloat, h: CGFloat, r: CGFloat, lw: CGFloat, alpha: CGFloat) {
        // Inset by half the stroke so the given rect is the outer edge.
        let inset = lw / 2
        let rect = CGRect(x: ox + inset * s, y: oy + inset * s,
                          width: (w - lw) * s, height: (h - lw) * s)
        let p = CGPath(roundedRect: rect, cornerWidth: (r - inset) * s, cornerHeight: (r - inset) * s, transform: nil)
        ctx.setStrokeColor(color(0xFFFFFF, alpha))
        ctx.setLineWidth(lw * s)
        ctx.addPath(p)
        ctx.strokePath()
    }

    if !small {
        strokeRect(w: 360, h: 260, r: 48, lw: 36, alpha: 0.55)
    }
    strokeRect(w: 520, h: 390, r: 48, lw: 40 * thick, alpha: 1)

    // Arrow.
    ctx.setStrokeColor(color(0xFFFFFF))
    ctx.setLineWidth(40 * thick * s)
    let tip = CGPoint(x: 660 * s, y: 570 * s)
    ctx.move(to: CGPoint(x: 470 * s, y: 440 * s))
    ctx.addLine(to: tip)
    ctx.strokePath()
    ctx.move(to: CGPoint(x: tip.x - 110 * s, y: tip.y))
    ctx.addLine(to: tip)
    ctx.addLine(to: CGPoint(x: tip.x, y: tip.y - 110 * s))
    ctx.strokePath()
}

func renderPNG(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)!
    rep.size = NSSize(width: pixels, height: pixels)
    let tagged = rep.retagging(with: NSColorSpace.sRGB) ?? rep
    let gc = NSGraphicsContext(bitmapImageRep: tagged)!
    drawIcon(in: gc.cgContext, size: CGFloat(pixels))
    gc.flushGraphics()
    return tagged.representation(using: .png, properties: [:])!
}

let args = CommandLine.arguments
var previewPath: String?
if let i = args.firstIndex(of: "--preview"), i + 1 < args.count { previewPath = args[i + 1] }

let fm = FileManager.default
let tmp = fm.temporaryDirectory.appendingPathComponent("resizer-icon-\(UUID().uuidString)")
let iconset = tmp.appendingPathComponent("AppIcon.iconset")
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tmp) }

let entries: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256@2x", 512),
    // No icon_256x256 or icon_512x512: they are the same pixels as the @2x
    // images above, and macOS scales those to any size it needs.
    // No 1024 px image (icon_512x512@2x): it alone was half the file, and a
    // menu-bar-only app's icon is rarely shown larger than 512 px.
]
for (name, px) in entries {
    try renderPNG(pixels: px).write(to: iconset.appendingPathComponent("\(name).png"))
}
if let p = previewPath {
    try renderPNG(pixels: 1024).write(to: URL(fileURLWithPath: p))
}

let out = URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("Resources/AppIcon.icns")
try fm.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconset.path, "-o", out.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else { print("iconutil failed"); exit(1) }
print("Wrote \(out.path)")
