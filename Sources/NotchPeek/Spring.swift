import Foundation

/// Critically damped spring, solved exactly so it is stable at any frame rate.
struct Spring {
    var value: Double
    var velocity: Double = 0
    var target: Double

    init(_ value: Double) {
        self.value = value
        target = value
    }

    mutating func step(_ dt: Double, speed: Double) {
        let x = value - target
        let k = velocity + speed * x
        let decay = exp(-speed * dt)
        value = target + (x + k * dt) * decay
        velocity = (velocity - speed * k * dt) * decay
        if isSettled { snap(to: target) }
    }

    mutating func snap(to newValue: Double) {
        value = newValue
        target = newValue
        velocity = 0
    }

    var isSettled: Bool { abs(value - target) < 0.0005 && abs(velocity) < 0.005 }
}
