import AppKit

extension NSPanel {
    /// Transparent click-through panel that floats above every desktop.
    static func overlay(frame: CGRect, space: OverlaySpace) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.orderFrontRegardless()
        space.add(windowNumber: panel.windowNumber)
        return panel
    }
}

/// Click-through window whose picture never changes while it moves.
///
/// macOS stops refreshing window *contents* while desktops slide, which freezes
/// ordinary layer animation during a quick series of swipes. Window geometry
/// and alpha keep updating, so all motion happens there.
final class OverlayWindow {
    private let panel: NSPanel
    private let size: CGSize
    private let cid = CGSMainConnectionID()
    private var shown: (center: CGPoint, scale: Double, alpha: Double)?

    init(layer: CALayer, size: CGSize, on screen: ScreenLayout, space: OverlaySpace) {
        self.size = size
        let bar = screen.panelFrame
        panel = .overlay(frame: CGRect(x: bar.midX - size.width / 2, y: bar.midY - size.height / 2,
                                       width: size.width, height: size.height), space: space)
        let root = CALayer()
        let view = NSView(frame: CGRect(origin: .zero, size: size))
        view.layer = root
        view.wantsLayer = true
        root.addSublayer(layer)
        panel.contentView = view
        panel.alphaValue = 0
    }

    /// `center` is in global display coordinates, with the origin at the top left.
    func place(center: CGPoint, scale: Double, alpha: Double) {
        let alpha = alpha < 0.004 ? 0 : min(1, alpha)
        if let shown, shown.alpha == alpha, alpha == 0 || (shown.center == center && shown.scale == scale) { return }
        let id = CGWindowID(panel.windowNumber)
        if alpha > 0 {
            // The WindowServer wants the mapping from screen to window.
            let s = max(scale, 0.01)
            let x = center.x - size.width * s / 2, y = center.y - size.height * s / 2
            CGSSetWindowTransform(cid, id, CGAffineTransform(a: 1 / s, b: 0, c: 0, d: 1 / s, tx: -x / s, ty: -y / s))
        }
        if shown?.alpha != alpha { CGSSetWindowAlpha(cid, id, Float(alpha)) }
        shown = (center, scale, alpha)
    }

    func close() { panel.close() }
}
