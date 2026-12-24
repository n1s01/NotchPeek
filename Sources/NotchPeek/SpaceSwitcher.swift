import AppKit

/// Takes the user to a desktop. macOS has no call for that, but it does follow
/// an activated app to the desktop its window is on. So an invisible window of
/// our own is put on the target desktop and activated; unlike activating the
/// app that lives there, this also reaches empty desktops and apps that have
/// windows on several desktops, and needs no permission.
final class SpaceSwitcher {
    static let shared = SpaceSwitcher()

    private final class Courier: NSWindow {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { true }
    }

    private var courier: Courier?
    private var poll: Timer?

    /// `key` is the display's name in `SpaceReader`, `frame` its screen frame.
    func go(to space: SpaceID, key: String, frame: CGRect) {
        finish()
        guard let from = current(key), from != space else { return }
        let previous = NSWorkspace.shared.frontmostApplication

        let window = Courier(contentRect: CGRect(x: frame.midX, y: frame.midY, width: 10, height: 10),
                             styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.animationBehavior = .none
        window.orderFrontRegardless()
        let cid = CGSMainConnectionID(), ids = [window.windowNumber] as CFArray
        CGSAddWindowsToSpaces(cid, ids, [space] as CFArray)
        CGSRemoveWindowsFromSpaces(cid, ids, [from] as CFArray)
        courier = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)

        let deadline = Date().addingTimeInterval(1.5)
        let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.current(key) == space {
                self.finish()
                self.focus(space)
            } else if Date() > deadline {
                self.finish()
                previous?.activate()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        poll = timer
    }

    private func current(_ key: String) -> SpaceID? {
        let all = SpaceReader.currentSpaces()
        return all[key] ?? all["Main"]
    }

    private func finish() {
        poll?.invalidate()
        poll = nil
        courier?.close()
        courier = nil
    }

    /// Hands the keyboard to the front window of the desktop. An empty desktop
    /// gets nothing: activating Finder there would jump to wherever its windows are.
    private func focus(_ space: SpaceID) {
        var psn = ProcessSerial()
        guard let window = SpaceReader.frontWindow(of: space), GetProcessForPID(window.pid, &psn) == 0 else { return }
        _SLPSSetFrontProcessWithOptions(&psn, window.id, 0x200)
    }
}
