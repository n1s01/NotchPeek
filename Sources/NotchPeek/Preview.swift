import AppKit

/// Renders the strip off-screen for the live desktops (`--preview file.png`):
/// each row is a later moment of a swipe to the next desktop.
enum Preview {
    static func write(to path: String) {
        guard let screen = NSScreen.main, let layout = ScreenLayout(screen: screen) else { return }
        let all = SpaceReader.snapshot()
        guard let state = all[layout.uuid] ?? all["Main"] else { return }
        let steps = [0, 0.25, 0.5, 0.75, 1]
        let size = layout.panelFrame.size
        let row = size.height + 6
        let scale: CGFloat = 3
        guard let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(row * CGFloat(steps.count) * scale),
                                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.scaleBy(x: scale, y: scale)
        ctx.setFillColor(CGColor(gray: 0.12, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: size.width, height: row * CGFloat(steps.count)))
        let start = min(state.currentIndex, max(0, state.spaces.count - 2))
        for (line, step) in steps.enumerated() {
            let root = CALayer()
            root.frame = CGRect(origin: .zero, size: size)
            for (index, space) in state.spaces.enumerated() {
                let distance = Double(index - start) - step
                let inner = state.spaces[safe: index + (distance < 0 ? 1 : -1)]?.apps.count ?? 1
                let at = Placement(distance: distance, inner: ClusterLayer.extent(appCount: inner, layout: layout),
                                   layout: layout)
                let cluster = ClusterLayer(side: distance < 0 ? -1 : 1, layout: layout)
                cluster.show(apps: space.apps)
                cluster.position = CGPoint(x: size.width / 2 + at.x, y: size.height / 2)
                cluster.transform = CATransform3DMakeScale(at.scale, at.scale, 1)
                cluster.opacity = Float(at.alpha)
                root.addSublayer(cluster)
            }
            ctx.saveGState()
            ctx.translateBy(x: 0, y: row * CGFloat(steps.count - 1 - line) + 3)
            root.render(in: ctx)
            if layout.hasNotch {
                ctx.setFillColor(CGColor(gray: 0, alpha: 1))
                ctx.fill(CGRect(x: (size.width - layout.gap) / 2, y: 0, width: layout.gap, height: size.height))
            }
            ctx.restoreGState()
        }
        guard let image = ctx.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: path))
    }
}
