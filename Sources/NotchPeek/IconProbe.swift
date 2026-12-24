import AppKit

/// An invisible status icon that shows where the others begin.
///
/// macOS tells an app nothing about other status icons without full control
/// over the Mac, but it does tell where the app's own icon is. A new icon is
/// always placed left of all others, so an empty one marks their edge.
final class IconProbe {
    struct Reading: Equatable {
        /// In global display coordinates, with the origin at the top left.
        let frame: CGRect
        /// False when there is no room: macOS then keeps the icon under the
        /// button that reveals the hidden ones.
        let isShown: Bool
    }

    var onChange: (() -> Void)?
    private(set) var reading: Reading?
    private var item: NSStatusItem?
    private var born = Date.distantPast
    private var observers: [NSObjectProtocol] = []
    private var pending = false

    init() {
        for name in [NSWindow.didMoveNotification, NSWindow.didChangeOcclusionStateNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                guard let self, let window = note.object as? NSWindow, window === item?.button?.window else { return }
                settle()
            })
        }
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    /// Moves the probe back to the edge: icons that appeared later stand left of it.
    func renew(ifOlderThan age: TimeInterval = 0) {
        guard -born.timeIntervalSinceNow >= age else { return }
        born = Date()
        if let item { NSStatusBar.system.removeStatusItem(item) }
        let item = NSStatusBar.system.statusItem(withLength: 0)
        item.button?.isEnabled = false
        self.item = item
        settle()
    }

    /// A new icon is placed and shown in several steps; only the result counts.
    private func settle() {
        guard !pending else { return }
        pending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self else { return }
            pending = false
            guard let window = item?.button?.window, let main = NSScreen.screens.first, window.frame.minX > 0 else { return }
            let frame = window.frame
            let new = Reading(frame: CGRect(x: frame.minX, y: main.frame.maxY - frame.maxY, width: frame.width, height: frame.height),
                              isShown: window.occlusionState.contains(.visible))
            guard new != reading else { return }
            reading = new
            onChange?()
        }
    }
}
