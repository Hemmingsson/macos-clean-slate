// make_icon.swift — "starry" app icon direction for Clean Slate (round 2).
//
// Usage:  swift tools/icons/starry/make_icon.swift build/icons/starry
//   -> build/icons/starry/AppIcon.iconset/*.png  (16 … 512 at @1x and @2x)
//   -> build/icons/starry/AppIcon.icns           (via /usr/bin/iconutil)
//   -> build/icons/starry/icon_1024.png, icon_32.png, icon_16.png  (convenience copies)
//
// Design: a light aluminium squircle body (top-lit, two-pass soft shadow) holding a
// thin black glass bezel and a night-sky screen. The sky is a deep-blue gradient with a
// bluer diagonal galaxy band (rising +24°) and a warm golden heart, a seeded field of dust
// and small stars, and four warm four-point "sparkle" stars. Everything is procedural.
//
// Round 2 (tools/icons/starry/FIXES_round2.md) changes: per-corner n = 3.2 continuous
// corners, thinner bezel, recessed glass, sparser field, bluer band with a warm heart,
// lighter sky, body bottom darkening, a dedicated 16 px hero-star rule, and tuned edges.
// Round 3 (FIXES_round3.md) changes: screen gradients derive from the real screen rect (fixes
// the hard dark strip at the top of the screen), softer inner shadow plus a bottom glass catch,
// tighter hero halos, a brighter bezel top highlight, and a body top-lip highlight.
// Round 4 (FIXES_round4.md) changes, ≤ 32 px paths only: hero stars snapped to pixel centres
// (32 px: (336,688) and (688,368)); 16 px uses one off-centre hero at (608,608), arm 150, with a
// bigger core and halo; 16 px body gradient is lighter and its outer stroke is darker. Nothing
// at ≥ 64 px changed.
//
// Everything is drawn in a 1024-unit design space mapped to each target pixel size
// through S(), so shadow offsets and blurs scale predictably.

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

// ---- Seeded random numbers (SplitMix64) ----------------------------------------------

struct RNG {
    var s: UInt64

    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// Uniform in [0, 1).
    mutating func unit() -> CGFloat {
        CGFloat(next() >> 11) / CGFloat(1 << 53)
    }
}

let starSeedA: UInt64 = 0x57A2_2026_0C1E_A7   // dust field
let starSeedB: UInt64 = 0x57A2_2026_0C1E_A7 ^ 0x5EED_0B0B   // small stars (own stream, so sizes agree)

let bandAngleDegrees: CGFloat = 24
let bandCentre = CGPoint(x: 520, y: 500)
let fieldMin: CGFloat = 204      // star field is [204, 820] in design units
let fieldSpan: CGFloat = 616
let starMinDistance: CGFloat = 60

struct Star {
    let x: CGFloat
    let y: CGFloat
    let r: CGFloat
    let color: UInt32
    let alpha: CGFloat
}

struct Hero {
    let x: CGFloat
    let y: CGFloat
    let arm: CGFloat   // arm length in design units
}

let heroStars: [Hero] = [
    Hero(x: 338, y: 690, arm: 46),
    Hero(x: 700, y: 360, arm: 30),
    Hero(x: 730, y: 724, arm: 20),
    Hero(x: 300, y: 330, arm: 16),
]

/// Gaussian weight of a point's distance from the galaxy band's centre line.
func bandWeight(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
    let theta = bandAngleDegrees * .pi / 180
    let d = -(x - bandCentre.x) * sin(theta) + (y - bandCentre.y) * cos(theta)
    let q = d / 110
    return exp(-q * q)
}

func distance(_ ax: CGFloat, _ ay: CGFloat, _ bx: CGFloat, _ by: CGFloat) -> CGFloat {
    let dx = ax - bx, dy = ay - by
    return (dx * dx + dy * dy).squareRoot()
}

/// Tier A: 60 accepted dust specks (only drawn at >= 128 px).
func dustStars() -> [Star] {
    var rng = RNG(s: starSeedA)
    var out: [Star] = []
    while out.count < 60 {
        let x = fieldMin + fieldSpan * rng.unit()
        let y = fieldMin + fieldSpan * rng.unit()
        let accept = 0.25 + 0.75 * bandWeight(x, y)
        guard rng.unit() < accept else { continue }
        let r = 1.0 + rng.unit()
        let color: UInt32 = rng.unit() < 0.70 ? 0xFFF4DC : 0xD6E4FF
        let alpha = 0.25 + 0.35 * rng.unit()
        out.append(Star(x: x, y: y, r: r, color: color, alpha: alpha))
    }
    return out
}

/// Tier B: 12 small stars, rejection-sampled, at least 60 units from every other B/C star.
/// At 64 px the caller takes only the first 6, which are identical to the full run.
func smallStars() -> [Star] {
    var rng = RNG(s: starSeedB)
    var out: [Star] = []
    var attempts = 0
    while out.count < 12 && attempts < 100_000 {
        attempts += 1
        let x = fieldMin + fieldSpan * rng.unit()
        let y = fieldMin + fieldSpan * rng.unit()
        let accept = 0.5 + 0.5 * bandWeight(x, y)
        guard rng.unit() < accept else { continue }
        let crowded =
            heroStars.contains { distance($0.x, $0.y, x, y) < starMinDistance } ||
            out.contains { distance($0.x, $0.y, x, y) < starMinDistance }
        if crowded { continue }
        let r = 2.6 + 1.8 * rng.unit()
        let alpha = 0.85 + 0.15 * rng.unit()
        out.append(Star(x: x, y: y, r: r, color: 0xFFE7A3, alpha: alpha))
    }
    if out.count < 12 { fail("could not place 12 small stars (placed \(out.count))") }
    return out
}

/// Apple-style continuous corners: straight edges, and each corner is a quarter superellipse
/// |u|^n + |v|^n = 1 with n = 3.2 that spans E = 1.528 * radius along each edge from the corner.
/// Sampled at 48 points per corner. E is clamped to half the shorter side.
func squircle(_ r: CGRect, radius: CGFloat) -> CGPath {
    let n: CGFloat = 3.2
    let e = min(1.528 * radius, r.width / 2, r.height / 2)
    let samples = 48
    let path = CGMutablePath()
    // (centre x, centre y, x sign, y sign, walk the quarter backwards?) — counter-clockwise order.
    let corners: [(cx: CGFloat, cy: CGFloat, sx: CGFloat, sy: CGFloat, reverse: Bool)] = [
        (r.maxX - e, r.maxY - e, 1, 1, false),     // top-right
        (r.minX + e, r.maxY - e, -1, 1, true),     // top-left
        (r.minX + e, r.minY + e, -1, -1, false),   // bottom-left
        (r.maxX - e, r.minY + e, 1, -1, true),     // bottom-right
    ]
    var started = false
    for c in corners {
        for k in 0...samples {
            let step = c.reverse ? samples - k : k
            let t = CGFloat(step) / CGFloat(samples) * CGFloat.pi / 2
            let x = c.cx + c.sx * e * pow(cos(t), 2 / n)
            let y = c.cy + c.sy * e * pow(sin(t), 2 / n)
            if !started {
                path.move(to: CGPoint(x: x, y: y))
                started = true
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
    }
    path.closeSubpath()
    return path
}

// ---- Rendering ------------------------------------------------------------------------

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

    let small = pixels <= 32     // tiny-size rules
    let k = CGFloat(pixels) / 1024.0
    func S(_ v: CGFloat) -> CGFloat { v * k }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: S(x), y: S(y), width: S(w), height: S(h))
    }
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: S(x), y: S(y)) }
    func lineWidth(_ v: CGFloat) -> CGFloat { max(S(v), 0.5) }
    func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient {
        CGGradient(colorsSpace: colorSpace,
                   colors: stops.map { $0.1 } as CFArray,
                   locations: stops.map { $0.0 })!
    }
    /// Radial fill centred on a design-space point with a design-space radius.
    func radial(_ stops: [(CGFloat, CGColor)], cx: CGFloat, cy: CGFloat, r: CGFloat) {
        ctx.drawRadialGradient(gradient(stops),
                               startCenter: point(cx, cy), startRadius: 0,
                               endCenter: point(cx, cy), endRadius: S(r),
                               options: [])
    }
    /// Rotated elliptical radial gradient (same technique as make_icon.swift's streak()).
    func streak(_ cx: CGFloat, _ cy: CGFloat, halfLength: CGFloat, halfWidth: CGFloat,
                angle: CGFloat, color: UInt32, peak: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: S(cx), y: S(cy))
        ctx.rotate(by: angle * .pi / 180)
        ctx.scaleBy(x: halfLength / halfWidth, y: 1)
        ctx.drawRadialGradient(
            gradient([(0.0, hexColor(color, alpha: peak)),
                      (0.5, hexColor(color, alpha: peak * 0.45)),
                      (1.0, hexColor(color, alpha: 0.0))]),
            startCenter: .zero, startRadius: 0,
            endCenter: .zero, endRadius: S(halfWidth),
            options: []
        )
        ctx.restoreGState()
    }
    func sparkle(_ h: Hero, coreFactor: CGFloat, coreAlpha: CGFloat) {
        let L = h.arm
        let tips: [(CGFloat, CGFloat)] = [(0, L), (L, 0), (0, -L), (-L, 0)]
        let path = CGMutablePath()
        path.move(to: point(h.x + tips[0].0, h.y + tips[0].1))
        for i in 0..<4 {
            let p0 = tips[i]
            let p1 = tips[(i + 1) % 4]
            // Control point: centre offset 0.08·L toward the midpoint of the two tips -> waisted arms.
            let mx = (p0.0 + p1.0) / 2
            let my = (p0.1 + p1.1) / 2
            let len = (mx * mx + my * my).squareRoot()
            let control = point(h.x + 0.08 * L * mx / len, h.y + 0.08 * L * my / len)
            path.addQuadCurve(to: point(h.x + p1.0, h.y + p1.1), control: control)
        }
        path.closeSubpath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.drawRadialGradient(
            gradient([(0.0, hexColor(0xFFFBEA)),
                      (0.45, hexColor(0xFFD566)),
                      (1.0, hexColor(0xF2B33D))]),
            startCenter: point(h.x, h.y), startRadius: 0,
            endCenter: point(h.x, h.y), endRadius: S(L),
            options: []
        )
        ctx.restoreGState()

        // Bright round core
        let coreR = coreFactor * L
        ctx.setFillColor(hexColor(0xFFFFFF, alpha: coreAlpha))
        ctx.fillEllipse(in: CGRect(x: S(h.x - coreR), y: S(h.y - coreR),
                                   width: S(2 * coreR), height: S(2 * coreR)))
    }

    // Hero stars for this size, with halo strength and core treatment.
    let heroes: [Hero]
    let haloAlpha: CGFloat          // peak alpha of the hero halo
    var haloRadiusFactor: CGFloat = 1.6   // ≤ 32 px halo radius, in units of the arm length
    var coreFactor: CGFloat = 0.14
    var coreAlpha: CGFloat = 0.95
    if pixels <= 16 {
        // Single off-centre hero, centre on a 16 px pixel centre (9.5, 9.5 from bottom-left).
        heroes = [Hero(x: 608, y: 608, arm: 150)]
        haloAlpha = 0.45
        haloRadiusFactor = 1.3
        coreFactor = 0.25
        coreAlpha = 1.0
    } else if small {
        // Centres snapped to 32 px pixel centres (16 + 32k).
        heroes = [Hero(x: 336, y: 688, arm: 78), Hero(x: 688, y: 368, arm: 51)]
        haloAlpha = 0.45
    } else if pixels == 64 {
        heroes = heroStars.map { Hero(x: $0.x, y: $0.y, arm: $0.arm * 1.25) }
        haloAlpha = 0.24
    } else {
        heroes = heroStars
        haloAlpha = 0.24
    }

    // ---- 1. Body: aluminium squircle, 100-unit margin -----------------------------
    let bodyPath = squircle(rect(100, 100, 824, 824), radius: S(185))

    ctx.saveGState()
    if small {
        ctx.setShadow(offset: CGSize(width: 0, height: S(-10)),
                      blur: S(14),
                      color: hexColor(0x000000, alpha: 0.30))
        ctx.setFillColor(hexColor(0xE9EAEE))
        ctx.addPath(bodyPath)
        ctx.fillPath()
    } else {
        // ambient
        ctx.setShadow(offset: CGSize(width: 0, height: S(-18)),
                      blur: S(36),
                      color: hexColor(0x000000, alpha: 0.22))
        ctx.setFillColor(hexColor(0xE9EAEE))
        ctx.addPath(bodyPath)
        ctx.fillPath()
        // contact
        ctx.setShadow(offset: CGSize(width: 0, height: S(-4)),
                      blur: S(8),
                      color: hexColor(0x000000, alpha: 0.20))
        ctx.addPath(bodyPath)
        ctx.fillPath()
    }
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    // 16 px: lighter two-stop body so the rim reads as a light frame against dark backgrounds.
    let bodyStops: [(CGFloat, CGColor)] = pixels <= 16
        ? [(0.0, hexColor(0xD5D8DE)), (1.0, hexColor(0xFFFFFF))]
        : [(0.00, hexColor(0xC4C7CE)), (0.45, hexColor(0xE3E5EA)), (1.00, hexColor(0xFBFBFD))]
    ctx.drawLinearGradient(
        gradient(bodyStops),
        start: point(512, 100),
        end: point(512, 924),
        options: []
    )
    // Bottom edge darkening so the silhouette holds on the light strip.
    ctx.drawLinearGradient(
        gradient([(0.0, hexColor(0x000000, alpha: 0.10)),
                  (1.0, hexColor(0x000000, alpha: 0.0))]),
        start: point(512, 100),
        end: point(512, 220),
        options: []
    )
    if !small {
        // Inner rim light: a 5-unit stroke inset by 4 units, fading down the body.
        let rimPath = squircle(rect(104, 104, 816, 816), radius: S(182))
        ctx.addPath(rimPath)
        ctx.setLineWidth(S(5))
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        let midLocation: CGFloat = (512 - 100) / (920 - 100)   // y = 512 along the 100 → 920 ramp
        ctx.drawLinearGradient(
            gradient([(0.0, hexColor(0xFFFFFF, alpha: 0.0)),
                      (midLocation, hexColor(0xFFFFFF, alpha: 0.10)),
                      (1.0, hexColor(0xFFFFFF, alpha: 0.85))]),
            start: point(512, 100),
            end: point(512, 920),
            options: []
        )
    }
    ctx.restoreGState()

    // Top lip highlight: a 2.5-unit line just inside the top edge, fading out by y=780.
    if !small {
        ctx.saveGState()
        ctx.addPath(bodyPath)
        ctx.clip()
        ctx.addPath(squircle(rect(101.5, 101.5, 821, 821), radius: S(183.5)))
        ctx.setLineWidth(S(2.5))
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(
            gradient([(0.0, hexColor(0xFFFFFF, alpha: 0.9)),
                      (1.0, hexColor(0xFFFFFF, alpha: 0.0))]),
            start: point(512, 924),
            end: point(512, 780),
            options: []
        )
        ctx.restoreGState()
    }

    // Outer edge (slightly stronger at small sizes so the silhouette holds)
    ctx.saveGState()
    ctx.addPath(bodyPath)
    // 16 px: darker, 16-unit stroke (the lineWidth helper floors it at 0.5 px).
    ctx.setStrokeColor(hexColor(0x000000, alpha: pixels <= 16 ? 0.30 : (pixels <= 64 ? 0.22 : 0.16)))
    ctx.setLineWidth(pixels <= 16 ? lineWidth(16) : lineWidth(2))
    ctx.strokePath()
    ctx.restoreGState()

    // ---- 2. Black glass bezel -------------------------------------------------------
    let bezelRect = small ? rect(160, 160, 704, 704) : rect(166, 166, 692, 692)
    let bezelPath = squircle(bezelRect, radius: S(150))

    ctx.saveGState()
    ctx.addPath(bezelPath)
    ctx.clip()
    ctx.drawLinearGradient(
        gradient([(0.0, hexColor(0x0B0C10)),
                  (1.0, hexColor(0x24262D))]),
        start: CGPoint(x: bezelRect.midX, y: bezelRect.minY),
        end: CGPoint(x: bezelRect.midX, y: bezelRect.maxY),
        options: []
    )
    if pixels >= 128 {
        // Top highlight: 3-unit stroke along the bezel edge, fading out by the bezel's middle.
        ctx.addPath(bezelPath)
        ctx.setLineWidth(lineWidth(3))
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(
            gradient([(0.0, hexColor(0xFFFFFF, alpha: 0.28)),
                      (1.0, hexColor(0xFFFFFF, alpha: 0.0))]),
            start: CGPoint(x: bezelRect.midX, y: bezelRect.maxY),
            end: CGPoint(x: bezelRect.midX, y: bezelRect.midY),
            options: []
        )
    }
    ctx.restoreGState()

    // ---- 3. Screen: the night sky ---------------------------------------------------
    let screenRect = small ? rect(176, 176, 672, 672) : rect(182, 182, 660, 660)
    let screenPath = squircle(screenRect, radius: S(128))

    ctx.saveGState()
    ctx.addPath(screenPath)
    ctx.clip()

    // a. Sky base, bottom → top
    ctx.drawLinearGradient(
        gradient([(0.00, hexColor(0x1A4A9E)),
                  (0.35, hexColor(0x113277)),
                  (0.70, hexColor(0x0A2156)),
                  (1.00, hexColor(0x061335))]),
        start: CGPoint(x: screenRect.midX, y: screenRect.minY),
        end: CGPoint(x: screenRect.midX, y: screenRect.maxY),
        options: []
    )

    // b. Galaxy band (+24°) and accents
    streak(520, 500, halfLength: 520, halfWidth: 150, angle: bandAngleDegrees,
           color: 0x2F6FD6, peak: small ? 0.55 : 0.45)                       // outer haze
    if !small {
        streak(520, 500, halfLength: 380, halfWidth: 70, angle: bandAngleDegrees,
               color: 0x5E9AF0, peak: 0.45)                                  // inner band
        streak(520, 500, halfLength: 240, halfWidth: 26, angle: bandAngleDegrees,
               color: 0xA9CBFF, peak: 0.28)                                  // bright lane
    }
    if pixels > 16 {                                                         // no warm core at 16 px
        streak(560, 518, halfLength: 170, halfWidth: 58, angle: bandAngleDegrees,
               color: 0xFFC26A, peak: small ? 0.35 : 0.42)                   // warm core
    }
    if !small {
        streak(560, 518, halfLength: 60, halfWidth: 18, angle: bandAngleDegrees,
               color: 0xFFE6B0, peak: 0.35)                                  // hot centre
        streak(380, 380, halfLength: 300, halfWidth: 90, angle: bandAngleDegrees,
               color: 0x5B4BC4, peak: 0.18)                                  // violet accent
    }

    // c. Stars
    if pixels >= 128 {
        for s in dustStars() {
            ctx.setFillColor(hexColor(s.color, alpha: s.alpha))
            ctx.fillEllipse(in: CGRect(x: S(s.x - s.r), y: S(s.y - s.r),
                                       width: S(2 * s.r), height: S(2 * s.r)))
        }
    }
    if pixels >= 64 {
        let count = pixels >= 128 ? 12 : 6
        for s in smallStars().prefix(count) {
            radial([(0.0, hexColor(0xFFD27A, alpha: 0.28)),
                    (1.0, hexColor(0xFFD27A, alpha: 0.0))],
                   cx: s.x, cy: s.y, r: 3.2 * s.r)
            ctx.setFillColor(hexColor(s.color, alpha: s.alpha))
            ctx.fillEllipse(in: CGRect(x: S(s.x - s.r), y: S(s.y - s.r),
                                       width: S(2 * s.r), height: S(2 * s.r)))
        }
    }
    for h in heroes {
        if pixels <= 32 {
            radial([(0.0, hexColor(0xFFCB5C, alpha: haloAlpha)),
                    (1.0, hexColor(0xFFCB5C, alpha: 0.0))],
                   cx: h.x, cy: h.y, r: haloRadiusFactor * h.arm)
        } else {
            // Tighter halo that falls off faster: 1.35·L, with a mid stop at 0.4.
            radial([(0.0, hexColor(0xFFCB5C, alpha: haloAlpha)),
                    (0.4, hexColor(0xFFCB5C, alpha: 0.10)),
                    (1.0, hexColor(0xFFCB5C, alpha: 0.0))],
                   cx: h.x, cy: h.y, r: 1.35 * h.arm)
        }
        sparkle(h, coreFactor: coreFactor, coreAlpha: coreAlpha)
    }

    // Recessed glass: inner shadow cast down from the top bezel edge, inside the screen clip.
    if pixels >= 64 {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: S(-5)),
                      blur: S(18),
                      color: hexColor(0x000000, alpha: 0.38))
        let outside = CGMutablePath()
        outside.addRect(rect(-200, -200, 1424, 1424))
        outside.addPath(screenPath)          // even-odd: the screen itself becomes a hole
        ctx.addPath(outside)
        ctx.setFillColor(hexColor(0x000000))
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()
    }

    // Glass catch on the bottom inner edge of the screen (light from the top), pixels >= 128.
    if pixels >= 128 {
        ctx.saveGState()
        ctx.addPath(screenPath)
        ctx.setLineWidth(lineWidth(3))
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        ctx.drawLinearGradient(
            gradient([(0.0, hexColor(0xFFFFFF, alpha: 0.14)),
                      (1.0, hexColor(0xFFFFFF, alpha: 0.0))]),
            start: CGPoint(x: screenRect.midX, y: screenRect.minY),
            end: CGPoint(x: screenRect.midX, y: screenRect.minY + S(60)),
            options: []
        )
        ctx.restoreGState()
    }

    // d. Glass (all gradients derive from the actual screen rect, so nothing is left unlit at the top)
    if !small {
        ctx.drawLinearGradient(
            gradient([(0.0, hexColor(0xFFFFFF, alpha: 0.10)),
                      (1.0, hexColor(0xFFFFFF, alpha: 0.0))]),
            start: CGPoint(x: screenRect.midX, y: screenRect.maxY),
            end: CGPoint(x: screenRect.midX, y: screenRect.maxY - 0.45 * screenRect.height),
            options: [.drawsBeforeStartLocation]
        )
        ctx.drawRadialGradient(
            gradient([(0.0, hexColor(0x000000, alpha: 0.0)),
                      (1.0, hexColor(0x000000, alpha: 0.22))]),
            startCenter: CGPoint(x: screenRect.midX, y: screenRect.midY), startRadius: S(280),
            endCenter: CGPoint(x: screenRect.midX, y: screenRect.midY), endRadius: S(470),
            options: [.drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // e. Screen edge
    ctx.saveGState()
    ctx.addPath(screenPath)
    ctx.setStrokeColor(hexColor(0x000000, alpha: 0.55))
    ctx.setLineWidth(lineWidth(2))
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

// ---- main -----------------------------------------------------------------------------

let arguments = CommandLine.arguments
guard arguments.count == 2 else {
    fail("usage: swift tools/icons/starry/make_icon.swift <outdir>")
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
func image(forPixels pixels: Int) -> CGImage {
    if let cached = rendered[pixels] { return cached }
    let made = renderIcon(pixels: pixels)
    rendered[pixels] = made
    return made
}

for entry in entries {
    writePNG(image(forPixels: entry.pixels), to: iconsetDir.appendingPathComponent(entry.name))
}
print("wrote \(entries.count) PNGs to \(iconsetDir.path)")

// Convenience copies for review
for (name, pixels) in [("icon_1024.png", 1024), ("icon_32.png", 32), ("icon_16.png", 16)] {
    writePNG(image(forPixels: pixels), to: outDir.appendingPathComponent(name))
}
print("wrote icon_1024.png, icon_32.png, icon_16.png to \(outDir.path)")

try? fm.removeItem(at: icnsURL)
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
