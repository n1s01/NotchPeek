import AppKit

/// The drop that flows out of the notch and spreads into a row of desktops.
/// Knows nothing about windows, so it can also be rendered off-screen.
final class DropScene {
    enum Phase { case closed, hint, open }

    private final class Cell {
        let id: SpaceID
        let layer = CALayer()
        let backdrop = CALayer()
        let icons = CALayer()
        var grow = LiquidSpring(0, response: 0.36, damping: 0.62)
        var hover = LiquidSpring(0, response: 0.25, damping: 0.7)
        var lit = LiquidSpring(0, response: 0.25, damping: 1)

        init(space: SpaceInfo, side: Double, scale: CGFloat) {
            id = space.id
            layer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
            let middle = CGPoint(x: side / 2, y: side / 2)
            backdrop.bounds = CGRect(x: 0, y: 0, width: side - 4, height: side - 4)
            backdrop.position = middle
            backdrop.cornerRadius = (side - 4) * 0.3
            backdrop.cornerCurve = .continuous
            backdrop.backgroundColor = .white
            layer.addSublayer(backdrop)
            icons.frame = layer.bounds
            layer.addSublayer(icons)

            func add(_ image: CGImage?, size: Double, dx: Double, opacity: Float) {
                let icon = CALayer()
                icon.contents = image
                icon.contentsScale = scale
                icon.contentsGravity = .resizeAspect
                icon.minificationFilter = .trilinear
                icon.bounds = CGRect(x: 0, y: 0, width: size, height: size)
                icon.position = CGPoint(x: middle.x + dx, y: middle.y)
                icon.opacity = opacity
                icons.addSublayer(icon)
            }
            let main = side * 0.66
            if space.apps.count > 1 {
                add(IconCache.icon(space.apps[1]), size: main * 0.74, dx: side * 0.17, opacity: 0.65)
                add(IconCache.icon(space.apps[0]), size: main, dx: -side * 0.07, opacity: 1)
            } else {
                add(space.apps.first.map(IconCache.icon) ?? IconCache.emptyDesktop, size: main, dx: 0, opacity: 1)
            }
        }
    }

    static let padding = 7.0
    /// Room around the drop for its bounce and shadow.
    static let slack = 36.0
    private static let gap = 9.0
    /// The drop must not get further from the notch, or the liquid would tear.
    private static let reach = 12.0

    let root = CALayer()
    private(set) var phase = Phase.closed
    private(set) var spaces: [SpaceInfo] = []
    var hovered: Int?

    private let layout: ScreenLayout
    private let body = CAShapeLayer()
    private let rim = CAShapeLayer()
    private let rimFade = CAGradientLayer()
    private let content = CALayer()
    private let clip = CAShapeLayer()
    private var cells: [Cell] = []
    private var current: SpaceID?
    private var elapsed = 0.0

    private var y: LiquidSpring
    private var width = LiquidSpring(44)
    private var height = LiquidSpring(14)
    /// Without a notch, liquid first runs down from the edge of the screen.
    private var stem: LiquidSpring

    private var bar: Double { Double(layout.panelFrame.height) }
    private var lip: Double { layout.hasNotch ? bar : 0 }
    private var side: Double { min(52, (Double(layout.screenWidth) - 140) / Double(max(1, spaces.count))) }
    private var rowWidth: Double { side * Double(max(1, spaces.count)) + 2 * Self.padding }
    private var rowHeight: Double { side + 2 * Self.padding }
    private var restY: Double { bar + Self.gap + rowHeight / 2 }

    /// The closing drop has nothing left to show, even if it is still settling.
    var isTuckedAway: Bool { phase == .closed && root.isHidden }

    /// Size the scene needs, hanging from the middle of the screen's top edge.
    var size: CGSize {
        CGSize(width: (max(rowWidth, Double(layout.gap)) + 2 * Self.slack).rounded(.up),
               height: (bar + Self.gap + rowHeight + Self.slack).rounded(.up))
    }

    init(layout: ScreenLayout) {
        self.layout = layout
        let lip = layout.hasNotch ? Double(layout.panelFrame.height) : 0
        y = LiquidSpring(lip - 12)
        stem = LiquidSpring(lip)
        body.fillColor = .black
        body.shadowColor = .black
        body.shadowRadius = 12
        body.shadowOffset = CGSize(width: 0, height: -5)
        rim.fillColor = nil
        rim.strokeColor = NSColor.white.withAlphaComponent(0.2).cgColor
        rim.lineWidth = 1
        rimFade.colors = [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 1)]
        rimFade.startPoint = CGPoint(x: 0.5, y: 1)
        rimFade.endPoint = CGPoint(x: 0.5, y: 0)
        rim.mask = rimFade
        content.mask = clip
        for layer in [body, rim, clip] { layer.contentsScale = layout.scale }
        for layer in [body, content, rim] { root.addSublayer(layer) }
        root.isHidden = true
        fit()
    }

    // MARK: Contents

    func show(_ state: DisplaySpaces) {
        current = state.current
        guard state.spaces != spaces else { return }
        let old = Dictionary(cells.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        spaces = state.spaces
        hovered = nil
        cells.forEach { $0.layer.removeFromSuperlayer() }
        cells = spaces.map { space in
            let cell = Cell(space: space, side: side, scale: layout.scale)
            if let before = old[space.id] { (cell.grow, cell.lit) = (before.grow, before.lit) }
            content.addSublayer(cell.layer)
            return cell
        }
        fit()
    }

    /// Moves the highlight right away, without waiting for macOS to get there.
    func select(_ index: Int) { current = spaces[safe: index]?.id }

    /// Cell under a point given in the root layer.
    func cell(at point: CGPoint) -> Int? {
        let left = Double(root.bounds.midX) - side * Double(spaces.count) / 2
        let down = Double(root.bounds.maxY - point.y)
        guard Double(point.x) >= left, abs(down - restY) <= rowHeight / 2 else { return nil }
        let index = Int((Double(point.x) - left) / side)
        return spaces.indices.contains(index) ? index : nil
    }

    /// Whether a point is on the open drop, give or take a few points.
    func covers(_ point: CGPoint) -> Bool {
        abs(Double(point.x - root.bounds.midX)) <= rowWidth / 2 + 14
            && abs(Double(root.bounds.maxY - point.y) - restY) <= rowHeight / 2 + 14
    }

    private func fit() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.frame = CGRect(origin: .zero, size: size)
        for layer in [body, rim, content, clip] { layer.frame = root.bounds }
        rimFade.frame = CGRect(x: 0, y: 0, width: root.bounds.width, height: root.bounds.height - CGFloat(bar))
        CATransaction.commit()
    }

    // MARK: Motion

    func enter(_ new: Phase) {
        guard new != phase else { return }
        phase = new
        elapsed = 0
        hovered = nil
        switch new {
        case .open:
            (y.response, y.damping) = (0.42, 0.62)
            (height.response, height.damping) = (0.4, 0.68)
            (width.response, width.damping) = (0.44, 0.68)
            (stem.response, stem.damping) = (0.26, 1)
        case .hint:
            for spring in [\DropScene.y, \.height, \.width, \.stem] {
                self[keyPath: spring].response = 0.34
                self[keyPath: spring].damping = 0.6
            }
        case .closed:
            for spring in [\DropScene.y, \.height, \.width, \.stem] {
                self[keyPath: spring].response = 0.22
                self[keyPath: spring].damping = 1
            }
        }
    }

    /// Advances the animation; returns false once everything rests.
    func step(_ dt: Double, reduceMotion: Bool = false) -> Bool {
        elapsed += dt
        switch phase {
        case .closed:
            // Aims deeper than needed, so that the end does not drag.
            (y.target, width.target, height.target, stem.target) = (lip - 22, 44, 14, lip)
        case .hint:
            (y.target, width.target, height.target, stem.target) = (lip - 5, 96, 22, lip)
        case .open:
            // First a drop falls, then it spreads.
            (y.target, height.target, stem.target) = (restY, rowHeight, bar)
            if elapsed > 0.09 { width.target = rowWidth }
        }
        let middle = Double(cells.count - 1) / 2
        for (index, cell) in cells.enumerated() {
            let delay = 0.13 + 0.025 * abs(Double(index) - middle)
            cell.grow.target = phase == .open && elapsed > delay ? 1 : 0
            cell.grow.response = phase == .open ? 0.36 : 0.16
            cell.grow.damping = phase == .open ? 0.62 : 1
            cell.hover.target = hovered == index ? 1 : 0
            cell.lit.target = cell.id == current ? 1 : hovered == index ? 0.55 : 0
        }

        var busy = elapsed < 0.3
        func advance(_ spring: inout LiquidSpring) {
            if reduceMotion { spring.snap(to: spring.target) } else { spring.step(dt) }
            busy = busy || !spring.isSettled
        }
        advance(&y); advance(&width); advance(&height); advance(&stem)
        for cell in cells { advance(&cell.grow); advance(&cell.hover); advance(&cell.lit) }

        draw()
        return busy
    }

    private func draw() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        // Falling stretches a drop and makes it thinner.
        let pull = max(-0.2, min(0.3, y.velocity / 2600))
        let w = max(8, width.value * (1 - 0.35 * pull)), h = max(8, height.value * (1 + pull))
        let depth = stem.value
        // However the springs swing, the top of the drop stays within reach.
        let at = min(y.value, depth + Self.reach + h / 2)
        let travel = max(0, at - (lip - 12))
        let shape = DropShape(
            // Slightly smaller than the notch, so that nothing shows around it.
            notch: .init(centerY: (depth - 0.5 - 60) / 2, halfWidth: layout.hasNotch ? Double(layout.gap) / 2 - 0.5 : 34,
                         halfHeight: (depth - 0.5 + 60) / 2, radius: 10),
            drop: .init(centerY: at, halfWidth: w / 2, halfHeight: h / 2, radius: 24),
            tension: 30 * min(1, travel / 22))
        // Hide the very moment nothing sticks out: a sliver would freeze on
        // screen while macOS slides the desktops.
        root.isHidden = phase == .closed && shape.bottom <= lip
        let origin = CGPoint(x: root.bounds.midX, y: root.bounds.maxY)
        let path = shape.path(origin: origin)
        let open = max(0, min(1, (at - lip) / (restY - lip)))
        body.path = path
        body.shadowPath = path
        body.shadowOpacity = Float(0.4 * open)
        rim.path = path
        rim.opacity = Float(open)
        clip.path = path

        let spread = max(0, min(1.2, (width.value - 44) / max(1, rowWidth - 44)))
        for (index, cell) in cells.enumerated() {
            let offset = (Double(index) - Double(cells.count - 1) / 2) * side * spread
            let grow = max(0, cell.grow.value)
            cell.layer.position = CGPoint(x: origin.x + offset, y: origin.y - at)
            cell.layer.opacity = Float(min(1, grow * 1.4))
            let size = 0.4 + 0.6 * grow
            cell.layer.transform = CATransform3DMakeScale(size, size, 1)
            let swell = 1 + 0.12 * cell.hover.value
            cell.icons.transform = CATransform3DMakeScale(swell, swell, 1)
            cell.backdrop.opacity = Float(0.2 * max(0, cell.lit.value))
        }
    }
}
