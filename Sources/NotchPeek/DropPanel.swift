import AppKit

/// Reports the mouse to closures, in points of the view.
private final class MouseView: NSView {
    var onDown: (CGPoint) -> Void = { _ in }
    var onUp: (CGPoint) -> Void = { _ in }
    var onMove: (CGPoint?) -> Void = { _ in }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .mouseMoved, .inVisibleRect],
                                       owner: self))
    }
    private func point(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
    override func mouseDown(with event: NSEvent) { onDown(point(event)) }
    override func mouseUp(with event: NSEvent) { onUp(point(event)) }
    override func mouseEntered(with event: NSEvent) { onMove(point(event)) }
    override func mouseMoved(with event: NSEvent) { onMove(point(event)) }
    override func mouseDragged(with event: NSEvent) { onMove(point(event)) }
    override func mouseExited(with event: NSEvent) { onMove(nil) }
}

/// Makes the notch clickable and shows the drop with all desktops of a display.
final class DropPanel: NSObject {
    /// Called when the drop opens or closes.
    var onChange: () -> Void = {}
    var isOpen: Bool { scene.phase == .open }

    private let layout: ScreenLayout
    private let scene: DropScene
    private let panel: NSPanel
    private let trigger: NSPanel
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval = 0
    private var pressed: Int?
    private var outside: Any?
    private var pointerTimer: Timer?
    private var intent = HoverIntent()
    /// After closing, the pointer has to leave the notch before it counts again.
    private var mustLeave = false
    private var leftAt: Double?
    private var openedAt = 0.0
    // Replaceable, so that pointer movements can be played back in checks.
    var pointer: () -> CGPoint = { NSEvent.mouseLocation }
    var buttons: () -> Int = { NSEvent.pressedMouseButtons }
    private let clock = { ProcessInfo.processInfo.systemUptime }
    /// Desktop to switch to as soon as the drop is gone: macOS stops refreshing
    /// window contents while desktops slide.
    private var destination: SpaceID?

    init(screen: NSScreen, layout: ScreenLayout, space: OverlaySpace) {
        self.layout = layout
        scene = DropScene(layout: layout)
        trigger = .overlay(frame: layout.triggerFrame(left: 0, right: 0), space: space)
        panel = .overlay(frame: CGRect(origin: .zero, size: scene.size), space: space)
        super.init()

        let area = MouseView()
        area.onDown = { [weak self] _ in self?.toggle() }
        area.onMove = { [weak self] in if $0 != nil { self?.watchPointer() } }
        trigger.contentView = area
        trigger.ignoresMouseEvents = false

        let view = MouseView()
        view.layer = CALayer()
        view.wantsLayer = true
        view.layer?.addSublayer(scene.root)
        view.onDown = { [weak self] in self?.press($0) }
        view.onUp = { [weak self] in self?.release($0) }
        view.onMove = { [weak self] in self?.point($0) }
        panel.contentView = view
        placePanel()

        let link = screen.displayLink(target: self, selector: #selector(frame(_:)))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func dispose() {
        stopWatchingPointer()
        stopWatching()
        link?.invalidate()
        panel.close()
        trigger.close()
    }

    func show(_ state: DisplaySpaces) {
        // The highlight is already on its way to the chosen desktop.
        guard destination == nil else { return }
        scene.show(state)
        placePanel()
        if scene.phase != .closed { wake() }
    }

    /// Extends the clickable area past the notch, over the nearest icons.
    func reach(left: CGFloat, right: CGFloat, enabled: Bool) {
        let frame = layout.triggerFrame(left: left, right: right)
        if trigger.frame != frame { trigger.setFrame(frame, display: false) }
        if trigger.ignoresMouseEvents == enabled { trigger.ignoresMouseEvents = !enabled }
        if !enabled, scene.phase == .hint { enter(.closed) }
    }

    func close() { if isOpen { enter(.closed) } }

    // MARK: Mouse

    private func toggle() {
        // The drop may flow out on hover just as the user clicks to open it.
        if isOpen, Settings.trigger == .hover, clock() - openedAt < 0.4 { return }
        enter(isOpen ? .closed : .open)
    }

    /// Follows the pointer from the moment it reaches the notch until it leaves.
    /// A resting pointer sends no events, hence the timer.
    private func watchPointer() {
        guard pointerTimer == nil else { return }
        intent.reset()
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.checkPointer() }
        RunLoop.main.add(timer, forMode: .common)
        pointerTimer = timer
    }

    private func stopWatchingPointer() {
        pointerTimer?.invalidate()
        pointerTimer = nil
    }

    private func checkPointer() {
        let at = pointer(), now = clock()
        if isOpen {
            guard Settings.trigger == .hover else { return stopWatchingPointer() }
            if isOverNotch(at) || scene.covers(CGPoint(x: at.x - panel.frame.minX, y: at.y - panel.frame.minY)) {
                leftAt = nil
            } else if let leftAt {
                if now - leftAt > 0.25 { close() }
            } else {
                leftAt = now
            }
            return
        }
        guard isOverNotch(at), !trigger.ignoresMouseEvents else {
            mustLeave = false
            if scene.phase == .hint { enter(.closed) }
            return stopWatchingPointer()
        }
        // Windows are dragged past the notch too.
        guard !mustLeave, destination == nil, buttons() == 0 else { return intent.reset() }
        if intent.isDeliberate(at: at, time: now) {
            // When a click is needed, the notch only swells to show it works.
            enter(Settings.trigger == .hover ? .open : .hint)
        }
    }

    private func isOverNotch(_ at: CGPoint) -> Bool {
        // The pointer stops exactly on the screen's edge, which a rectangle excludes.
        trigger.frame.insetBy(dx: 0, dy: -2).contains(at)
    }

    private func point(_ at: CGPoint?) {
        guard isOpen else { return }
        let cell = at.flatMap(scene.cell)
        guard cell != scene.hovered else { return }
        scene.hovered = cell
        wake()
    }

    private func press(_ at: CGPoint) {
        pressed = scene.cell(at: at)
        guard pressed == nil else { return }
        if isOverNotch(pointer()) { toggle() } else { close() }
    }

    private func release(_ at: CGPoint) {
        defer { pressed = nil }
        guard isOpen, let pressed, scene.cell(at: at) == pressed else { return }
        scene.select(pressed)
        destination = scene.spaces[pressed].id
        enter(.closed)
    }

    // MARK: Phases

    private func enter(_ phase: DropScene.Phase) {
        guard phase != scene.phase else { return }
        let wasOpen = isOpen
        if phase == .open { destination = nil }
        scene.enter(phase)
        panel.ignoresMouseEvents = phase != .open
        if phase == .open {
            openedAt = clock()
            leftAt = nil
            if Settings.trigger == .hover { watchPointer() }
            panel.orderFrontRegardless()
            // Clicks anywhere else dismiss the drop and still do their job.
            outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.close() }
        } else {
            stopWatching()
            if wasOpen, isOverNotch(pointer()) {
                mustLeave = true
                watchPointer()
            }
        }
        wake()
        if wasOpen != isOpen { onChange() }
    }

    private func stopWatching() {
        if let outside { NSEvent.removeMonitor(outside) }
        outside = nil
    }

    private func placePanel() {
        let size = scene.size
        let frame = CGRect(x: layout.panelFrame.midX - size.width / 2, y: layout.panelFrame.maxY - size.height,
                           width: size.width, height: size.height)
        if panel.frame != frame { panel.setFrame(frame, display: false) }
    }

    private func wake() {
        guard let link, link.isPaused else { return }
        lastFrame = 0
        link.isPaused = false
    }

    @objc private func frame(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        let dt = lastFrame == 0 ? 1.0 / 120 : min(0.05, now - lastFrame)
        lastFrame = now
        let busy = scene.step(dt, reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        if !busy { link.isPaused = true }
        if scene.isTuckedAway, let destination {
            self.destination = nil
            SpaceSwitcher.shared.go(to: destination, key: layout.uuid, frame: layout.screenFrame)
        }
    }
}
