import QuartzCore

/// Polls the WindowServer for the swipe position on its own thread. Those calls
/// can stall while macOS is busy switching desktops, so they must never run on
/// the thread that draws.
final class SwipeSampler {
    struct Source {
        let displayKey: String
        /// Where a wallpaper window rests when its desktop is not sliding.
        let home: CGFloat
        let anchors: [SpaceID: CGWindowID]
        let current: SpaceID
    }

    struct Sample {
        let current: SpaceID
        /// How far the current desktop has moved from its resting place.
        let offset: CGFloat
    }

    private let lock = NSLock()
    private var source: Source?
    private var latest: Sample?
    private var active = false
    private var stopped = false
    private let onMotion: () -> Void

    init(onMotion: @escaping () -> Void) {
        self.onMotion = onMotion
        let thread = Thread { [weak self] in
            while let interval = self?.tick() { Thread.sleep(forTimeInterval: interval) }
        }
        thread.name = "NotchPeek.SwipeSampler"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    var sample: Sample? { lock.withLock { latest } }
    func follow(_ new: Source) { lock.withLock { source = new } }
    func setActive(_ value: Bool) { lock.withLock { active = value } }
    func stop() { lock.withLock { stopped = true } }

    private func tick() -> TimeInterval? {
        let (source, active, stopped) = lock.withLock { (self.source, self.active, self.stopped) }
        if stopped { return nil }
        guard let source else { return 0.05 }

        if !active {
            // Watch every desktop: right after a swipe the visible one may
            // already differ from the one we were told about.
            let moving = SpaceReader.windows(Array(source.anchors.values))
                .contains { abs($0.bounds.minX - source.home) > 0.5 }
            guard moving else { return 0.025 }
            setActive(true)
        }
        let all = SpaceReader.currentSpaces()
        let current = all[source.displayKey] ?? all["Main"] ?? source.current
        var offset: CGFloat = 0
        if let anchor = source.anchors[current], let window = SpaceReader.windows([anchor]).first {
            offset = window.bounds.minX - source.home
        }
        lock.withLock { latest = Sample(current: current, offset: offset) }
        if !active { DispatchQueue.main.async(execute: onMotion) }
        return 0.005
    }
}
