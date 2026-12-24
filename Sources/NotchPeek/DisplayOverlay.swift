import AppKit

/// Icons of one desktop, prepared for both sides of the notch in advance so
/// that nothing has to be redrawn when they change sides mid-swipe.
private final class Cluster {
    var slot: Spring
    var presence = Spring(0)
    var extent: Spring
    private let layout: ScreenLayout
    private let layers: [ClusterLayer]
    private let windows: [OverlayWindow]

    init(index: Int, layout: ScreenLayout, space: OverlaySpace) {
        slot = Spring(Double(index))
        extent = Spring(ClusterLayer.extent(appCount: 1, layout: layout))
        self.layout = layout
        layers = [-1, 1].map { ClusterLayer(side: $0, layout: layout) }
        windows = layers.map {
            OverlayWindow(layer: $0, size: ClusterLayer.size(for: layout), on: layout, space: space)
        }
    }

    func show(apps: [pid_t]) {
        layers.forEach { $0.show(apps: apps) }
        extent.target = ClusterLayer.extent(appCount: apps.count, layout: layout)
    }
    func close() { windows.forEach { $0.close() } }

    func place(distance: Double, inner: Double, size: Double, second: Double, visibility: Double, center: CGPoint) {
        let at = Placement(distance: distance, inner: inner, size: size, second: second, layout: layout)
        let grow = max(0, min(1, presence.value))
        let active = distance < 0 ? 0 : 1
        windows[1 - active].place(center: center, scale: 1, alpha: 0)
        windows[active].place(center: CGPoint(x: center.x + at.x, y: center.y),
                              scale: at.scale * (0.6 + 0.4 * grow), alpha: at.alpha * grow * visibility)
    }
}

/// Overlay for one display: follows its desktops and animates their icons.
final class DisplayOverlay: NSObject {
    let layout: ScreenLayout
    private let space: OverlaySpace
    private var dot: OverlayWindow?
    private let drop: DropPanel
    private var clusters: [SpaceID: Cluster] = [:]
    private var state: DisplaySpaces?

    private var progress = Spring(0)
    private var visibility = Spring(1)
    private var size = Spring(1)
    /// Whether any icons are shown, left and right.
    private var first = [Spring(1), Spring(1)]
    /// Whether the second step is shown, left and right.
    private var second = [Spring(1), Spring(0)]
    private var usage = MenuBarUsage()
    private var link: CADisplayLink?
    private var sampler: SwipeSampler?
    private var lastFrame: CFTimeInterval = 0
    private var lastMotion: CFTimeInterval = 0
    private var tracking = false
    private var needsSnapshot = false
    /// After a switch the icons stay a little longer, to be read.
    private var lingersUntil: CFTimeInterval = 0
    /// The pointer is at the top of the screen, where it brings out the menu bar.
    private var pointerAtTop = false
    private var pointerTimer: Timer?

    /// macOS leaves this much space between desktops while sliding.
    private var pitch: CGFloat { layout.screenWidth + 64 }

    init(screen: NSScreen, layout: ScreenLayout, space: OverlaySpace) {
        self.layout = layout
        self.space = space
        drop = DropPanel(screen: screen, layout: layout, space: space)
        super.init()
        drop.onChange = { [weak self] in self?.wake() }
        if !layout.hasNotch {
            let mark = CALayer()
            mark.frame = CGRect(x: 0, y: 0, width: 4, height: 4)
            mark.cornerRadius = 2
            mark.backgroundColor = NSColor.white.withAlphaComponent(0.7).cgColor
            dot = OverlayWindow(layer: mark, size: mark.frame.size, on: layout, space: space)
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
        watchPointer(false)
        dot?.close()
        drop.dispose()
        clusters.values.forEach { $0.close() }
        clusters = [:]
    }

    // MARK: State

    func apply(_ new: DisplaySpaces) {
        // Don't reshuffle icons under the user's fingers; catch up afterwards.
        if tracking { needsSnapshot = true; return }
        let first = state == nil
        guard new != state else { return }
        state = new
        drop.show(new)
        sampler?.follow(.init(
            displayKey: layout.uuid, home: CGDisplayBounds(layout.displayID).minX,
            anchors: Dictionary(new.spaces.compactMap { s in s.anchor.map { (s.id, $0) } }, uniquingKeysWith: { a, _ in a }),
            current: new.current))

        for (index, space) in new.spaces.enumerated() {
            let cluster = clusters[space.id] ?? {
                let made = Cluster(index: index, layout: layout, space: self.space)
                clusters[space.id] = made
                return made
            }()
            cluster.slot.target = Double(index)
            cluster.presence.target = 1
            cluster.show(apps: space.apps)
        }
        let alive = Set(new.spaces.map(\.id))
        for (id, cluster) in clusters where !alive.contains(id) { cluster.presence.target = 0 }

        if first { progress.snap(to: Double(new.currentIndex)) }
        progress.target = Double(new.currentIndex)
        wake()
    }

    func apply(_ new: MenuBarUsage) {
        guard new != usage else { return }
        usage = new
        wake()
    }

    /// How much of each side the menu bar takes, counted from the display's
    /// edge, or nil when that is unknown.
    private var taken: [CGFloat?] {
        let side = (layout.screenWidth - layout.gap) / 2
        return usage.crowded == layout.displayID ? [side, side] : [usage.menus, usage.icons]
    }

    /// Room for icons on each side when the given desktop is visible.
    private func fits(at index: Int, in state: DisplaySpaces) -> [SideFit] {
        let side = (layout.screenWidth - layout.gap) / 2
        return zip([-1, 1], taken).map { step, taken in
            // Status icons usually crowd the notch, so without knowing where they
            // begin only the nearest desktop is safe to show there.
            guard let taken else { return SideFit(showsSecond: step < 0 && Settings.showsSecondStep) }
            func extent(_ i: Int) -> Double {
                state.spaces[safe: i].map { ClusterLayer.extent(appCount: $0.apps.count, layout: layout) } ?? 0
            }
            return SideFit(free: Double(side - taken), first: extent(index + step), second: extent(index + 2 * step), layout: layout)
        }
    }

    func closeDrop() { drop.close() }

    func wake() {
        guard let link, link.isPaused else { return }
        lastFrame = 0
        sampler?.setActive(true)
        link.isPaused = false
    }

    /// The nearest icons can be clicked together with the notch, but only when
    /// it is known that no menu or status icon is hiding under them.
    private func updateReach(in state: DisplaySpaces, fit: [SideFit], iconsShown: Bool) {
        let index = Int(progress.target.rounded())
        let side = (layout.screenWidth - layout.gap) / 2
        let reach = zip([-1, 1], zip(taken, fit)).map { step, room -> CGFloat in
            guard iconsShown, let taken = room.0, room.1.showsFirst, state.spaces.indices.contains(index + step) else { return 0 }
            return max(0, min(side - taken - 2, layout.margin + layout.iconSize + 4))
        }
        // Without a notch nothing marks the clickable place once the icons are gone.
        drop.reach(left: reach[0], right: reach[1], enabled: layout.hasNotch || iconsShown)
    }

    // MARK: Full screen

    /// The hidden menu bar comes out when the pointer touches the top edge and
    /// stays while the pointer is on it. macOS doesn't tell other apps about
    /// that, so the pointer is watched, only while icons are hidden this way.
    private func watchPointer(_ needed: Bool) {
        guard needed else {
            pointerTimer?.invalidate()
            pointerTimer = nil
            pointerAtTop = false
            return
        }
        guard pointerTimer == nil else { return }
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.checkPointer() }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        pointerTimer = timer
    }

    private func checkPointer() {
        guard !drop.isOpen else { return }
        let at = NSEvent.mouseLocation, screen = layout.screenFrame
        let depth = pointerAtTop ? layout.panelFrame.height : 2
        let isAtTop = at.x >= screen.minX && at.x <= screen.maxX && at.y >= screen.maxY - depth && at.y <= screen.maxY + 1
        guard isAtTop != pointerAtTop else { return }
        pointerAtTop = isAtTop
        wake()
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

        let switching = tracking || !progress.isSettled
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            progress.snap(to: progress.target.rounded())
        } else {
            progress.step(dt, speed: tracking ? 150 : 18)
        }

        if switching { lingersUntil = now + 0.8 }
        let fullScreen = state.spaces[safe: Int(progress.target.rounded())]?.isFullScreen ?? false
        let hides = fullScreen && !Settings.staysInFullScreen
        watchPointer(hides)
        let resting = !hides || pointerAtTop
        let lingers = hides && now < lingersUntil
        // Without a notch the open drop flows right over the icons.
        visibility.target = (resting || lingers) && (layout.hasNotch || !drop.isOpen) ? 1 : 0
        visibility.step(dt, speed: visibility.target == 1 ? 24 : 12)

        let fit = fits(at: Int(progress.target.rounded()), in: state)
        size.target = min(fit[0].scale, fit[1].scale)
        size.step(dt, speed: 14)
        for side in 0...1 {
            first[side].target = fit[side].showsFirst ? 1 : 0
            first[side].step(dt, speed: 18)
            second[side].target = fit[side].showsSecond ? 1 : 0
            second[side].step(dt, speed: 14)
        }

        updateReach(in: state, fit: fit, iconsShown: resting)

        let shown = max(0, min(1, visibility.value))
        let display = CGDisplayBounds(layout.displayID)
        let center = CGPoint(x: layout.panelFrame.midX, y: display.minY + layout.panelFrame.height / 2)
        dot?.place(center: center, scale: 1, alpha: shown)
        var busy = switching || lingers || !visibility.isSettled || !size.isSettled || (first + second).contains { !$0.isSettled }
        for (id, cluster) in clusters {
            cluster.slot.step(dt, speed: 14)
            cluster.presence.step(dt, speed: 14)
            cluster.extent.step(dt, speed: 14)
            if cluster.presence.target == 0, cluster.presence.isSettled {
                cluster.close()
                clusters[id] = nil
                continue
            }
            busy = busy || !cluster.slot.isSettled || !cluster.presence.isSettled || !cluster.extent.isSettled
            let distance = cluster.slot.value - progress.value
            let neighbour = Int(cluster.slot.target) + (distance < 0 ? 1 : -1)
            let inner = state.spaces[safe: neighbour].flatMap { clusters[$0.id]?.extent.value }
            let side = distance < 0 ? 0 : 1
            cluster.place(distance: distance, inner: inner ?? Double(layout.iconSize) / 2,
                          size: size.value, second: second[side].value,
                          visibility: shown * max(0, min(1, first[side].value)), center: center)
        }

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
