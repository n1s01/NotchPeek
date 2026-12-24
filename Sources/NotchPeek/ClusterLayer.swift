import AppKit

/// Where a desktop's icons are drawn, given the signed number of desktops
/// between it and the visible one: 0 is behind the notch, ±1 rests beside it,
/// ±2 sits further out, smaller and dimmer, and ±3 has dissolved.
struct Placement: Equatable {
    static let farScale = 0.8
    static let spacing = 6.0

    /// Offset from the screen centre.
    let x: Double
    let scale: Double
    let alpha: Double

    /// `inner` is how far the icons of the next desktop towards the notch reach
    /// outwards from their centre, so that the second step never overlaps them.
    /// `size` shrinks the whole side, and `second` (0...1) shows the second step.
    init(distance: Double, inner: Double, size: Double = 1, second show: Double = 1, layout: ScreenLayout) {
        let away = abs(distance)
        let rest = Double(layout.gap) / 2 + size * Double(layout.margin + layout.iconSize / 2)
        if away <= 1 {
            x = distance * rest
            scale = size * (0.7 + 0.3 * away)
            alpha = smoothstep(0.35, layout.hasNotch ? 0.7 : 0.95, away)
        } else {
            let second = min(away - 1, 1), out = max(0, min(away - 2, 1))
            let far = Self.farScale
            let step = size * (inner + Self.spacing + Double(layout.iconSize) * far / 2)
            x = (distance < 0 ? -1 : 1) * (rest + second * step + out * 28)
            scale = size * (1 - (1 - far) * second - 0.3 * out)
            alpha = (1 - 0.4 * second) * (1 - second * (1 - show)) * (1 - smoothstep(0, 1, out))
        }
    }
}

/// Icons of a single desktop: the front app, the next one tucked behind it,
/// and a "+N" counter for the rest. The stack opens away from the notch.
final class ClusterLayer: CALayer {
    private(set) var apps: [pid_t]?
    private let primary = CALayer()
    private let secondary = CALayer()
    private let counter = CATextLayer()

    static func size(for layout: ScreenLayout) -> CGSize {
        CGSize(width: (layout.iconSize * 1.42 + 14).rounded(.up) * 2, height: layout.panelFrame.height)
    }

    /// Distance from the centre of the front icon to the outer edge of the stack.
    static func extent(appCount: Int, layout: ScreenLayout) -> Double {
        let icon = Double(layout.iconSize)
        switch appCount {
        case ...1: return icon * 0.5
        case 2: return icon * (0.62 + 0.39)
        default: return icon * 1.42 + 8
        }
    }

    /// `side` is -1 left of the notch and 1 right of it.
    init(side: CGFloat, layout: ScreenLayout) {
        super.init()
        let iconSize = layout.iconSize
        frame = CGRect(origin: .zero, size: Self.size(for: layout))
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        for icon in [secondary, primary] {
            icon.contentsScale = layout.scale
            icon.contentsGravity = .resizeAspect
            icon.minificationFilter = .trilinear
            icon.shadowColor = .black
            icon.shadowOpacity = 0.35
            icon.shadowRadius = 1.5
            icon.shadowOffset = CGSize(width: 0, height: -0.5)
            addSublayer(icon)
        }
        primary.bounds = CGRect(x: 0, y: 0, width: iconSize, height: iconSize)
        primary.position = center
        let small = iconSize * 0.78
        secondary.bounds = CGRect(x: 0, y: 0, width: small, height: small)
        secondary.position = CGPoint(x: center.x + side * iconSize * 0.62, y: center.y)
        secondary.opacity = 0.8

        counter.contentsScale = layout.scale
        counter.font = NSFont.systemFont(ofSize: 9, weight: .semibold)
        counter.fontSize = 9
        counter.foregroundColor = .white
        counter.opacity = 0.75
        counter.shadowColor = .black
        counter.shadowOpacity = 0.6
        counter.shadowRadius = 1.5
        counter.shadowOffset = .zero
        counter.alignmentMode = .center
        counter.bounds = CGRect(x: 0, y: 0, width: 18, height: 12)
        counter.position = CGPoint(x: center.x + side * iconSize * 1.42, y: center.y)
        addSublayer(counter)
    }

    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError("not supported") }

    func show(apps new: [pid_t]) {
        guard new != apps else { return }
        if apps != nil {
            for layer in [primary, secondary, counter] {
                let fade = CATransition()
                fade.type = .fade
                fade.duration = 0.25
                layer.add(fade, forKey: "content")
            }
        }
        apps = new
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        primary.contents = new.first.map(IconCache.icon) ?? IconCache.emptyDesktop
        secondary.contents = new.count > 1 ? IconCache.icon(new[1]) : nil
        counter.string = new.count > 2 ? "+\(new.count - 2)" : ""
        CATransaction.commit()
    }
}

func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}

enum IconCache {
    private static var icons: [pid_t: CGImage] = [:]
    private static let lock = NSLock()

    static func icon(_ pid: pid_t) -> CGImage? {
        if let hit = lock.withLock({ icons[pid] }) { return hit }
        guard let image = NSRunningApplication(processIdentifier: pid)?.icon else { return nil }
        let result = render(image)
        lock.withLock { icons[pid] = result }
        return result
    }

    static func forget(_ pid: pid_t) { lock.withLock { icons[pid] = nil } }

    /// Gives an icon to an app that doesn't exist, for the showcase video.
    static func pretend(_ pid: pid_t, looksLike image: NSImage) {
        let result = render(image)
        lock.withLock { icons[pid] = result }
    }

    static let emptyDesktop: CGImage? = {
        let config = NSImage.SymbolConfiguration(pointSize: 40, weight: .medium)
            .applying(.init(paletteColors: [NSColor.white.withAlphaComponent(0.8)]))
        return NSImage(systemSymbolName: "menubar.dock.rectangle", accessibilityDescription: nil)?
            .withSymbolConfiguration(config).flatMap { render($0, inset: 14) }
    }()

    private static func render(_ image: NSImage, inset: CGFloat = 0) -> CGImage? {
        let side = 96
        guard let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.displayP3)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let box = CGRect(x: 0, y: 0, width: side, height: side).insetBy(dx: inset, dy: inset)
        let fit = min(box.width / image.size.width, box.height / image.size.height)
        let size = CGSize(width: image.size.width * fit, height: image.size.height * fit)
        ctx.interpolationQuality = .high
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        image.draw(in: CGRect(x: box.midX - size.width / 2, y: box.midY - size.height / 2,
                              width: size.width, height: size.height))
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }
}
