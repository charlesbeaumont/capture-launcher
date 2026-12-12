// Capture app icon (woodblock launcher bar with carved caret) with washi/hanko texture,
// in traditional Japanese colours (dentō-shoku, as catalogued on nipponcolors.com).
//
// Texture matches Cassini's `Scripts/icon-star.swift`: washi paper (fine grain + kozo fibres),
// woodblock printed ink (soft pigment mottling, paper show-through specks, 3px pooled rim),
// and seeded xorshift randomness so every render is identical.
//
// Colours (nipponcolors.com):
//   SHIRONERI 白練 #FCFAF2   TORINOKO 鳥の子 #DAC9A6   KINARI 生成 #FBFAF5
//   KON 紺 #0F2540           SUMI 墨 #1C1C1C           SYOJYOHI 猩々緋 #E83015
//   ENJI 臙脂 #9F353A        KAKISHIBU 柿渋 #A35E47    UGUISU 鶯 #6C6A2D
//   KUCHIBA 朽葉 #E2943B     BENGARA 弁柄 #9A5034
//
// Usage:
//   swift scripts/icon-capture.swift <out-dir> [variant …]   (no names: all variants)
//   swift scripts/icon-capture.swift --tray <out-path>       (menu bar template PNG)
import AppKit
import CoreGraphics

struct Variant {
    let name: String
    let tile: UInt32
    let ink: UInt32
    let note: String
}

let variants: [Variant] = [
    Variant(name: "1-kon-shironeri", tile: 0xFCFAF2, ink: 0x0F2540, note: "Kon (deep navy) on Shironeri"),
    Variant(name: "2-shironeri-kon", tile: 0x0F2540, ink: 0xFCFAF2, note: "Shironeri on Kon (deep navy)"),
    Variant(name: "3-sumi-kinari", tile: 0xFBFAF5, ink: 0x1C1C1C, note: "Sumi (ink) on Kinari"),
    Variant(name: "4-syojyohi-shironeri", tile: 0xFCFAF2, ink: 0xE83015, note: "Syojyohi (hanko vermilion) on Shironeri"),
    Variant(name: "5-enji-shironeri", tile: 0xFCFAF2, ink: 0x9F353A, note: "Enji (deep carmine) on Shironeri"),
    Variant(name: "6-kakishibu-torinoko", tile: 0xDAC9A6, ink: 0xA35E47, note: "Kakishibu (persimmon) on Torinoko"),
    Variant(name: "7-uguisu-torinoko", tile: 0xDAC9A6, ink: 0x6C6A2D, note: "Uguisu (olive) on Torinoko"),
    Variant(name: "8-kuchiba-kon", tile: 0x0F2540, ink: 0xE2943B, note: "Kuchiba (amber) on Kon"),
]

let args = Array(CommandLine.arguments.dropFirst())
let outDir = args.first ?? "."
let wanted = Set(args.dropFirst())

let size: CGFloat = 1024
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let radius: CGFloat = 185

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: a
    )
}

/// Slightly darker/lighter version of a colour, for the tile's faint vertical gradient.
func shade(_ hex: UInt32, _ f: CGFloat) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255
    let g = CGFloat((hex >> 8) & 0xFF) / 255
    let b = CGFloat(hex & 0xFF) / 255
    return CGColor(srgbRed: min(1, r * f), green: min(1, g * f), blue: min(1, b * f), alpha: 1)
}

func luminance(_ hex: UInt32) -> CGFloat {
    0.2126 * CGFloat((hex >> 16) & 0xFF) / 255
        + 0.7152 * CGFloat((hex >> 8) & 0xFF) / 255
        + 0.0722 * CGFloat(hex & 0xFF) / 255
}

/// Deterministic random numbers (xorshift), so every render is identical.
struct RNG {
    var s: UInt64
    mutating func next() -> CGFloat {
        s ^= s << 13
        s ^= s >> 7
        s ^= s << 17
        return CGFloat(s % 1_000_000) / 1_000_000
    }
}

/// Maps normalized 0..100 tile coordinates (y-down) into CoreGraphics 1024×1024 (y-up, tile 100..924),
/// with a tiny seeded hand-cut nudge so edges never look machine-perfect.
func pt(_ nx: CGFloat, _ ny: CGFloat, jitter: CGFloat = 4.5, rng: inout RNG) -> CGPoint {
    let x = 100 + (nx / 100.0) * 824.0 + (rng.next() - 0.5) * jitter
    let y = 924 - (ny / 100.0) * 824.0 + (rng.next() - 0.5) * jitter
    return CGPoint(x: x, y: y)
}

/// Woodblock launcher bar (~70% wide × ~36% tall) with a hand-carved caret slot on the left.
/// Both outer pill and carved caret carry subtle organic nudges so the whole mark reads
/// as a single hand-carved stamp; even-odd clipping punches the caret cleanly to paper.
func captureBarMark(jitterScale: CGFloat = 1.0, rng: inout RNG) -> CGPath {
    let p = CGMutablePath()
    let j = jitterScale

    // Outer rounded pill: centred at (50, 50), spanning x ≈ 15..85, y ≈ 32..68
    let topL = pt(33, 32, jitter: 4.5 * j, rng: &rng)
    let topR = pt(67, 32, jitter: 4.5 * j, rng: &rng)
    let botR = pt(67, 68, jitter: 4.5 * j, rng: &rng)
    let botL = pt(33, 68, jitter: 4.5 * j, rng: &rng)

    p.move(to: topL)
    p.addQuadCurve(to: topR, control: pt(50, 31.4, jitter: 3.5 * j, rng: &rng))
    p.addCurve(
        to: botR,
        control1: pt(90.5, 32, jitter: 4.5 * j, rng: &rng),
        control2: pt(90.5, 68, jitter: 4.5 * j, rng: &rng)
    )
    p.addQuadCurve(to: botL, control: pt(50, 68.6, jitter: 3.5 * j, rng: &rng))
    p.addCurve(
        to: topL,
        control1: pt(9.5, 68, jitter: 4.5 * j, rng: &rng),
        control2: pt(9.5, 32, jitter: 4.5 * j, rng: &rng)
    )
    p.closeSubpath()

    // Inner hand-carved caret slot (left third, bold enough to stay crisp at 32px)
    let sTopL = pt(29.0, 41.2, jitter: 2.5 * j, rng: &rng)
    let sTopR = pt(34.4, 41.2, jitter: 2.5 * j, rng: &rng)
    let sBotR = pt(34.4, 58.8, jitter: 2.5 * j, rng: &rng)
    let sBotL = pt(29.0, 58.8, jitter: 2.5 * j, rng: &rng)

    p.move(to: sTopL)
    p.addCurve(
        to: sTopR,
        control1: pt(29.0, 37.8, jitter: 2.0 * j, rng: &rng),
        control2: pt(34.4, 37.8, jitter: 2.0 * j, rng: &rng)
    )
    p.addQuadCurve(to: sBotR, control: pt(34.6, 50.0, jitter: 2.0 * j, rng: &rng))
    p.addCurve(
        to: sBotL,
        control1: pt(34.4, 62.2, jitter: 2.0 * j, rng: &rng),
        control2: pt(29.0, 62.2, jitter: 2.0 * j, rng: &rng)
    )
    p.addQuadCurve(to: sTopL, control: pt(28.8, 50.0, jitter: 2.0 * j, rng: &rng))
    p.closeSubpath()

    return p
}

func render(_ v: Variant) -> CGImage {
    var rng = RNG(s: 0x5EED_CA97)
    let ctx = CGContext(
        data: nil,
        width: Int(size),
        height: Int(size),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    let tile = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)
    let darkTile = luminance(v.tile) < 0.45

    // Soft drop shadow (offset 10px down, blur 24, black 28%)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgb(0x000000, 0.28))
    ctx.addPath(tile)
    ctx.setFillColor(rgb(v.tile))
    ctx.fillPath()
    ctx.restoreGState()

    // Clipped to tile
    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()

    // Barely visible vertical paper gradient (95% to 103% brightness)
    let grad = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [shade(v.tile, 0.95), shade(v.tile, 1.03)] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])

    // Washi grain (~70,000 tiny 1-3px specks)
    for _ in 0..<70_000 {
        let x = 100 + rng.next() * 824
        let y = 100 + rng.next() * 824
        let s = 1 + rng.next() * 2.2
        let light = rng.next() > 0.5
        ctx.setFillColor(
            light ? rgb(0xFFFFFF, 0.05 + rng.next() * 0.05) : rgb(0x5A4630, 0.035 + rng.next() * 0.04)
        )
        ctx.fill(CGRect(x: x, y: y, width: s, height: s))
    }

    // Long kozo fibres (~70 curved strokes)
    ctx.setLineCap(.round)
    for _ in 0..<70 {
        let x = 100 + rng.next() * 824
        let y = 100 + rng.next() * 824
        let len = 60 + rng.next() * 170
        let ang = rng.next() * .pi
        let bend = (rng.next() - 0.5) * 50
        ctx.move(to: CGPoint(x: x, y: y))
        ctx.addQuadCurve(
            to: CGPoint(x: x + cos(ang) * len, y: y + sin(ang) * len),
            control: CGPoint(x: x + cos(ang) * len / 2 + bend, y: y + sin(ang) * len / 2 - bend)
        )
        ctx.setStrokeColor(darkTile ? rgb(0xFFFFFF, 0.06) : rgb(0x6B5536, 0.07 + rng.next() * 0.05))
        ctx.setLineWidth(1.2 + rng.next() * 1.4)
        ctx.strokePath()
    }

    // Printed woodblock mark
    let shape = captureBarMark(rng: &rng)
    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip(using: .evenOdd)
    ctx.setFillColor(rgb(v.ink))
    ctx.fill(body)

    // Ink mottling (~260 soft blotches)
    for _ in 0..<260 {
        let x = 160 + rng.next() * 704
        let y = 260 + rng.next() * 504
        let r = 30 + rng.next() * 90
        if darkTile {
            ctx.setFillColor(rng.next() > 0.5 ? rgb(0xFFFFFF, 0.05) : rgb(v.tile, 0.035))
        } else {
            ctx.setFillColor(rng.next() > 0.5 ? rgb(0xFFFFFF, 0.025) : rgb(0x000000, 0.03))
        }
        ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    // Paper showing through (~26,000 specks inside the mark)
    for _ in 0..<26_000 {
        let x = 160 + rng.next() * 704
        let y = 260 + rng.next() * 504
        let s = 1 + rng.next() * 2.6
        ctx.setFillColor(rgb(v.tile, darkTile ? 0.05 + rng.next() * 0.12 : 0.10 + rng.next() * 0.22))
        ctx.fill(CGRect(x: x, y: y, width: s, height: s))
    }
    ctx.restoreGState()

    // Stamp rim (3px slightly darker where ink pools at edge)
    ctx.addPath(shape)
    ctx.setStrokeColor(darkTile ? rgb(v.tile, 0.25) : rgb(0x000000, 0.10))
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.restoreGState()

    // Faint white inner edge on dark tiles
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: 1.5, dy: 1.5), cornerWidth: radius - 1, cornerHeight: radius - 1, transform: nil))
    ctx.setStrokeColor(rgb(0xFFFFFF, darkTile ? 0.16 : 0.0))
    ctx.setLineWidth(3)
    ctx.strokePath()

    return ctx.makeImage()!
}

/// Monochrome template icon for the macOS menu bar (44×44 px @2x -> 22×22 pt,
/// pill fills ~38×21 px horizontally so the carved caret stays razor-sharp).
func renderTray() -> CGImage {
    var rng = RNG(s: 0x5EED_CA97)
    let s: CGFloat = 44
    let ctx = CGContext(
        data: nil,
        width: Int(s),
        height: Int(s),
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    // The pill spans ~620px wide centred at (512, 512); map 680px -> 44px
    // so it has clean 2-3px breathing room on left/right and crisp ~2.5px caret.
    ctx.scaleBy(x: s / 680, y: s / 680)
    ctx.translateBy(x: -172, y: -172)
    let shape = captureBarMark(jitterScale: 0, rng: &rng)
    ctx.addPath(shape)
    ctx.setFillColor(rgb(0x000000, 1))
    ctx.fillPath(using: .evenOdd)
    return ctx.makeImage()!
}

if args.first == "--tray" {
    let outPath = args.dropFirst().first ?? "TrayIcon.png"
    let url = URL(fileURLWithPath: outPath)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let data = NSBitmapImageRep(cgImage: renderTray()).representation(using: .png, properties: [:])!
    try data.write(to: url)
    print("tray  \(outPath)")
} else {
    try FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
    for v in variants where wanted.isEmpty || wanted.contains(v.name) {
        let url = URL(fileURLWithPath: outDir).appendingPathComponent("\(v.name).png")
        let data = NSBitmapImageRep(cgImage: render(v)).representation(using: .png, properties: [:])!
        try data.write(to: url)
        print("\(v.name)  \(v.note)")
    }
}
