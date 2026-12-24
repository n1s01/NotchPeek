import AppKit
import ApplicationServices

/// How much of the menu bar is taken, measured from the display's own edges so
/// that the numbers also apply to other displays.
struct MenuBarUsage: Equatable {
    /// From the left edge to the end of the front app's menus, if known.
    var menus: CGFloat?
    /// From the right edge to the start of the status icons, if known.
    var icons: CGFloat?
    /// Displays where status icons that found no room on the right are shown on
    /// the left. macOS fills that side starting from the notch, so a single one
    /// means that nothing else fits there.
    var spilled: Set<CGDirectDisplayID> = []
}

/// Finds out where menus end and status icons begin. macOS only tells this to
/// apps allowed to use Accessibility; without it only our own icon is known.
enum MenuBarReader {
    struct Bar {
        let id: CGDirectDisplayID
        let display: CGRect
        let gapStart: CGFloat
        let gapEnd: CGFloat
    }

    static var isAllowed: Bool { AXIsProcessTrusted() }

    static func askForAccess() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    /// `own` is the frame of our own status icon while it is visible.
    static func read(bars: [Bar], own: CGRect?) -> MenuBarUsage {
        var usage = MenuBarUsage()
        if let own { note(spilled: own, bars: bars, in: &usage) }
        guard isAllowed else { return usage }
        var icons: CGFloat = 0, menus: CGFloat = 0
        for app in owners {
            for frame in items(of: app.processIdentifier, in: "AXExtrasMenuBar") {
                note(spilled: frame, bars: bars, in: &usage)
                // Icons that are not shown are parked behind the notch, off-screen
                // or under the button that reveals them.
                guard let bar = bars.first(where: { contains($0, frame) }), frame.minX >= bar.gapEnd - 1 else { continue }
                icons = max(icons, bar.display.maxX - frame.minX)
            }
        }
        if let front = NSWorkspace.shared.menuBarOwningApplication {
            for frame in items(of: front.processIdentifier, in: kAXMenuBarAttribute) {
                guard let bar = bars.first(where: { contains($0, frame) }), frame.maxX <= bar.gapStart + 1 else { continue }
                menus = max(menus, frame.maxX - bar.display.minX)
            }
        }
        usage.icons = icons
        usage.menus = menus
        return usage
    }

    private static func note(spilled frame: CGRect, bars: [Bar], in usage: inout MenuBarUsage) {
        guard let bar = bars.first(where: { contains($0, frame) }), frame.maxX <= bar.gapStart + 1 else { return }
        usage.spilled.insert(bar.id)
    }

    /// Everything found in the menu bar, for diagnostics.
    static func dump() -> [String] {
        guard isAllowed else { return ["menu bar: Accessibility is off"] }
        return owners.flatMap { app in
            items(of: app.processIdentifier, in: "AXExtrasMenuBar").map { "menu bar: \(app.localizedName ?? "?") \($0)" }
        }
    }

    /// Apps without any interface can't have a status icon.
    private static var owners: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.processIdentifier > 0 && $0.activationPolicy != .prohibited }
    }

    private static func contains(_ bar: Bar, _ frame: CGRect) -> Bool {
        frame.width > 1 && bar.display.contains(CGPoint(x: frame.midX, y: frame.midY))
            && frame.midY < bar.display.minY + 60
    }

    private static func items(of pid: pid_t, in attribute: String) -> [CGRect] {
        let app = AXUIElementCreateApplication(pid)
        // A hung app must not hold everything up.
        AXUIElementSetMessagingTimeout(app, 0.1)
        guard let bar = value(app, attribute), CFGetTypeID(bar) == AXUIElementGetTypeID(),
              let children = value(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
        return children.compactMap { item in
            guard let p = value(item, kAXPositionAttribute), let s = value(item, kAXSizeAttribute),
                  CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
            var origin = CGPoint.zero, size = CGSize.zero
            AXValueGetValue(p as! AXValue, .cgPoint, &origin)
            AXValueGetValue(s as! AXValue, .cgSize, &size)
            return CGRect(origin: origin, size: size)
        }
    }

    private static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var result: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &result) == .success ? result : nil
    }
}

/// Decides how many desktops a side can show, and how large.
struct SideFit: Equatable {
    /// Smaller icons are unreadable, so they give way to the menu bar instead.
    static let smallest = 0.55

    var showsFirst = true
    var showsSecond = true
    var scale = 1.0

    /// `free` is the room between the notch and the menu bar items.
    init(free: Double, first: Double, second: Double, layout: ScreenLayout) {
        let usable = free - 4
        let one = Double(layout.margin) + Double(layout.iconSize) / 2 + first
        let two = one + Placement.spacing + Double(layout.iconSize) * Placement.farScale / 2 + second * Placement.farScale
        if Settings.showsSecondStep, usable >= two * 0.6 {
            scale = min(1, usable / two)
        } else {
            showsSecond = false
            showsFirst = usable >= one * Self.smallest
            scale = showsFirst ? min(1, usable / one) : 1
        }
    }

    init(showsSecond: Bool) { self.showsSecond = showsSecond }
}
