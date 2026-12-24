import AppKit
import ServiceManagement

if let flag = CommandLine.arguments.firstIndex(of: "--login") {
    do {
        switch CommandLine.arguments[safe: flag + 1] {
        case "on": try SMAppService.mainApp.register()
        case "off": try SMAppService.mainApp.unregister()
        default: break
        }
    } catch {
        print("Launch at login: \(error.localizedDescription)")
        exit(1)
    }
    switch SMAppService.mainApp.status {
    case .enabled: print("Launch at login: on")
    case .requiresApproval: print("Launch at login: allow it in System Settings > General > Login Items")
    default: print("Launch at login: off")
    }
    exit(0)
}

if CommandLine.arguments.contains("--dump") {
    for screen in NSScreen.screens { if let l = ScreenLayout(screen: screen) { print(l) } }
    for (display, state) in SpaceReader.snapshot() {
        print("display \(display)")
        for space in state.spaces {
            let names = space.apps.map { NSRunningApplication(processIdentifier: $0)?.localizedName ?? "\($0)" }
            print(space.id == state.current ? " *" : "  ", space.id, space.isFullScreen ? "full-screen" : "desktop",
                  names, "anchor", space.anchor.map(String.init) ?? "none")
        }
    }
    MenuBarReader.dump().forEach { print($0) }
    exit(0)
}

if let flag = CommandLine.arguments.firstIndex(of: "--preview"), CommandLine.arguments.count > flag + 1 {
    Preview.write(to: CommandLine.arguments[flag + 1])
    exit(0)
}

if let flag = CommandLine.arguments.firstIndex(of: "--preview-drop"), CommandLine.arguments.count > flag + 1 {
    Preview.writeDrop(to: CommandLine.arguments[flag + 1])
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.delegate = AppController.shared
app.run()
