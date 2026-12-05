// make_icon.swift — draws the Clean app icon and writes AppIcon.iconset + AppIcon.icns.
//
// Usage:  swift tools/make_icon.swift <outdir>
//   -> <outdir>/AppIcon.iconset/*.png  (16, 32, 128, 256, 512 at @1x and @2x)
//   -> <outdir>/AppIcon.icns           (via /usr/bin/iconutil)
//
// Design: classic macOS-style silver rounded-square body with transparent margin,
// vertical gradient and soft drop shadow; black display bezel; screen filled with a
// violet "aurora" gradient and a magenta glow streak in the top-right.
//
// Everything is drawn in a 1024-unit design space mapped to each target pixel size
// through S(), rather than via the CTM, so shadow offsets/blurs scale predictably.

import Foundation
import CoreGraphics
import ImageIO

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func hexColor(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func renderIcon(pixels: Int) -> CGImage {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fail("could not create \(pixels)px bitmap context") }

    let k = CGFloat(pixels) / 1024.0
    func S(_ v: CGFloat) -> CGFloat { v * k }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: S(x), y: S(y), width: S(w), height: S(h))
    }
    func roundedPath(_ r: CGRect, radius: CGFloat) -> CGPath {
        CGPath(roundedRect: r, cornerWidth: S(radius), cornerHeight: S(radius), transform: nil)
    }
    func linear(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
        CGGradient(colorsSpace: colorSpace,
                   colors: stops.map { $0.1 } as CFArray,
                   locations: stops.map { $0.0 })!
    }

    // ---- 1. Body: silver rounded square, 100-unit transparent margin ----------------
    let bodyRect = rect(100, 100, 824, 824)
    let bodyPath = roundedPath(bodyRect, radius: 186)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: S(-12)),
                  blur: S(26),
                  color: hexColor(0x000000, alpha: 0.32))
    ctx.setFillColor(hexColor(0xD8D8DC))
    ctx.addPath(bodyPath)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    ctx.drawLinearGradient(
        linear([(0.0, hexColor(0xBDBDC3)),   // bottom
                (0.5, hexColor(0xE4E4E8)),
                (1.0, hexColor(0xF8F8FA))]), // top
        start: CGPoint(x: S(512), y: S(100)),
        end: CGPoint(x: S(512), y: S(924)),
        options: []
    )
    // Subtle top sheen
    ctx.drawLinearGradient(
        linear([(0.0, hexColor(0xFFFFFF, alpha: 0.55)),
                (1.0, hexColor(0xFFFFFF, alpha: 0.0))]),
        start: CGPoint(x: S(512), y: S(924)),
        end: CGPoint(x: S(512), y: S(560)),
        options: []
    )
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.setStrokeColor(hexColor(0x6E6E76, alpha: 0.35))
    ctx.setLineWidth(max(S(2), 0.5))
    ctx.strokePath()
    ctx.restoreGState()

    // ---- 2. Black display bezel ---------------------------------------------------
    let bezelRect = rect(170, 170, 684, 684)
    let bezelPath = roundedPath(bezelRect, radius: 128)

    ctx.saveGState()
    ctx.addPath(bezelPath)
    ctx.clip()
    ctx.drawLinearGradient(
        linear([(0.0, hexColor(0x000000)),
                (1.0, hexColor(0x1A1A1D))]),
        start: CGPoint(x: S(512), y: S(170)),
        end: CGPoint(x: S(512), y: S(854)),
        options: []
    )
    ctx.restoreGState()

    // Thin bevel highlight on the bezel's top edge
    ctx.saveGState()
    ctx.addPath(bezelPath)
    ctx.setStrokeColor(hexColor(0x5A5A62, alpha: 0.6))
    ctx.setLineWidth(max(S(3), 0.5))
    ctx.strokePath()
    ctx.restoreGState()

    // ---- 3. Screen with aurora gradient -------------------------------------------
    let screenRect = rect(198, 198, 628, 628)
    let screenPath = roundedPath(screenRect, radius: 98)

    ctx.saveGState()
    ctx.addPath(screenPath)
    ctx.clip()

    // Base: deep violet at the bottom, darker plum toward the top
    ctx.drawLinearGradient(
        linear([(0.0, hexColor(0x3B0F86)),
                (0.45, hexColor(0x2A0A62)),
                (1.0, hexColor(0x12022E))]),
        start: CGPoint(x: S(512), y: S(198)),
        end: CGPoint(x: S(512), y: S(826)),
        options: []
    )

    // Large soft magenta glow, top-right
    let glowCenter = CGPoint(x: S(790), y: S(770))
    ctx.drawRadialGradient(
        linear([(0.0, hexColor(0xFF3DA8, alpha: 0.85)),
                (0.45, hexColor(0xC02A9E, alpha: 0.35)),
                (1.0, hexColor(0x8A1FA0, alpha: 0.0))]),
        startCenter: glowCenter, startRadius: 0,
        endCenter: glowCenter, endRadius: S(520),
        options: []
    )

    // Aurora streak: an elliptical radial blob rotated diagonally across the top-right
    func streak(centerX: CGFloat, centerY: CGFloat, halfLength: CGFloat, halfWidth: CGFloat,
                angleDegrees: CGFloat, color: UInt32, peakAlpha: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: S(centerX), y: S(centerY))
        ctx.rotate(by: angleDegrees * .pi / 180)
        ctx.scaleBy(x: halfLength / halfWidth, y: 1)   // make the circle an ellipse
        ctx.drawRadialGradient(
            linear([(0.0, hexColor(color, alpha: peakAlpha)),
                    (0.5, hexColor(color, alpha: peakAlpha * 0.45)),
                    (1.0, hexColor(color, alpha: 0.0))]),
            startCenter: .zero, startRadius: 0,
            endCenter: .zero, endRadius: S(halfWidth),
            options: []
        )
        ctx.restoreGState()
    }
    streak(centerX: 700, centerY: 700, halfLength: 330, halfWidth: 46,
           angleDegrees: 32, color: 0xFF6FD0, peakAlpha: 0.95)
    streak(centerX: 640, centerY: 610, halfLength: 420, halfWidth: 110,
           angleDegrees: 32, color: 0xE040B0, peakAlpha: 0.45)
    // Hot core of the streak
    streak(centerX: 740, centerY: 730, halfLength: 170, halfWidth: 14,
           angleDegrees: 32, color: 0xFFC2EC, peakAlpha: 0.9)

    // Faint secondary streak lower-left for depth
    streak(centerX: 330, centerY: 360, halfLength: 380, halfWidth: 60,
           angleDegrees: 32, color: 0x7A2BD6, peakAlpha: 0.35)

    // Gloss over the top of the screen
    ctx.drawLinearGradient(
        linear([(0.0, hexColor(0xFFFFFF, alpha: 0.13)),
                (1.0, hexColor(0xFFFFFF, alpha: 0.0))]),
        start: CGPoint(x: S(512), y: S(826)),
        end: CGPoint(x: S(512), y: S(520)),
        options: []
    )
    ctx.restoreGState()

    // Screen edge: faint dark line so the glass reads against the bezel
    ctx.saveGState()
    ctx.addPath(screenPath)
    ctx.setStrokeColor(hexColor(0x000000, alpha: 0.6))
    ctx.setLineWidth(max(S(2), 0.5))
    ctx.strokePath()
    ctx.restoreGState()

    guard let image = ctx.makeImage() else { fail("could not render \(pixels)px image") }
    return image
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
        fail("could not create PNG destination at \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fail("could not write \(url.path)") }
}

// ---- main ---------------------------------------------------------------------------
let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    fail("usage: swift tools/make_icon.swift <outdir>")
}
let outDir = URL(fileURLWithPath: arguments[1], isDirectory: true)
let iconsetDir = outDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
let icnsURL = outDir.appendingPathComponent("AppIcon.icns")

let fm = FileManager.default
try? fm.removeItem(at: iconsetDir)
do {
    try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
} catch {
    fail("could not create \(iconsetDir.path): \(error)")
}

// (file name, pixel size) — the standard iconset layout
let entries: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),     ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),     ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),  ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),  ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),  ("icon_512x512@2x.png", 1024),
]

var rendered: [Int: CGImage] = [:]
for entry in entries {
    let image: CGImage
    if let cached = rendered[entry.pixels] {
        image = cached
    } else {
        image = renderIcon(pixels: entry.pixels)
        rendered[entry.pixels] = image
    }
    writePNG(image, to: iconsetDir.appendingPathComponent(entry.name))
}
print("wrote \(entries.count) PNGs to \(iconsetDir.path)")

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconsetDir.path, "-o", icnsURL.path]
do {
    try iconutil.run()
    iconutil.waitUntilExit()
} catch {
    fail("could not run iconutil: \(error)")
}
guard iconutil.terminationStatus == 0 else {
    fail("iconutil failed with status \(iconutil.terminationStatus)")
}
print("wrote \(icnsURL.path)")
