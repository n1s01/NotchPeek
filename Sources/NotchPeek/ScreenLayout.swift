import AppKit

/// Geometry of the strip around the notch, measured from the screen itself so
/// no Mac model is hard-coded.
struct ScreenLayout: Equatable {
    let displayID: CGDirectDisplayID
    let uuid: String
    let hasNotch: Bool
    /// Width kept empty in the middle: the notch, or a small gap without one.
    let gap: CGFloat
    let iconSize: CGFloat
    /// Space between the notch and the nearest icon.
    let margin: CGFloat = 7
    /// Distance from the screen centre to the centre of the resting icon.
    let rest: CGFloat
    let scale: CGFloat
    let screenWidth: CGFloat
    let panelFrame: CGRect
    let screenFrame: CGRect

    /// The empty middle in global display coordinates.
    var bar: MenuBarReader.Bar {
        .init(id: displayID, display: CGDisplayBounds(displayID), gapStart: panelFrame.midX - gap / 2, gapEnd: panelFrame.midX + gap / 2)
    }

    /// Clickable area: the empty middle and some room on each side of it.
    func triggerFrame(left: CGFloat, right: CGFloat) -> CGRect {
        CGRect(x: panelFrame.midX - gap / 2 - left, y: panelFrame.minY, width: gap + left + right, height: panelFrame.height)
    }

    init?(screen: NSScreen) {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let number = screen.deviceDescription[key] as? NSNumber else { return nil }
        displayID = number.uint32Value
        guard let cfUUID = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else { return nil }
        uuid = CFUUIDCreateString(nil, cfUUID) as String

        let frame = screen.frame
        var center = frame.midX
        let barHeight: CGFloat
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea,
           screen.safeAreaInsets.top > 0, right.minX > left.maxX {
            hasNotch = true
            gap = right.minX - left.maxX
            center = (left.maxX + right.minX) / 2
            barHeight = screen.safeAreaInsets.top
        } else {
            hasNotch = false
            gap = 22
            let measured = frame.maxY - screen.visibleFrame.maxY
            barHeight = measured > 10 ? measured : 24
        }
        let normal = min(24, max(16, barHeight * 0.64))
        iconSize = min(barHeight - 4, normal * Settings.iconSize.factor).rounded()
        rest = gap / 2 + margin + iconSize / 2
        scale = screen.backingScaleFactor
        screenWidth = frame.width
        screenFrame = frame
        let width = (rest + 90) * 2
        panelFrame = CGRect(x: (center - width / 2).rounded(), y: frame.maxY - barHeight,
                            width: width, height: barHeight)
    }
}
