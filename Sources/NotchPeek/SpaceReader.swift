import AppKit

struct SpaceInfo: Equatable {
    let id: SpaceID
    let isFullScreen: Bool
    /// Apps on this space, front-most first, without duplicates.
    let apps: [pid_t]
    /// Window whose position reveals how far the space has been swiped.
    let anchor: CGWindowID?
}

struct DisplaySpaces: Equatable {
    let current: SpaceID
    let spaces: [SpaceInfo]
    var currentIndex: Int { spaces.firstIndex { $0.id == current } ?? 0 }
}

struct WindowRecord {
    let id: CGWindowID
    let pid: pid_t
    let owner: String
    let layer: Int
    let alpha: Double
    let bounds: CGRect
}

/// Reads desktops, their order and their windows from the WindowServer.
enum SpaceReader {
    private static let cid = CGSMainConnectionID()

    private static func rawDisplays() -> [[String: Any]] {
        CGSCopyManagedDisplaySpaces(cid) as? [[String: Any]] ?? []
    }

    private static func currentID(_ display: [String: Any]) -> SpaceID? {
        (display["Current Space"] as? [String: Any])?["id64"] as? Int
    }

    /// Display UUID -> spaces. With "Displays have separate Spaces" turned off,
    /// macOS reports a single entry called "Main".
    static func snapshot() -> [String: DisplaySpaces] {
        var result: [String: DisplaySpaces] = [:]
        for display in rawDisplays() {
            guard let key = display["Display Identifier"] as? String,
                  let current = currentID(display),
                  let raw = display["Spaces"] as? [[String: Any]] else { continue }
            result[key] = DisplaySpaces(current: current, spaces: raw.compactMap(describe))
        }
        return result
    }

    static func currentSpaces() -> [String: SpaceID] {
        var result: [String: SpaceID] = [:]
        for display in rawDisplays() {
            if let key = display["Display Identifier"] as? String { result[key] = currentID(display) }
        }
        return result
    }

    static func windows(_ ids: [CGWindowID]) -> [WindowRecord] {
        guard !ids.isEmpty else { return [] }
        var pointers = ids.map { UnsafeRawPointer(bitPattern: UInt($0)) }
        guard let array = CFArrayCreate(nil, &pointers, pointers.count, nil),
              let list = CGWindowListCreateDescriptionFromArray(array) as? [[String: Any]] else { return [] }
        return list.compactMap { w in
            guard let id = w[kCGWindowNumber as String] as? Int,
                  let pid = w[kCGWindowOwnerPID as String] as? Int,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict) else { return nil }
            return WindowRecord(
                id: CGWindowID(id), pid: pid_t(pid),
                owner: w[kCGWindowOwnerName as String] as? String ?? "",
                layer: w[kCGWindowLayer as String] as? Int ?? 0,
                alpha: w[kCGWindowAlpha as String] as? Double ?? 1,
                bounds: bounds)
        }
    }

    /// Windows of a space, front to back.
    private static func windows(on space: SpaceID) -> [WindowRecord] {
        var set: UInt64 = 0, clear: UInt64 = 0
        // Option 2 leaves out minimized windows; the result is ordered front to back.
        let ids = CGSCopyWindowsWithOptionsAndTags(cid, 0, [space] as CFArray, 2, &set, &clear) as? [Int] ?? []
        let order = Dictionary(ids.enumerated().map { (CGWindowID($1), $0) }, uniquingKeysWith: min)
        return windows(ids.map { CGWindowID($0) })
            .sorted { (order[$0.id] ?? 0) < (order[$1.id] ?? 0) }
    }

    private static func isVisibleApp(_ w: WindowRecord, fullScreen: Bool) -> Bool {
        guard w.layer == 0, w.alpha > 0.05, w.bounds.width >= 120, w.bounds.height >= 90, w.pid != getpid(),
              let app = NSRunningApplication(processIdentifier: w.pid) else { return false }
        return (app.activationPolicy == .regular || (fullScreen && app.icon != nil)) && !app.isHidden
    }

    /// The window that belongs in front on the given space.
    static func frontWindow(of space: SpaceID) -> WindowRecord? {
        windows(on: space).first { isVisibleApp($0, fullScreen: true) }
    }

    private static func describe(_ raw: [String: Any]) -> SpaceInfo? {
        guard let id = raw["id64"] as? Int else { return nil }
        let fullScreen = (raw["type"] as? Int) == 4

        let records = windows(on: id)
        var apps: [pid_t] = []
        for w in records where !apps.contains(w.pid) && isVisibleApp(w, fullScreen: fullScreen) { apps.append(w.pid) }
        // A full-screen app may still be loading its window: fall back to the owner.
        if apps.isEmpty, fullScreen {
            if let pid = raw["pid"] as? Int { apps = [pid_t(pid)] }
            else if let pids = raw["pid"] as? [Int] { apps = pids.map { pid_t($0) } }
        }

        // Wallpaper can't be dragged by the user, so it reliably shows the swipe position.
        let anchor = records.first { $0.layer < -1_000_000 && $0.owner == "WindowManager" }
            ?? records.first { $0.layer < -1_000_000 && $0.bounds.height > 400 }
        return SpaceInfo(id: id, isFullScreen: fullScreen, apps: apps, anchor: anchor?.id)
    }
}
