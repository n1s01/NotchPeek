import CoreGraphics
import Foundation

/// Tells a pointer that came to rest from one that is passing by: it has to
/// have barely moved during the last moment.
struct HoverIntent {
    static let window = 0.15
    /// Longest way, in points, a resting hand still moves the pointer in that time.
    static let slack = 9.0

    private var trail: [(time: Double, point: CGPoint)] = []

    mutating func reset() { trail = [] }

    /// Feed the pointer regularly while it is over the target.
    mutating func isDeliberate(at point: CGPoint, time: Double) -> Bool {
        trail.append((time, point))
        // Keep one sample older than the window, so that the trail spans all of it.
        while trail.count > 2, time - trail[1].time >= Self.window { trail.removeFirst() }
        guard time - trail[0].time >= Self.window else { return false }
        let way = zip(trail, trail.dropFirst()).reduce(0.0) { sum, step in
            sum + hypot(step.1.point.x - step.0.point.x, step.1.point.y - step.0.point.y)
        }
        return way <= Self.slack
    }
}
