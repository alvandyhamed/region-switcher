// Renders the app icon into an .iconset folder.
// Design: glossy globe on a deep indigo→teal squircle, with two flag badges
// linked by curved "swap" arrows.
// Usage: swift scripts/make-icon.swift <output.iconset> [preview.png]
import AppKit

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args[1])
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func drawIcon(in ctx: CGContext, size s: CGFloat) {
    // Everything is laid out on a 1024 grid, then scaled.
    ctx.saveGState()
    ctx.scaleBy(x: s / 1024, y: s / 1024)

    // --- Background squircle (Apple grid: 824pt body, 100pt margin)
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.35).cgColor)
    ctx.addPath(squircle); ctx.setFillColor(color(0x1B1F5E).cgColor); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle); ctx.clip()
    let bg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                        colors: [color(0x3A2C9E).cgColor, color(0x2353C9).cgColor, color(0x10B5C9).cgColor] as CFArray,
                        locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 200, y: 924), end: CGPoint(x: 824, y: 100), options: [])
    // soft light bloom top-left
    let bloom = CGGradient(colorsSpace: nil, colors: [color(0xFFFFFF, 0.28).cgColor, color(0xFFFFFF, 0).cgColor] as CFArray,
                           locations: [0, 1])!
    ctx.drawRadialGradient(bloom, startCenter: CGPoint(x: 300, y: 860), startRadius: 0,
                           endCenter: CGPoint(x: 300, y: 860), endRadius: 520, options: [])
    ctx.restoreGState()

    // --- Globe
    let center = CGPoint(x: 512, y: 500)
    let r: CGFloat = 250
    let globeRect = CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: color(0x07103A, 0.55).cgColor)
    ctx.addEllipse(in: globeRect); ctx.setFillColor(color(0x1E88E5).cgColor); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addEllipse(in: globeRect); ctx.clip()
    let ocean = CGGradient(colorsSpace: nil,
                           colors: [color(0x7FE3FF).cgColor, color(0x2196F3).cgColor, color(0x0D3B8C).cgColor] as CFArray,
                           locations: [0, 0.55, 1])!
    ctx.drawRadialGradient(ocean, startCenter: CGPoint(x: center.x - 90, y: center.y + 110), startRadius: 0,
                           endCenter: center, endRadius: r * 1.05, options: [.drawsAfterEndLocation])

    // Continents (stylised blobs)
    let land = NSBezierPath()
    func blob(_ pts: [(CGFloat, CGFloat)]) {
        let p = pts.map { CGPoint(x: center.x + $0.0 * r, y: center.y + $0.1 * r) }
        land.move(to: p[0])
        for i in 0..<p.count {
            let a = p[i], b = p[(i + 1) % p.count]
            let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            land.curve(to: mid, controlPoint1: a, controlPoint2: a)
        }
        land.close()
    }
    // Europe + Africa
    blob([(-0.05, 0.78), (0.30, 0.82), (0.42, 0.55), (0.25, 0.38), (0.48, 0.20), (0.52, -0.10),
          (0.30, -0.55), (0.10, -0.70), (0.02, -0.35), (-0.18, -0.05), (-0.25, 0.25), (-0.10, 0.45)])
    // Americas edge
    blob([(-0.98, 0.40), (-0.62, 0.62), (-0.48, 0.30), (-0.70, 0.05), (-0.55, -0.30), (-0.72, -0.70), (-1.0, -0.40)])
    // Asia edge
    blob([(0.62, 0.78), (1.0, 0.65), (1.0, 0.05), (0.78, 0.15), (0.62, 0.40)])
    let landGrad = NSGradient(colors: [color(0xB8F5A0), color(0x3DBE6B), color(0x1D7F49)])!
    landGrad.draw(in: land, angle: -60)

    // Grid lines
    ctx.setStrokeColor(color(0xFFFFFF, 0.22).cgColor)
    ctx.setLineWidth(5)
    for w in [0.42, 1.15] as [CGFloat] {                  // meridians
        ctx.strokeEllipse(in: CGRect(x: center.x - w * r / 2, y: center.y - r, width: w * r, height: 2 * r))
    }
    ctx.move(to: CGPoint(x: center.x, y: center.y - r)); ctx.addLine(to: CGPoint(x: center.x, y: center.y + r))
    ctx.strokePath()
    for k in [-0.5, 0.0, 0.5] as [CGFloat] {             // parallels
        let y = center.y + k * r
        let half = r * sqrt(1 - k * k)
        ctx.move(to: CGPoint(x: center.x - half, y: y)); ctx.addLine(to: CGPoint(x: center.x + half, y: y))
        ctx.strokePath()
    }
    // Specular highlight + terminator shading
    let shine = CGGradient(colorsSpace: nil, colors: [color(0xFFFFFF, 0.55).cgColor, color(0xFFFFFF, 0).cgColor] as CFArray,
                           locations: [0, 1])!
    ctx.drawRadialGradient(shine, startCenter: CGPoint(x: center.x - 110, y: center.y + 130), startRadius: 0,
                           endCenter: CGPoint(x: center.x - 110, y: center.y + 130), endRadius: 170, options: [])
    let shade = CGGradient(colorsSpace: nil, colors: [color(0x000000, 0).cgColor, color(0x020A2A, 0.45).cgColor] as CFArray,
                           locations: [0.55, 1])!
    ctx.drawRadialGradient(shade, startCenter: CGPoint(x: center.x - 60, y: center.y + 70), startRadius: 0,
                           endCenter: center, endRadius: r * 1.02, options: [])
    ctx.restoreGState()

    // Rim
    ctx.setStrokeColor(color(0xFFFFFF, 0.35).cgColor); ctx.setLineWidth(6)
    ctx.strokeEllipse(in: globeRect.insetBy(dx: 3, dy: 3))

    // --- Swap arrows orbiting the globe
    func arc(from a0: CGFloat, to a1: CGFloat) {
        let R: CGFloat = 318
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 12, color: color(0x000000, 0.3).cgColor)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.setStrokeColor(color(0xFFFFFF).cgColor)
        ctx.setLineWidth(30); ctx.setLineCap(.round)
        ctx.addArc(center: center, radius: R, startAngle: a0, endAngle: a1, clockwise: false)
        ctx.strokePath()
        // arrow head at a1, pointing counter-clockwise
        let tip = CGPoint(x: center.x + R * cos(a1), y: center.y + R * sin(a1))
        let tangent = CGPoint(x: -sin(a1), y: cos(a1))
        let normal = CGPoint(x: cos(a1), y: sin(a1))
        let len: CGFloat = 80, wid: CGFloat = 46
        let head = CGMutablePath()
        head.move(to: CGPoint(x: tip.x + tangent.x * len * 0.6, y: tip.y + tangent.y * len * 0.6))
        head.addLine(to: CGPoint(x: tip.x - tangent.x * len * 0.4 + normal.x * wid, y: tip.y - tangent.y * len * 0.4 + normal.y * wid))
        head.addLine(to: CGPoint(x: tip.x - tangent.x * len * 0.4 - normal.x * wid, y: tip.y - tangent.y * len * 0.4 - normal.y * wid))
        head.closeSubpath()
        ctx.addPath(head); ctx.setFillColor(color(0xFFFFFF).cgColor); ctx.setLineJoin(.round)
        ctx.setStrokeColor(color(0xFFFFFF).cgColor)
        ctx.setLineWidth(12); ctx.drawPath(using: .fillStroke)
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }
    let deg = CGFloat.pi / 180
    arc(from: -20 * deg, to: 22 * deg)    // right side, going up
    arc(from: 160 * deg, to: 202 * deg)   // left side, going down

    // --- Flag badges
    func badge(_ flag: String, at p: CGPoint) {
        let br: CGFloat = 92
        let rect = CGRect(x: p.x - br, y: p.y - br, width: 2 * br, height: 2 * br)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 22, color: color(0x000000, 0.4).cgColor)
        ctx.addEllipse(in: rect); ctx.setFillColor(color(0xFFFFFF).cgColor); ctx.fillPath()
        ctx.restoreGState()
        let font = NSFont.systemFont(ofSize: 112)
        let str = NSAttributedString(string: flag, attributes: [.font: font])
        let sz = str.size()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        str.draw(at: CGPoint(x: p.x - sz.width / 2, y: p.y - sz.height / 2 + 4))
        NSGraphicsContext.restoreGraphicsState()
    }
    badge("🇩🇪", at: CGPoint(x: 752, y: 752))
    badge("🇹🇷", at: CGPoint(x: 272, y: 248))

    ctx.restoreGState()
}

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let g = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = g
    g.cgContext.interpolationQuality = .high
    drawIcon(in: g.cgContext, size: CGFloat(px))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for base in [16, 32, 128, 256, 512] {
    try! render(base).write(to: out.appendingPathComponent("icon_\(base)x\(base).png"))
    try! render(base * 2).write(to: out.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
if args.count > 2 { try! render(1024).write(to: URL(fileURLWithPath: args[2])) }
