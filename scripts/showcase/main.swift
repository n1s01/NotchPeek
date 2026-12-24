import AppKit

// Renders the showcase video. The drop, the icons around the notch and the
// hover detection are the app's own code; the screen under them is made up.
// Raw RGBA frames go to stdout, see scripts/showcase.sh.

/// A display that doesn't exist, so that the result is the same on any Mac.
final class StageScreen: NSScreen {
    static let size = CGSize(width: 1512, height: 982)
    static let bar: CGFloat = 32, notch: CGFloat = 186
    override var deviceDescription: [NSDeviceDescriptionKey: Any] { NSScreen.main!.deviceDescription }
    override var frame: NSRect { NSRect(origin: .zero, size: Self.size) }
    override var visibleFrame: NSRect { NSRect(x: 0, y: 0, width: Self.size.width, height: Self.size.height - Self.bar) }
    override var backingScaleFactor: CGFloat { 2 }
    override var safeAreaInsets: NSEdgeInsets { NSEdgeInsets(top: Self.bar, left: 0, bottom: 0, right: 0) }
    override var __auxiliaryTopLeftArea: NSRect {
        NSRect(x: 0, y: Self.size.height - Self.bar, width: (Self.size.width - Self.notch) / 2, height: Self.bar)
    }
    override var __auxiliaryTopRightArea: NSRect {
        NSRect(x: (Self.size.width + Self.notch) / 2, y: Self.size.height - Self.bar, width: (Self.size.width - Self.notch) / 2, height: Self.bar)
    }
}

let fps = 60.0, length = 11.0
let canvas = CGSize(width: 1600, height: 1000)
let stage = StageScreen.size
let layout = ScreenLayout(screen: StageScreen())!
let middle = stage.width / 2

// MARK: Script. Points are measured from the top left corner of the display.

func cell(_ index: Int) -> CGPoint { CGPoint(x: middle + (CGFloat(index) - 2) * 52 + 4, y: 78) }

/// Where the pointer has to be, and when.
let route: [(time: Double, point: CGPoint)] = [
    (0.0, CGPoint(x: 1010, y: 560)), (0.45, CGPoint(x: 1010, y: 560)),
    (1.45, CGPoint(x: middle + 14, y: 15)), (2.45, CGPoint(x: middle + 14, y: 15)),
    (2.9, cell(2)), (3.15, cell(2)), (3.45, cell(3)), (4.3, cell(3)),
    // Rushing past the notch must not open anything.
    (4.9, CGPoint(x: 1010, y: 210)), (5.5, CGPoint(x: 1010, y: 210)),
    (6.0, CGPoint(x: 520, y: 14)), (6.35, CGPoint(x: 500, y: 40)),
    (6.95, CGPoint(x: middle - 10, y: 15)), (7.75, CGPoint(x: middle - 10, y: 15)),
    (8.15, cell(1)), (8.75, cell(1)),
    (10.0, CGPoint(x: 1010, y: 560)), (length, CGPoint(x: 1010, y: 560)),
]
let clicks = [2.0, 4.0, 8.55]
/// Camera: magnification and the point it looks at.
let camera: [(time: Double, zoom: Double, x: Double, y: Double)] = [
    (0.0, 0.96, 756, 491), (0.5, 0.96, 756, 491), (1.7, 2.35, 756, 205), (4.05, 2.35, 756, 205),
    (4.95, 0.96, 756, 491), (5.35, 0.96, 756, 491), (6.2, 1.7, 756, 286), (6.8, 1.7, 756, 286), (7.6, 2.35, 756, 205),
    (8.65, 2.35, 756, 205), (9.6, 0.96, 756, 491), (length, 0.96, 756, 491),
]

func ease(_ t: Double) -> Double { let t = max(0, min(1, t)); return t * t * t * (t * (t * 6 - 15) + 10) }

func pointer(at time: Double) -> CGPoint {
    let next = route.firstIndex { $0.time > time } ?? route.count - 1
    let a = route[max(0, next - 1)], b = route[next]
    let t = ease((time - a.time) / max(0.001, b.time - a.time))
    // Hands move along slight arcs.
    let bend = sin(t * .pi) * 0.05
    let dx = b.point.x - a.point.x, dy = b.point.y - a.point.y
    return CGPoint(x: a.point.x + dx * t - dy * bend, y: a.point.y + dy * t + dx * bend * (a.time == 5.5 ? 0 : 1))
}

func view(at time: Double) -> (zoom: Double, x: Double, y: Double) {
    let next = camera.firstIndex { $0.time > time } ?? camera.count - 1
    let a = camera[max(0, next - 1)], b = camera[next]
    let t = ease((time - a.time) / max(0.001, b.time - a.time))
    return (a.zoom * pow(b.zoom / a.zoom, t), a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
}

// MARK: Cast

let spaces = desktops.enumerated().map { index, desktop -> SpaceInfo in
    IconCache.pretend(pid_t(900_000 + index), looksLike: NSWorkspace.shared.icon(forFile: URL(fileURLWithPath: desktop.icon).resolvingSymlinksInPath().path))
    return SpaceInfo(id: index + 1, isFullScreen: false, apps: [pid_t(900_000 + index)], anchor: nil)
}
let pictures = desktops.map { picture(of: $0, size: stage, scale: 2) }
let peeks = spaces.map { space in
    [-1, 1].map { side -> ClusterLayer in
        let layer = ClusterLayer(side: side, layout: layout)
        layer.show(apps: space.apps)
        return layer
    }
}
let scene = DropScene(layout: layout)
var slide = Spring(1)
var destination: Int?
var intent = HoverIntent()
scene.show(DisplaySpaces(current: 2, spaces: spaces))

func symbol(_ name: String) -> CGImage {
    let config = NSImage.SymbolConfiguration(pointSize: 60, weight: .medium).applying(.init(paletteColors: [.white]))
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    var box = CGRect(origin: .zero, size: image.size)
    return image.cgImage(forProposedRect: &box, context: nil, hints: nil)!
}
let glyphs = ["wifi", "battery.100percent"].map(symbol)

// MARK: Drawing

func drawImage(_ ctx: CGContext, _ image: CGImage, in rect: CGRect) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(image, in: CGRect(origin: .zero, size: rect.size))
    ctx.restoreGState()
}

func drawLayer(_ ctx: CGContext, _ layer: CALayer, center: CGPoint, scale: Double = 1, alpha: Double = 1) {
    guard alpha > 0.004 else { return }
    let size = layer.bounds.size
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    ctx.scaleBy(x: scale, y: -scale)
    ctx.translateBy(x: -size.width / 2, y: -size.height / 2)
    ctx.setAlpha(alpha)
    ctx.beginTransparencyLayer(in: CGRect(origin: .zero, size: size), auxiliaryInfo: nil)
    layer.render(in: ctx)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

func drawPointer(_ ctx: CGContext, at point: CGPoint, press: Double) {
    let arrow = CGMutablePath()
    arrow.addLines(between: [(0, 0), (0, 17), (4, 13.4), (6.6, 19.4), (9.4, 18.2), (6.9, 12.4), (12, 12.2)].map { CGPoint(x: $0.0, y: $0.1) })
    arrow.closeSubpath()
    ctx.saveGState()
    ctx.translateBy(x: point.x, y: point.y)
    let size = 1.25 * (1 - 0.16 * press)
    ctx.scaleBy(x: size, y: size)
    ctx.setLineJoin(.round)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 7, color: rgb(0, 0.45))
    ctx.addPath(arrow); ctx.setStrokeColor(rgb(0xFFFFFF)); ctx.setLineWidth(2.6); ctx.strokePath()
    ctx.restoreGState()
    ctx.addPath(arrow); ctx.setFillColor(rgb(0x111111)); ctx.fillPath()
    ctx.restoreGState()
}

func drawMenuBar(_ ctx: CGContext) {
    let index = max(0, min(desktops.count - 1, Int(slide.value.rounded())))
    let strong = NSFont.systemFont(ofSize: 13.5, weight: .bold), plain = NSFont.systemFont(ofSize: 13.5, weight: .medium)
    text(ctx, desktops[index].app, at: CGPoint(x: 28, y: 7), font: strong, color: rgb(0xFFFFFF))
    var x = 28 + (desktops[index].app as NSString).size(withAttributes: [.font: strong]).width + 20
    for item in ["File", "Edit", "View", "Window"] {
        text(ctx, item, at: CGPoint(x: x, y: 7), font: plain, color: rgb(0xFFFFFF, 0.92))
        x += (item as NSString).size(withAttributes: [.font: plain]).width + 20
    }
    text(ctx, "9:41", at: CGPoint(x: stage.width - 62, y: 7), font: plain, color: rgb(0xFFFFFF))
    var right = stage.width - 80
    for glyph in glyphs.reversed() {
        let height: CGFloat = 13, width = height * CGFloat(glyph.width) / CGFloat(glyph.height)
        drawImage(ctx, glyph, in: CGRect(x: right - width, y: 9.5, width: width, height: height))
        right -= width + 16
    }
}

func drawPeeks(_ ctx: CGContext) {
    let one = ClusterLayer.extent(appCount: 1, layout: layout)
    for index in spaces.indices {
        let distance = Double(index) - slide.value
        let place = Placement(distance: distance, inner: one, layout: layout)
        drawLayer(ctx, peeks[index][distance < 0 ? 0 : 1], center: CGPoint(x: middle + place.x, y: StageScreen.bar / 2),
                  scale: place.scale, alpha: place.alpha)
    }
}

func drawNotch(_ ctx: CGContext) {
    let r: CGFloat = 10, left = middle - StageScreen.notch / 2, right = middle + StageScreen.notch / 2, bottom = StageScreen.bar
    let path = CGMutablePath()
    path.move(to: CGPoint(x: left, y: -2))
    path.addLine(to: CGPoint(x: left, y: bottom - r))
    path.addQuadCurve(to: CGPoint(x: left + r, y: bottom), control: CGPoint(x: left, y: bottom))
    path.addLine(to: CGPoint(x: right - r, y: bottom))
    path.addQuadCurve(to: CGPoint(x: right, y: bottom - r), control: CGPoint(x: right, y: bottom))
    path.addLine(to: CGPoint(x: right, y: -2))
    path.closeSubpath()
    ctx.addPath(path); ctx.setFillColor(rgb(0)); ctx.fillPath()
}

func draw(_ ctx: CGContext, time: Double) {
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.translateBy(x: 0, y: canvas.height)
    ctx.scaleBy(x: 1, y: -1)
    fill(ctx, CGRect(origin: .zero, size: canvas), rgb(0xD9DCD6))

    let look = view(at: time)
    ctx.translateBy(x: canvas.width / 2, y: canvas.height / 2)
    ctx.scaleBy(x: look.zoom, y: look.zoom)
    ctx.translateBy(x: -look.x, y: -look.y)

    let display = CGRect(origin: .zero, size: stage)
    fill(ctx, display.insetBy(dx: -13, dy: -13), rgb(0), radius: 32)
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: display, cornerWidth: 20, cornerHeight: 20, transform: nil))
    ctx.clip()
    ctx.interpolationQuality = .high
    for (index, picture) in pictures.enumerated() {
        let x = (CGFloat(index) - slide.value) * (stage.width + 64)
        if abs(x) < stage.width { drawImage(ctx, picture, in: display.offsetBy(dx: x, dy: 0)) }
    }
    drawMenuBar(ctx)
    drawPeeks(ctx)
    if !scene.root.isHidden {
        drawLayer(ctx, scene.root, center: CGPoint(x: middle, y: scene.root.bounds.height / 2))
    }
    drawNotch(ctx)
    ctx.restoreGState()

    let at = pointer(at: time)
    var press = 0.0
    for click in clicks where time > click - 0.08 && time < click + 0.45 {
        press = max(press, 1 - abs(time - click - 0.02) / 0.1)
        let age = (time - click) / 0.45
        if age > 0 {
            let radius = 5 + 17 * (1 - pow(1 - age, 3))
            ctx.setStrokeColor(rgb(0xFFFFFF, 0.8 * (1 - age))); ctx.setLineWidth(2 * (1 - age) + 0.4)
            ctx.strokeEllipse(in: CGRect(x: at.x - radius, y: at.y - radius, width: 2 * radius, height: 2 * radius))
        }
    }
    drawPointer(ctx, at: at, press: max(0, press))
}

// MARK: Action

func act(from before: Double, to now: Double) {
    let at = pointer(at: now)
    let onNotch = abs(at.x - middle) <= StageScreen.notch / 2 && at.y <= StageScreen.bar
    let down = CGPoint(x: scene.root.bounds.midX + at.x - middle, y: scene.root.bounds.maxY - at.y)
    if onNotch, scene.phase == .closed || scene.phase == .hint {
        // First opened with a click, the second time by resting on the notch.
        if intent.isDeliberate(at: at, time: now) { scene.enter(now < 5 ? .hint : .open) }
    } else {
        intent.reset()
        if scene.phase == .hint { scene.enter(.closed) }
    }
    if clicks.contains(where: { $0 > before && $0 <= now }) {
        if scene.phase == .open, let index = scene.cell(at: down) {
            scene.select(index)
            destination = index
            scene.enter(.closed)
        } else if onNotch {
            scene.enter(.open)
        }
    }
    if scene.phase == .open { scene.hovered = scene.cell(at: down) }
    _ = scene.step(now - before)
    if scene.isTuckedAway, let index = destination {
        slide.target = Double(index)
        destination = nil
    }
    slide.step(now - before, speed: 11)
}

let ctx = CGContext(data: nil, width: Int(canvas.width), height: Int(canvas.height), bitsPerComponent: 8, bytesPerRow: Int(canvas.width) * 4,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
// `showcase first count` renders a part, so that several can run side by side.
let part = CommandLine.arguments.dropFirst().compactMap { Int($0) }
let total = Int(length * fps), first = part.first ?? 0, end = min(total, first + (part.dropFirst().first ?? total))
for frame in 0..<end {
    let time = Double(frame) / fps
    for step in 1...2 { act(from: time - (2 - Double(step - 1)) / 2 / fps, to: time - (2 - Double(step)) / 2 / fps) }
    guard frame >= first else { continue }
    autoreleasepool {
        draw(ctx, time: time)
        FileHandle.standardOutput.write(Data(bytesNoCopy: ctx.data!, count: Int(canvas.width * canvas.height) * 4, deallocator: .none))
    }
}
FileHandle.standardError.write("space \(Int(slide.target)) at \(slide.value)\n".data(using: .utf8)!)
