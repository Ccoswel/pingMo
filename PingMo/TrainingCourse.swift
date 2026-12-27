import Foundation
import CoreGraphics

/// A local practice round. Coordinates are fractions of the painted floor,
/// independent of screen size. Demonstration traces never enter the game.
struct TrainingCourse {
    enum Phase { case tilt, dash, collision, dig, stop, gate, complete }
    enum Cue { case none, calibrated, aimed, hop, dash, hit, scrape, stop, retry, dug, gate, complete }
    private(set) var phase = Phase.tilt
    private(set) var settling = 0.55
    private(set) var age = 0.0
    private(set) var clock = 0.0
    private(set) var x = 0.26
    private(set) var y = 0.63
    private(set) var strength = 0.0
    private(set) var lastStroke = 0.0
    private(set) var depth = 0.0
    private(set) var still = 0.0
    private(set) var hold = 0.0
    private(set) var retryHint = 0.0
    private var nextCue = 0.0
    private var hopAge = 2.0

    var index: Int {
        switch phase {
        case .tilt: return 0
        case .dash, .collision: return 1
        case .dig, .stop: return 2
        case .gate, .complete: return 3
        }
    }
    var material: Int { depth < 0.26 ? 0 : depth < 0.57 ? 1 : depth < 0.82 ? 3 : 4 }
    var inside: Bool { abs(x - targetX) < 0.119 && abs(y - 0.63) < 0.16 }
    var targetX: Double { phase == .tilt ? 0.75 : 0.255 }
    var hopping: Bool { hopAge < 0.34 }
    var hop: Double { hopping ? sin(.pi * hopAge / 0.34) : 0 }
    var progress: Double {
        switch phase {
        case .tilt: return min(1, max(0, (x - 0.26) / 0.38))
        case .dash: return max(strength, lastStroke)
        case .collision, .complete: return 1
        case .dig: return depth
        case .stop: return min(1, still / 0.31)
        case .gate: return min(1, hold / 3)
        }
    }

    mutating func calibrate() {
        settling = 0.55
        strength = 0
        if phase == .stop { depth = 0.63; enter(.dig) }
    }

    private mutating func enter(_ next: Phase) {
        phase = next
        age = 0
        still = 0
        nextCue = 0
        strength = 0
        retryHint = 0
    }

    mutating func advance(_ seconds: Double, tilt: CGVector, impulse: CGVector, shake: Double) -> Cue {
        let dt = max(0, min(0.06, seconds))
        guard phase != .complete && dt > 0 else { return .none }
        clock += dt
        if settling > 0 {
            if shake > 0.16 { settling = 0.55 }
            else { settling = max(0, settling - dt) }
            return settling == 0 ? .calibrated : .none
        }
        age += dt
        hopAge += dt
        retryHint = max(0, retryHint - dt)
        let push = min(1, hypot(impulse.dx, impulse.dy))
        strength = max(shake, strength - dt * 2.2)

        switch phase {
        case .tilt, .gate:
            // A short horizontal lane lets beginners correct overshoot by
            // relaxing their wrist without having to steer back from a wall.
            let low = phase == .tilt ? 0.15 : targetX - 0.05
            let high = phase == .tilt ? targetX + 0.05 : 0.85
            x = min(high, max(low, x + tilt.dx * dt * 0.96))
            y += (0.63 - Double(tilt.dy) * 0.13 - y) * min(1, dt * 6)
            if phase == .tilt {
                if inside {
                    enter(.dash)
                    return .aimed
                }
            } else if inside {
                hold += dt
                if hold >= 3 {
                    enter(.complete)
                    return .complete
                }
                if age >= nextCue {
                    nextCue = age + 0.122
                    return .gate
                }
            } else { hold = 0 }
        case .dash:
            guard age > 0.36, push > 0 else { return .none }
            lastStroke = push
            if push < 0.44 {
                hopAge = 0
                retryHint = 1.45
                return .hop
            }
            enter(.collision)
            return .dash
        case .collision:
            let contact = 0.155
            if age <= contact {
                x = 0.68 - min(1, age / contact) * 0.245
            } else {
                x = 0.435 + min(1, (age - contact) * 3) * 0.213
                if age - dt <= contact { return .hit }
            }
            y = 0.63 - sin(min(1, age / 0.49) * .pi) * 0.06
            if age > 0.77 { enter(.dig) }
        case .dig:
            if shake >= 0.14 {
                depth += dt * (0.15 + min(1, shake) * 0.218) / 0.69
                if depth >= 1 {
                    depth = 1
                    enter(.stop)
                    return .stop
                }
                if age >= nextCue {
                    nextCue = age + 0.305 - 0.13 * depth
                    return .scrape
                }
            }
        case .stop:
            if shake < 0.14 {
                still += dt
                if still >= 0.31 {
                    enter(.gate)
                    return .dug
                }
            } else {
                still = 0
                if age > 0.89 {
                    depth = 0.54
                    enter(.dig)
                    retryHint = 1.7
                    return .retry
                }
            }
        case .complete: break
        }
        return .none
    }

    /// A marked, non-scoring demonstration, also available without Core Motion.
    mutating func demonstrate(_ dt: Double) -> Cue {
        let direction = phase == .tilt ? 0.52 : phase == .gate && x > targetX ? -0.46 : 0
        let tilt = CGVector(dx: age > 0.82 ? direction : 0, dy: 0)
        let impulse = phase == .dash && age > 1.42 ? CGVector(dx: -0.6, dy: 0) : .zero
        let shake = phase == .dig && age > 0.84 ? 0.52 + sin(age * 16) * 0.18 : 0
        return advance(dt, tilt: tilt, impulse: impulse, shake: shake)
    }
}
