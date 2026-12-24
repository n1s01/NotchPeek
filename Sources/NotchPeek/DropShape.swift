import CoreGraphics
import Foundation

/// Spring that may overshoot, for things that should feel like liquid.
struct LiquidSpring {
    var value: Double
    var velocity = 0.0
    var target: Double
    /// Seconds one swing takes, and how much of it is damped (1: no overshoot).
    var response: Double
    var damping: Double

    init(_ value: Double, response: Double = 0.4, damping: Double = 0.7) {
        self.value = value
        target = value
        self.response = response
        self.damping = damping
    }

    mutating func step(_ dt: Double) {
        let omega = 2 * Double.pi / response
        let parts = max(1, Int((dt * 480).rounded(.up)))
        let h = dt / Double(parts)
        for _ in 0..<parts {
            velocity += (omega * omega * (target - value) - 2 * damping * omega * velocity) * h
            value += velocity * h
        }
        if isSettled { snap(to: target) }
    }

    mutating func snap(to newValue: Double) {
        value = newValue
        target = newValue
        velocity = 0
    }

    var isSettled: Bool { abs(value - target) < 0.002 && abs(velocity) < 0.02 }
}

/// Outline of a drop hanging from the notch: two rounded boxes that melt into
/// each other when close, the way surface tension joins liquids. Coordinates
/// start at the middle of the screen's top edge, y pointing down.
struct DropShape {
    struct Box {
        var centerY: Double
        var halfWidth: Double
        var halfHeight: Double
        var radius: Double

        func distance(_ x: Double, _ y: Double) -> Double {
            let r = min(radius, halfWidth, halfHeight)
            let qx = abs(x) - halfWidth + r, qy = abs(y - centerY) - halfHeight + r
            return hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r
        }
    }

    var notch: Box
    var drop: Box
    /// How far apart the two still attract each other.
    var tension: Double

    private func distance(_ x: Double, _ y: Double) -> Double {
        let a = notch.distance(x, y), b = drop.distance(x, y)
        guard tension > 0.01 else { return min(a, b) }
        let h = max(tension - abs(a - b), 0) / tension
        return min(a, b) - h * h * tension / 4
    }

    /// Both boxes are centred and convex, so every row is one span around the
    /// middle, and the outline follows from the half-width of each row.
    private func halfWidth(at y: Double) -> Double {
        guard distance(0, y) < 0 else { return 0 }
        var inside = 0.0, outside = max(notch.halfWidth, drop.halfWidth) + tension
        for _ in 0..<16 {
            let x = (inside + outside) / 2
            if distance(x, y) < 0 { inside = x } else { outside = x }
        }
        return inside
    }

    var bottom: Double {
        var inside = max(drop.centerY, notch.centerY + notch.halfHeight - 1)
        var outside = max(inside, drop.centerY + drop.halfHeight) + tension + 1
        for _ in 0..<20 {
            let y = (inside + outside) / 2
            if distance(0, y) < 0 { inside = y } else { outside = y }
        }
        return inside
    }

    /// `origin` is the middle of the screen's top edge in a layer whose y points up.
    func path(origin: CGPoint) -> CGPath {
        let end = bottom, top = drop.centerY - drop.halfHeight
        var rows = Array(stride(from: -2, to: end, by: 0.5))
        // Nearly flat edges need rows packed much closer together.
        for i in 0...40 {
            let s = Double(i) / 40, near = 26 * s * s
            rows += [end - near, top - near, top + near]
        }
        rows = rows.filter { $0 >= -2 && $0 <= end }.sorted()

        let path = CGMutablePath()
        var run: [(x: Double, y: Double)] = []
        func close() {
            if run.count > 1 {
                let right = run.map { CGPoint(x: origin.x + $0.x, y: origin.y - $0.y) }
                let left = run.reversed().map { CGPoint(x: origin.x - $0.x, y: origin.y - $0.y) }
                path.addLines(between: right + left)
                path.closeSubpath()
            }
            run = []
        }
        for y in rows {
            let x = halfWidth(at: y)
            if x > 0 { run.append((x, y)) } else { close() }
        }
        close()
        return path
    }
}
