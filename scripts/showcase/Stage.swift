import AppKit

// Everything the films share. The drop, the icons around the notch and the
// hover detection are the app's own code; the screen under them is made up.

/// A display that doesn't exist, so that the result is the same on any Mac.
final class StageScreen: NSScreen {
    static let size = CGSize(width: 1512, height: 982)
    static let bar: CGFloat = 32, notch: CGFloat = 186
    override var deviceDescription: [NSDeviceDescriptionKey: Any] { NSScreen.main!.deviceDescription }
    override var frame: NSRect { NSRect(origin: .zero, size: Self.size) }
    override var visibleFrame: NSRect { NSRect(x: 0, y: 0, width: Self.size.width, height: Self.size.height - Self.bar) }
    override var backingScaleFactor: CGFloat { 2 }
    override var safeAreaInsets: NSEdgeInsets { NSEdgeInsets(top: Self.bar, left: 0, bottom: 0, right: 0) }
    override var __auxiliaryTopLeftArea: NSRect {
        NSRect(x: 0, y: Self.size.height - Self.bar, width: (Self.size.width - Self.notch) / 2, height: Self.bar)
    }
    override var __auxiliaryTopRightArea: NSRect {
        NSRect(x: (Self.size.width + Self.notch) / 2, y: Self.size.height - Self.bar, width: (Self.size.width - Self.notch) / 2, height: Self.bar)
    }
}

let fps = 60.0
let canvas = CGSize(width: 1600, height: 1000)
let stage = StageScreen.size
let layout = ScreenLayout(screen: StageScreen())!
let middle = stage.width / 2

/// A film: where the pointer and the camera go, and what is drawn over the
/// desktop. Points are measured from the top left corner of the display.
struct Film {
    var length: Double
    /// Desktop shown at the start.
    var start = 1
    /// Where the pointer has to be, and when.
    var route: [(time: Double, point: CGPoint)]
    var clicks: [Double] = []
    /// Camera: magnification and the point it looks at.
    var camera: [(time: Double, zoom: Double, x: Double, y: Double)]
    var menus = ["File", "Edit", "View", "Window"]
    /// The first desktop has no window, to leave room for others.
    var isBare = false
    /// Whether resting on the notch opens the drop, or only bulges it.
    var opensOnHover: (Double) -> Bool = { _ in false }
    /// 0 hides the icons around the notch behind it, 1 shows them.
    var peek: (Double) -> Double = { _ in 1 }
    /// Desktop reached by a swipe rather than through the drop.
    var swipe: ((Double) -> Double)?
    var windows: (CGContext, Double) -> Void = { _, _ in }
    var menuBar: (CGContext, Double) -> Void = { _, _ in }
    /// Drawn over the picture itself, not over the display.
    var caption: (CGContext, Double) -> Void = { _, _ in }
    /// Fades back into the first frame, when the end differs from the start.
    var loops = false
}

func cell(_ index: Int) -> CGPoint { CGPoint(x: middle + (CGFloat(index) - 2) * 52 + 4, y: 78) }

func ease(_ t: Double) -> Double { let t = max(0, min(1, t)); return t * t * t * (t * (t * 6 - 15) + 10) }
/// Goes from 0 to 1 between two moments.
func ramp(_ time: Double, _ from: Double, _ to: Double) -> Double { ease((time - from) / (to - from)) }

func pointer(at time: Double) -> CGPoint {
    let next = film.route.firstIndex { $0.time > time } ?? film.route.count - 1
    let a = film.route[max(0, next - 1)], b = film.route[next]
    let t = ease((time - a.time) / max(0.001, b.time - a.time))
    // Hands move along slight arcs.
    let bend = sin(t * .pi) * 0.05
    let dx = b.point.x - a.point.x, dy = b.point.y - a.point.y
    return CGPoint(x: a.point.x + dx * t - dy * bend, y: a.point.y + dy * t + dx * bend * (b.point.y < 20 && a.point.y > 200 && b.time - a.time < 0.6 ? 0 : 1))
}

func view(at time: Double) -> (zoom: Double, x: Double, y: Double) {
    let next = film.camera.firstIndex { $0.time > time } ?? film.camera.count - 1
    let a = film.camera[max(0, next - 1)], b = film.camera[next]
    let t = ease((time - a.time) / max(0.001, b.time - a.time))
    return (a.zoom * pow(b.zoom / a.zoom, t), a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
}
