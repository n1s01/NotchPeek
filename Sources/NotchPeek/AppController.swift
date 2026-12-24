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
    private var measureAgain = false
    private let probe = IconProbe()
    private let fitItem = NSMenuItem(title: "", action: #selector(allowFitting), keyEquivalent: "")
    private var statusItem: NSStatusItem?
    private let loginItem = NSMenuItem(title: "", action: #selector(toggleLogin), keyEquivalent: "")
    private let secondItem = NSMenuItem(title: "", action: #selector(toggleSecondStep), keyEquivalent: "")
    private var sizeItems: [NSMenuItem] = []
    private var triggerItems: [NSMenuItem] = []
    private var fullScreenItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        rebuild()
        observe()
        showStatusItem()
        probe.onChange = { [weak self] in self?.measureMenuBar() }
        probe.renew()
    }

    func applicationWillTerminate(_ notification: Notification) {
        overlays.forEach { $0.close() }
        space.destroy()
    }

    /// Opening the app again shows its settings.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem?.button?.performClick(nil)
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

    /// Menus come and go without notice, so their edges are re-read
    /// regularly, away from both drawing and desktop tracking.
    private func measureMenuBar() {
        guard !measuring else { measureAgain = true; return }
        measuring = true
        let bars = overlays.map(\.layout.bar), reading = probe.reading
        menuBarReader.async {
            let usage = MenuBarReader.read(bars: bars, probe: reading)
            DispatchQueue.main.async {
                self.measuring = false
                self.overlays.forEach { $0.apply(usage) }
                if self.measureAgain {
                    self.measureAgain = false
                    self.measureMenuBar()
                }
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
            self?.overlays.forEach { $0.closeDrop(); $0.wake() }
            self?.refresh()
            self?.measureMenuBar()
            self?.probe.renew(ifOlderThan: 60)
        }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
                     NSWorkspace.didWakeNotification] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
        }
        // A new app may bring its own status icon, usually a moment later.
        workspace.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            for delay in [1.0, 6] { DispatchQueue.main.asyncAfter(deadline: .now() + delay) { self?.probe.renew(ifOlderThan: 0.9) } }
        }
        workspace.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                IconCache.forget(app.processIdentifier)
            }
            self?.refresh()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.rebuild() }

        // The macOS setting for the menu bar in full screen has changed.
        DistributedNotificationCenter.default().addObserver(
            forName: .init("AppleInterfaceFullScreenMenuBarVisibilityChangedNotification"), object: nil, queue: .main
        ) { [weak self] _ in self?.overlays.forEach { $0.wake() } }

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
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "NotchPeek")
        item.isVisible = true
        item.menu = makeMenu()
        statusItem = item
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let triggers = NSMenu()
        for (trigger, title) in [(Settings.Trigger.click, text("По клику", "On click")),
                                 (.hover, text("По наведению", "On hover"))] {
            let choice = NSMenuItem(title: title, action: #selector(chooseTrigger(_:)), keyEquivalent: "")
            choice.target = self
            choice.tag = trigger.rawValue
            triggers.addItem(choice)
            triggerItems.append(choice)
        }
        let triggerItem = NSMenuItem(title: text("Открывать каплю", "Open the drop"), action: nil, keyEquivalent: "")
        triggerItem.submenu = triggers
        menu.addItem(triggerItem)

        secondItem.title = text("Показывать два шага", "Show two steps")
        secondItem.target = self
        menu.addItem(secondItem)

        let modes = NSMenu()
        for (mode, title) in [(Settings.FullScreen.likeMenuBar, text("Как строка меню macOS", "Same as the menu bar")),
                              (.always, text("Показывать всегда", "Always show")),
                              (.whileSwitching, text("Только при переключении", "Only while switching"))] {
            let choice = NSMenuItem(title: title, action: #selector(chooseFullScreen(_:)), keyEquivalent: "")
            choice.target = self
            choice.tag = mode.rawValue
            modes.addItem(choice)
            fullScreenItems.append(choice)
        }
        fullScreenItems[0].toolTip = text("Системные настройки → «Строка меню» → «Автоматически скрывать и показывать строку меню»",
                                          "System Settings → Menu Bar → “Automatically hide and show the menu bar”")
        let modeItem = NSMenuItem(title: text("Иконки в полном экране", "Icons in full screen"), action: nil, keyEquivalent: "")
        modeItem.submenu = modes
        menu.addItem(modeItem)

        let sizes = NSMenu()
        for (size, title) in [(Settings.IconSize.small, text("Маленькие", "Small")),
                              (.normal, text("Обычные", "Normal")), (.large, text("Крупные", "Large"))] {
            let choice = NSMenuItem(title: title, action: #selector(chooseSize(_:)), keyEquivalent: "")
            choice.target = self
            choice.tag = size.rawValue
            sizes.addItem(choice)
            sizeItems.append(choice)
        }
        let sizeItem = NSMenuItem(title: text("Размер иконок", "Icon size"), action: nil, keyEquivalent: "")
        sizeItem.submenu = sizes
        menu.addItem(sizeItem)

        fitItem.title = text("Подстраиваться под меню приложений", "Fit around app menus")
        fitItem.toolTip = text("Нужно разрешение на управление Mac: без него не видно, где кончаются меню",
                               "Needs permission to control the Mac, the only way to see where the menus end")
        fitItem.target = self
        menu.addItem(fitItem)

        menu.addItem(.separator())
        loginItem.title = text("Запускать при входе", "Launch at login")
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(withTitle: text("Выйти из NotchPeek", "Quit NotchPeek"),
                     action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        overlays.forEach { $0.closeDrop() }
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        secondItem.state = Settings.showsSecondStep ? .on : .off
        sizeItems.forEach { $0.state = $0.tag == Settings.iconSize.rawValue ? .on : .off }
        triggerItems.forEach { $0.state = $0.tag == Settings.trigger.rawValue ? .on : .off }
        fullScreenItems.forEach { $0.state = $0.tag == Settings.fullScreen.rawValue ? .on : .off }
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

    @objc private func toggleSecondStep() {
        Settings.showsSecondStep.toggle()
        overlays.forEach { $0.wake() }
    }

    @objc private func chooseTrigger(_ sender: NSMenuItem) {
        if let trigger = Settings.Trigger(rawValue: sender.tag) { Settings.trigger = trigger }
    }

    @objc private func chooseFullScreen(_ sender: NSMenuItem) {
        if let mode = Settings.FullScreen(rawValue: sender.tag) { Settings.fullScreen = mode }
        overlays.forEach { $0.wake() }
    }

    @objc private func chooseSize(_ sender: NSMenuItem) {
        guard let size = Settings.IconSize(rawValue: sender.tag) else { return }
        Settings.iconSize = size
        rebuild()
        measureMenuBar()
    }
}
