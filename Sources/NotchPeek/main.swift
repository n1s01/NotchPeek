import AppKit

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
    exit(0)
}

if let flag = CommandLine.arguments.firstIndex(of: "--preview"), CommandLine.arguments.count > flag + 1 {
    Preview.write(to: CommandLine.arguments[flag + 1])
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.delegate = AppController.shared
app.run()
