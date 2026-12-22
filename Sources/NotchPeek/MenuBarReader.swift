import AppKit
import ApplicationServices

/// How much of the menu bar is taken, measured from the display's own edges so
/// that the numbers also apply to other displays.
struct MenuBarUsage: Equatable {
    /// From the left edge to the end of the front app's menus.
    var menus: CGFloat = 0
    /// From the right edge to the start of the status icons.
    var icons: CGFloat = 0
}

/// Finds out where menus end and status icons begin. macOS only tells this to
/// apps allowed to use Accessibility; without it `read` returns nil.
enum MenuBarReader {
    struct Bar {
        let display: CGRect
        let gapStart: CGFloat
        let gapEnd: CGFloat
    }

    static var isAllowed: Bool { AXIsProcessTrusted() }

    static func askForAccess() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func read(bars: [Bar]) -> MenuBarUsage? {
        guard isAllowed else { return nil }
        var usage = MenuBarUsage()
        for app in NSWorkspace.shared.runningApplications where app.processIdentifier > 0 {
            for frame in items(of: app.processIdentifier, in: "AXExtrasMenuBar") {
                // Icons that don't fit are parked behind the notch or off-screen.
                guard let bar = bars.first(where: { contains($0, frame) }), frame.minX >= bar.gapEnd - 1 else { continue }
                usage.icons = max(usage.icons, bar.display.maxX - frame.minX)
            }
        }
        if let front = NSWorkspace.shared.menuBarOwningApplication {
            for frame in items(of: front.processIdentifier, in: kAXMenuBarAttribute) {
                guard let bar = bars.first(where: { contains($0, frame) }), frame.maxX <= bar.gapStart + 1 else { continue }
                usage.menus = max(usage.menus, frame.maxX - bar.display.minX)
            }
        }
        return usage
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
            scale = max(0.55, min(1, usable / one))
        }
    }

    init(showsSecond: Bool = true) { self.showsSecond = showsSecond }
}
