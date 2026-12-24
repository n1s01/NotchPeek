import AppKit
import ApplicationServices

/// How much of the menu bar is taken, measured from the display's own edges so
/// that the numbers also apply to other displays.
struct MenuBarUsage: Equatable {
    /// From the left edge to the end of the front app's menus, if known.
    var menus: CGFloat?
    /// From the right edge to the start of the status icons, if known.
    var icons: CGFloat?
    /// The display where status icons also stand left of the notch. macOS puts
    /// them there, starting from the notch, once the right side is full.
    var crowded: CGDirectDisplayID?
}

/// Finds out where menus end and status icons begin. Menus are only shown to
/// apps allowed to control the Mac, so without that their end is unknown.
enum MenuBarReader {
    struct Bar {
        let id: CGDirectDisplayID
        let display: CGRect
        let gapStart: CGFloat
        let gapEnd: CGFloat
    }

    /// Width of the button that reveals hidden status icons.
    private static let button: CGFloat = 22

    static var isAllowed: Bool { AXIsProcessTrusted() }

    static func askForAccess() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func read(bars: [Bar], probe: IconProbe.Reading?) -> MenuBarUsage {
        var usage = MenuBarUsage()
        if let probe, let bar = bars.first(where: { contains($0, probe.frame) }) {
            if probe.isShown, probe.frame.maxX <= bar.gapStart + 1 {
                usage.crowded = bar.id
            } else {
                // The probe itself is invisible, so its place is free.
                usage.icons = bar.display.maxX - probe.frame.maxX + (probe.isShown ? 0 : button)
            }
        }
        if isAllowed, let front = NSWorkspace.shared.menuBarOwningApplication {
            var menus: CGFloat = 0
            for frame in items(of: front.processIdentifier, in: kAXMenuBarAttribute) {
                guard let bar = bars.first(where: { contains($0, frame) }), frame.maxX <= bar.gapStart + 1 else { continue }
                menus = max(menus, frame.maxX - bar.display.minX)
            }
            usage.menus = menus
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
