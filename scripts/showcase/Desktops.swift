import AppKit

/// Made-up desktops for the showcase: nothing here comes from a real screen.
struct Desktop {
    let app: String
    let icon: String
    let colors: [UInt32]
    let window: CGRect
    let paint: (CGContext, CGRect) -> Void
}

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func fill(_ ctx: CGContext, _ rect: CGRect, _ color: CGColor, radius: CGFloat = 0) {
    ctx.setFillColor(color)
    let r = min(radius, rect.width / 2, rect.height / 2)
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
    ctx.fillPath()
}

/// Draws text in a context whose y points down.
func text(_ ctx: CGContext, _ string: String, at point: CGPoint, font: NSFont, color: CGColor) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    (string as NSString).draw(at: point, withAttributes: [.font: font, .foregroundColor: NSColor(cgColor: color)!])
    NSGraphicsContext.restoreGraphicsState()
}

let desktops: [Desktop] = [
    Desktop(app: "Safari", icon: "/Applications/Safari.app", colors: [0x2E6F8E, 0x7FC4C9, 0xF2D6A2],
            window: CGRect(x: 190, y: 110, width: 1130, height: 740)) { ctx, box in
        fill(ctx, box, rgb(0xFBFBFA))
        fill(ctx, CGRect(x: box.minX, y: box.minY, width: box.width, height: 50), rgb(0xECECEA))
        fill(ctx, CGRect(x: box.midX - 210, y: box.minY + 11, width: 420, height: 28), rgb(0xDCDCD9), radius: 8)
        fill(ctx, CGRect(x: box.minX + 70, y: box.minY + 110, width: 430, height: 34), rgb(0x24343B), radius: 8)
        fill(ctx, CGRect(x: box.minX + 70, y: box.minY + 156, width: 330, height: 34), rgb(0x24343B), radius: 8)
        for i in 0..<3 { fill(ctx, CGRect(x: box.minX + 70, y: box.minY + 222 + CGFloat(i) * 24, width: 400 - CGFloat(i) * 60, height: 11), rgb(0xC5CBCC), radius: 5) }
        fill(ctx, CGRect(x: box.minX + 70, y: box.minY + 316, width: 132, height: 40), rgb(0x2E6F8E), radius: 20)
        fill(ctx, CGRect(x: box.minX + 580, y: box.minY + 100, width: 480, height: 280), rgb(0xF2C98A), radius: 18)
        fill(ctx, CGRect(x: box.minX + 640, y: box.minY + 170, width: 210, height: 210), rgb(0xE58E5B), radius: 105)
        for i in 0..<3 { fill(ctx, CGRect(x: box.minX + 70 + CGFloat(i) * 338, y: box.minY + 440, width: 314, height: 230), rgb([0xDDEBEA, 0xF5E6D0, 0xE3E6EE][i]), radius: 16) }
    },
    Desktop(app: "Notes", icon: "/System/Applications/Notes.app", colors: [0x4F6B4A, 0xA9BC8B, 0xF1E3B8],
            window: CGRect(x: 270, y: 140, width: 970, height: 660)) { ctx, box in
        fill(ctx, box, rgb(0xFFFFFF))
        fill(ctx, CGRect(x: box.minX, y: box.minY, width: 280, height: box.height), rgb(0xF3F1EB))
        for i in 0..<6 {
            let y = box.minY + 64 + CGFloat(i) * 72
            if i == 0 { fill(ctx, CGRect(x: box.minX + 12, y: y - 6, width: 256, height: 62), rgb(0xF6D776), radius: 10) }
            fill(ctx, CGRect(x: box.minX + 28, y: y + 8, width: 150 - CGFloat(i * 37 % 60), height: 11), rgb(0x55524A), radius: 5)
            fill(ctx, CGRect(x: box.minX + 28, y: y + 30, width: 200 - CGFloat(i * 53 % 70), height: 9), rgb(0xBDB8AA), radius: 4)
        }
        fill(ctx, CGRect(x: box.minX + 330, y: box.minY + 74, width: 300, height: 26), rgb(0x33312C), radius: 7)
        for i in 0..<9 where i != 4 {
            fill(ctx, CGRect(x: box.minX + 330, y: box.minY + 136 + CGFloat(i) * 32, width: 560 - CGFloat(i * 97 % 210), height: 11), rgb(0xCFCBC0), radius: 5)
        }
    },
    Desktop(app: "Music", icon: "/System/Applications/Music.app", colors: [0x6E2F3C, 0xD9705F, 0xF7C59A],
            window: CGRect(x: 210, y: 120, width: 1090, height: 720)) { ctx, box in
        fill(ctx, box, rgb(0x1F1B1D))
        fill(ctx, CGRect(x: box.minX, y: box.minY, width: 220, height: box.height), rgb(0x2A2426))
        for i in 0..<7 { fill(ctx, CGRect(x: box.minX + 28, y: box.minY + 74 + CGFloat(i) * 36, width: 130 - CGFloat(i * 41 % 50), height: 11), rgb(i == 1 ? 0xEE6A5B : 0x6B5F62), radius: 5) }
        let covers: [(UInt32, UInt32)] = [(0xE8A15C, 0xB4442F), (0x4E8C8A, 0xCFE3C8), (0xD8C3A5, 0x8E5B4A), (0x35506B, 0xE7B45E),
                                          (0xB95C50, 0xF3D9B1), (0x6C7F4F, 0xE6E2B3), (0x2F3E46, 0x84A98C), (0xCB8B7A, 0x5C2A35)]
        for (i, cover) in covers.enumerated() {
            let tile = CGRect(x: box.minX + 262 + CGFloat(i % 4) * 202, y: box.minY + 74 + CGFloat(i / 4) * 246, width: 180, height: 180)
            fill(ctx, tile, rgb(cover.0), radius: 12)
            let dot = CGFloat(60 + i * 29 % 60)
            fill(ctx, CGRect(x: tile.midX - dot / 2, y: tile.midY - dot / 2, width: dot, height: dot), rgb(cover.1), radius: i % 3 == 0 ? 10 : dot / 2)
            fill(ctx, CGRect(x: tile.minX, y: tile.maxY + 14, width: 110, height: 10), rgb(0x8A7D80), radius: 5)
        }
        fill(ctx, CGRect(x: box.minX + 262, y: box.maxY - 104, width: 786, height: 60), rgb(0x3A3235), radius: 30)
        fill(ctx, CGRect(x: box.minX + 420, y: box.maxY - 77, width: 480, height: 6), rgb(0x6B5F62), radius: 3)
        fill(ctx, CGRect(x: box.minX + 420, y: box.maxY - 77, width: 190, height: 6), rgb(0xEE6A5B), radius: 3)
    },
    Desktop(app: "Calendar", icon: "/System/Applications/Calendar.app", colors: [0x31415E, 0x7C93B8, 0xE9D9CF],
            window: CGRect(x: 180, y: 110, width: 1150, height: 750)) { ctx, box in
        fill(ctx, box, rgb(0xFFFFFF))
        fill(ctx, CGRect(x: box.minX + 34, y: box.minY + 56, width: 210, height: 26), rgb(0x2B2D33), radius: 7)
        let w = (box.width - 68) / 7, h: CGFloat = 122
        for i in 0..<35 {
            let cell = CGRect(x: box.minX + 34 + CGFloat(i % 7) * w, y: box.minY + 112 + CGFloat(i / 7) * h, width: w, height: h)
            ctx.setStrokeColor(rgb(0xE6E6EA)); ctx.setLineWidth(1); ctx.stroke(cell)
            fill(ctx, CGRect(x: cell.maxX - 24, y: cell.minY + 10, width: 13, height: 10), rgb(i == 17 ? 0xE2574C : 0xB6B8BF), radius: 4)
            if [2, 5, 9, 11, 17, 18, 22, 26, 30].contains(i) {
                fill(ctx, CGRect(x: cell.minX + 7, y: cell.minY + 36, width: w - 14, height: 22), rgb([0xCFE0F5, 0xFBDDC8, 0xD5EAD3][i % 3]), radius: 6)
            }
            if [9, 17, 26].contains(i) {
                fill(ctx, CGRect(x: cell.minX + 7, y: cell.minY + 64, width: w - 14, height: 22), rgb([0xD5EAD3, 0xCFE0F5, 0xFBDDC8][i % 3]), radius: 6)
            }
        }
    },
    Desktop(app: "Terminal", icon: "/System/Applications/Utilities/Terminal.app", colors: [0x1F2A2C, 0x48696A, 0xB9C9A9],
            window: CGRect(x: 330, y: 170, width: 850, height: 580)) { ctx, box in
        fill(ctx, box, rgb(0x15191A))
        fill(ctx, CGRect(x: box.minX, y: box.minY, width: box.width, height: 36), rgb(0x252B2C))
        let font = NSFont.monospacedSystemFont(ofSize: 17, weight: .regular)
        let lines: [(String, UInt32)] = [("$ swift build", 0xE6EDE8), ("Compiling...", 0x7F8F8C), ("Build complete!", 0x9CCB8B), ("$ _", 0xE6EDE8)]
        for (i, line) in lines.enumerated() { text(ctx, line.0, at: CGPoint(x: box.minX + 26, y: box.minY + 60 + CGFloat(i) * 30), font: font, color: rgb(line.1)) }
    },
]

/// One desktop, wallpaper and window, as a picture.
func picture(of desktop: Desktop, size: CGSize, scale: CGFloat, hasWindow: Bool = true) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: size.height * scale)
    ctx.scaleBy(x: scale, y: -scale)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let all = CGRect(origin: .zero, size: size)
    ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: desktop.colors.map { rgb($0) } as CFArray, locations: [0, 0.6, 1])!,
                           start: CGPoint(x: size.width * 0.3, y: 0), end: CGPoint(x: size.width * 0.7, y: size.height),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    // Two soft hills, so that the slide between desktops is easy to follow.
    for (i, color) in [desktop.colors[1], desktop.colors[0]].enumerated() {
        let base = size.height * (0.66 + 0.16 * CGFloat(i)), hill = CGMutablePath()
        hill.move(to: CGPoint(x: 0, y: size.height))
        hill.addLine(to: CGPoint(x: 0, y: base + 40))
        hill.addCurve(to: CGPoint(x: size.width, y: base - 60 + CGFloat(i) * 90), control1: CGPoint(x: size.width * 0.35, y: base - 190),
                      control2: CGPoint(x: size.width * 0.6, y: base + 190))
        hill.addLine(to: CGPoint(x: size.width, y: size.height))
        ctx.addPath(hill)
        ctx.setFillColor(rgb(color, 0.75))
        ctx.fillPath()
    }
    fill(ctx, CGRect(x: 0, y: 0, width: all.width, height: 32), rgb(0x000000, 0.12))

    guard hasWindow else { return ctx.makeImage()! }
    let shape = CGPath(roundedRect: desktop.window, cornerWidth: 14, cornerHeight: 14, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -22 * scale), blur: 60 * scale, color: rgb(0, 0.45))
    ctx.addPath(shape); ctx.setFillColor(rgb(0)); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    desktop.paint(ctx, desktop.window)
    for (i, color) in [UInt32(0xFF5F57), 0xFEBC2E, 0x28C840].enumerated() {
        fill(ctx, CGRect(x: desktop.window.minX + 16 + CGFloat(i) * 20, y: desktop.window.minY + 12, width: 12, height: 12), rgb(color), radius: 6)
    }
    ctx.restoreGState()
    return ctx.makeImage()!
}
