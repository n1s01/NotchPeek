import AppKit
import ServiceManagement

final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static let shared = AppController()

    private let space = OverlaySpace()
    private var overlays: [DisplayOverlay] = []
    private var timer: Timer?
    private let reader = DispatchQueue(label: "NotchPeek.SpaceReader", qos: .userInitiated)
    private var refreshing = false
    private var refreshAgain = false
    private let menuBarReader = DispatchQueue(label: "NotchPeek.MenuBarReader", qos: .utility)
    private var measuring = false
    private let fitItem = NSMenuItem(title: "", action: #selector(allowFitting), keyEquivalent: "")
    private var statusItem: NSStatusItem?
    private let loginItem = NSMenuItem(title: "", action: #selector(toggleLogin), keyEquivalent: "")
    private let hideIconKey = "hideMenuBarIcon"

    func applicationDidFinishLaunching(_ notification: Notification) {
        rebuild()
        observe()
        if !UserDefaults.standard.bool(forKey: hideIconKey) { showStatusItem() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        overlays.forEach { $0.close() }
        space.destroy()
    }

    /// Launching the app again brings a hidden menu bar icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        UserDefaults.standard.set(false, forKey: hideIconKey)
        showStatusItem()
        return false
    }

    // MARK: Updates

    /// Reading every window may take tens of milliseconds, so it happens in the
    /// background; requests that arrive meanwhile collapse into one.
    func refresh() {
        guard !refreshing else { refreshAgain = true; return }
        refreshing = true
        reader.async {
            let all = SpaceReader.snapshot()
            for display in all.values {
                for pid in display.spaces.flatMap(\.apps) { _ = IconCache.icon(pid) }
            }
            DispatchQueue.main.async { self.finishRefresh(all) }
        }
    }

    /// Menu bar items come and go without notice, so their edges are re-read
    /// regularly, away from both drawing and desktop tracking.
    private func measureMenuBar() {
        guard !measuring else { return }
        measuring = true
        let bars = overlays.map(\.layout.bar)
        menuBarReader.async {
            let usage = MenuBarReader.read(bars: bars)
            DispatchQueue.main.async {
                self.measuring = false
                self.overlays.forEach { $0.apply(usage) }
            }
        }
    }

    private func finishRefresh(_ all: [String: DisplaySpaces]) {
        refreshing = false
        for overlay in overlays {
            if let spaces = all[overlay.layout.uuid] {
                overlay.apply(spaces)
            } else if let shared = all["Main"], overlay.layout.displayID == CGMainDisplayID() {
                overlay.apply(shared)
            }
        }
        if refreshAgain {
            refreshAgain = false
            refresh()
        }
    }

    private func rebuild() {
        let wanted = NSScreen.screens.compactMap { s in ScreenLayout(screen: s).map { (s, $0) } }
        // The menu bar height is unknown on notch-less full-screen desktops, so
        // an unchanged display keeps its overlay.
        guard wanted.map(\.1) != overlays.map(\.layout) else { return refresh() }
        overlays.forEach { $0.close() }
        overlays = wanted.map { DisplayOverlay(screen: $0.0, layout: $0.1, space: space) }
        refresh()
    }

    private func observe() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.overlays.forEach { $0.wake() }
            self?.refresh()
            self?.measureMenuBar()
        }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
                     NSWorkspace.didWakeNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        }
        workspace.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                IconCache.forget(app.processIdentifier)
            }
            self?.refresh()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.rebuild() }

        // Opening or closing a window sends no notification.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            self?.refresh()
            self?.measureMenuBar()
        }
        timer.tolerance = 0.4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    // MARK: Menu

    private func text(_ ru: String, _ en: String) -> String {
        Locale.preferredLanguages.first?.hasPrefix("ru") == true ? ru : en
    }

    private func showStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "NotchPeek")
        let menu = NSMenu()
        menu.delegate = self
        loginItem.title = text("Запускать при входе", "Launch at login")
        loginItem.target = self
        loginItem.menu?.removeItem(loginItem)
        menu.addItem(loginItem)
        fitItem.title = text("Подстраиваться под строку меню", "Fit around menu bar items")
        fitItem.toolTip = text("Нужен Универсальный доступ: только так видно, где начинаются значки",
                               "Needs Accessibility, the only way to see where the icons begin")
        fitItem.target = self
        fitItem.menu?.removeItem(fitItem)
        menu.addItem(fitItem)
        let hide = menu.addItem(withTitle: text("Скрыть эту иконку", "Hide this icon"),
                                action: #selector(hideIcon), keyEquivalent: "")
        hide.target = self
        hide.toolTip = text("Чтобы вернуть, откройте NotchPeek ещё раз", "Open NotchPeek again to bring it back")
        menu.addItem(.separator())
        menu.addItem(withTitle: text("Выйти из NotchPeek", "Quit NotchPeek"),
                     action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        fitItem.state = MenuBarReader.isAllowed ? .on : .off
    }

    @objc private func allowFitting() {
        if MenuBarReader.isAllowed {
            // Only the user can take the permission back.
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        } else {
            MenuBarReader.askForAccess()
        }
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    @objc private func hideIcon() {
        UserDefaults.standard.set(true, forKey: hideIconKey)
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
    }
}
