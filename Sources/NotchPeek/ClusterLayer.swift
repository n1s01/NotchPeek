import AppKit

/// Icons of a single desktop: the front app, the next one tucked behind it,
/// and a "+N" counter for the rest.
final class ClusterLayer: CALayer {
    var slot: Spring
    var presence = Spring(0)
    private(set) var apps: [pid_t]?

    private let primary = CALayer()
    private let secondary = CALayer()
    private let counter = CATextLayer()
    private let iconSize: CGFloat

    init(index: Int, layout: ScreenLayout) {
        slot = Spring(Double(index))
        iconSize = layout.iconSize
        super.init()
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
        let small = iconSize * 0.78
        secondary.bounds = CGRect(x: 0, y: 0, width: small, height: small)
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
        addSublayer(counter)
        opacity = 0
    }

    override init(layer: Any) {
        let other = layer as! ClusterLayer
        slot = other.slot
        iconSize = other.iconSize
        super.init(layer: layer)
    }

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
        primary.contents = new.first.map(IconCache.icon) ?? IconCache.emptyDesktop
        secondary.contents = new.count > 1 ? IconCache.icon(new[1]) : nil
        counter.string = new.count > 2 ? "+\(new.count - 2)" : ""
    }

    /// Everything follows from `distance`, the signed number of desktops between
    /// this one and the visible one: ±1 rests beside the notch, 0 is behind it,
    /// beyond ±1 drifts outwards and dissolves.
    func place(distance: Double, layout: ScreenLayout, midX: CGFloat, midY: CGFloat) {
        let away = abs(distance)
        let side = distance < 0 ? -1.0 : 1.0
        let x: Double, scale: Double, alpha: Double
        if away <= 1 {
            x = distance * Double(layout.rest)
            scale = 0.7 + 0.3 * away
            alpha = smoothstep(0.35, layout.hasNotch ? 0.7 : 0.95, away)
        } else {
            let out = min(away - 1, 1)
            x = side * (Double(layout.rest) + out * 44)
            scale = 1 - 0.45 * out
            alpha = 1 - smoothstep(0, 0.75, out)
        }
        let grow = presence.value
        position = CGPoint(x: midX + x, y: midY)
        opacity = Float(alpha * min(1, max(0, grow)))
        isHidden = opacity < 0.004
        let s = scale * (0.6 + 0.4 * grow)
        transform = CATransform3DMakeScale(s, s, 1)

        // The stack always opens away from the notch.
        let fan = max(-1, min(1, distance))
        secondary.position = CGPoint(x: fan * Double(iconSize) * 0.62, y: 0)
        counter.position = CGPoint(x: fan * Double(iconSize) * 1.42, y: 0)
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
