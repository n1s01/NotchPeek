import AppKit

/// Overlay for one display: follows its desktops and animates their icons.
final class DisplayOverlay: NSObject {
    let layout: ScreenLayout
    private let panel: NSPanel
    private let root = CALayer()
    private let dot = CALayer()
    private var clusters: [SpaceID: ClusterLayer] = [:]
    private var state: DisplaySpaces?

    private var progress = Spring(0)
    private var visibility = Spring(1)
    private var link: CADisplayLink?
    private var sampler: SwipeSampler?
    private var lastFrame: CFTimeInterval = 0
    private var lastMotion: CFTimeInterval = 0
    private var tracking = false
    private var needsSnapshot = false

    /// macOS leaves this much space between desktops while sliding.
    private var pitch: CGFloat { layout.screenWidth + 64 }

    init(screen: NSScreen, layout: ScreenLayout, space: OverlaySpace) {
        self.layout = layout
        panel = NSPanel(contentRect: layout.panelFrame, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        super.init()
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let view = NSView(frame: CGRect(origin: .zero, size: layout.panelFrame.size))
        view.layer = root
        view.wantsLayer = true
        panel.contentView = view
        panel.setFrame(layout.panelFrame, display: true)
        panel.orderFrontRegardless()
        space.add(windowNumber: panel.windowNumber)

        if !layout.hasNotch {
            dot.bounds = CGRect(x: 0, y: 0, width: 4, height: 4)
            dot.cornerRadius = 2
            dot.backgroundColor = NSColor.white.withAlphaComponent(0.7).cgColor
            dot.position = CGPoint(x: layout.panelFrame.width / 2, y: layout.panelFrame.height / 2)
            root.addSublayer(dot)
        }

        let link = screen.displayLink(target: self, selector: #selector(frame(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        self.link = link
        sampler = SwipeSampler { [weak self] in self?.wake() }
    }

    func close() {
        link?.invalidate()
        sampler?.stop()
        panel.close()
    }

    // MARK: State

    func apply(_ new: DisplaySpaces) {
        // Don't reshuffle icons under the user's fingers; catch up afterwards.
        if tracking { needsSnapshot = true; return }
        let first = state == nil
        guard new != state else { return }
        state = new
        sampler?.follow(.init(
            displayKey: layout.uuid, home: CGDisplayBounds(layout.displayID).minX,
            anchors: Dictionary(new.spaces.compactMap { s in s.anchor.map { (s.id, $0) } }, uniquingKeysWith: { a, _ in a }),
            current: new.current))

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, space) in new.spaces.enumerated() {
            let cluster = clusters[space.id] ?? {
                let made = ClusterLayer(index: index, layout: layout)
                root.addSublayer(made)
                clusters[space.id] = made
                return made
            }()
            cluster.slot.target = Double(index)
            cluster.presence.target = 1
            cluster.show(apps: space.apps)
        }
        let alive = Set(new.spaces.map(\.id))
        for (id, cluster) in clusters where !alive.contains(id) { cluster.presence.target = 0 }
        CATransaction.commit()

        if first { progress.snap(to: Double(new.currentIndex)) }
        progress.target = Double(new.currentIndex)
        wake()
    }

    func wake() {
        guard let link, link.isPaused else { return }
        lastFrame = 0
        sampler?.setActive(true)
        link.isPaused = false
    }

    // MARK: Animation

    /// Follows the swipe position measured by the sampler.
    private func track(now: CFTimeInterval) {
        guard let state, let sample = sampler?.sample else { return }
        guard let index = state.spaces.firstIndex(where: { $0.id == sample.current }) else {
            // A desktop we haven't seen yet: let the pending refresh through.
            tracking = false
            needsSnapshot = true
            return
        }
        let offset = sample.offset
        if abs(offset) > 0.5 {
            tracking = true
            lastMotion = now
            let raw = Double(index) - Double(offset / pitch)
            progress.target = max(-0.4, min(Double(state.spaces.count) - 0.6, raw))
        } else if abs(progress.target - Double(index)) < 0.5 || now - lastMotion > 0.12 {
            // The window positions reset slightly before macOS reports the new
            // desktop, so wait briefly instead of bouncing back.
            tracking = false
            progress.target = Double(index)
        }
        if sample.current != state.current { needsSnapshot = true }
    }

    @objc private func frame(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        let dt = lastFrame == 0 ? 1.0 / 120 : min(0.05, now - lastFrame)
        lastFrame = now
        track(now: now)
        guard let state else { return }

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            progress.snap(to: progress.target.rounded())
        } else {
            progress.step(dt, speed: tracking ? 150 : 18)
        }


        // Without a notch the strip would cover full-screen content, so there it
        // only appears while swiping.
        let fullScreen = state.spaces[safe: Int(progress.target.rounded())]?.isFullScreen ?? false
        visibility.target = layout.hasNotch || !fullScreen || tracking ? 1 : 0
        visibility.step(dt, speed: 12)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        root.opacity = Float(max(0, min(1, visibility.value)))
        let midX = layout.panelFrame.width / 2, midY = layout.panelFrame.height / 2
        var busy = tracking || !progress.isSettled || !visibility.isSettled
        for (id, cluster) in clusters {
            cluster.slot.step(dt, speed: 14)
            cluster.presence.step(dt, speed: 14)
            if cluster.presence.target == 0, cluster.presence.isSettled {
                cluster.removeFromSuperlayer()
                clusters[id] = nil
                continue
            }
            busy = busy || !cluster.slot.isSettled || !cluster.presence.isSettled
            cluster.place(distance: cluster.slot.value - progress.value, layout: layout, midX: midX, midY: midY)
        }
        CATransaction.commit()

        if needsSnapshot, !tracking {
            needsSnapshot = false
            AppController.shared.refresh()
        }
        if !busy {
            link.isPaused = true
            sampler?.setActive(false)
        }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
