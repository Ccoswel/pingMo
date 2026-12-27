import CoreGraphics
import Foundation

enum Physics {
    struct Body {
        var p: CGPoint
        var v: CGVector
        var radius: CGFloat
        var mass: CGFloat
        var pinned: Bool = false
    }

    private static let drag: CGFloat = 1.45
    private static let speedLimit: CGFloat = 640

    private static func limited(_ v: CGVector) -> CGVector {
        let speed = hypot(v.dx, v.dy)
        guard speed > speedLimit else { return v }
        let scale = speedLimit / speed
        return CGVector(dx: v.dx * scale, dy: v.dy * scale)
    }

    static func advance(_ b: inout Body, acceleration: CGVector, dt: CGFloat) {
        if b.pinned {
            b.v = .zero
            return
        }
        guard dt > 0 else { return }

        // Integrate constant acceleration with linear drag for the whole substep.
        let initial = limited(b.v)
        let decay = exp(-drag * dt)
        let gain = (1 - decay) / drag
        b.v = limited(CGVector(dx: initial.dx * decay + acceleration.dx * gain,
                               dy: initial.dy * decay + acceleration.dy * gain))
        b.p.x += (initial.dx + b.v.dx) * (0.5 * dt)
        b.p.y += (initial.dy + b.v.dy) * (0.5 * dt)
    }

    /// Resolves a pair once. Only closing normal velocity contributes to haptics.
    static func collide(_ a: inout Body, _ b: inout Body) -> CGFloat? {
        let dx = b.p.x - a.p.x
        let dy = b.p.y - a.p.y
        let reach = a.radius + b.radius
        let distance2 = dx * dx + dy * dy
        guard distance2 <= reach * reach else { return nil }

        if a.pinned { a.v = .zero }
        if b.pinned { b.v = .zero }
        let invA: CGFloat = a.pinned ? 0 : 1 / a.mass
        let invB: CGFloat = b.pinned ? 0 : 1 / b.mass
        let sum = invA + invB
        guard sum > 0 else { return nil }

        let distance = sqrt(distance2)
        let vx = a.v.dx - b.v.dx
        let vy = a.v.dy - b.v.dy
        let nx: CGFloat
        let ny: CGFloat
        if distance > 0 {
            nx = dx / distance
            ny = dy / distance
        } else {
            // Two bodies can start at the same point when the player pins a spot.
            let speed = hypot(vx, vy)
            nx = speed > 0 ? vx / speed : 1
            ny = speed > 0 ? vy / speed : 0
        }

        let correction = (reach - distance) / sum
        a.p.x -= correction * invA * nx
        a.p.y -= correction * invA * ny
        b.p.x += correction * invB * nx
        b.p.y += correction * invB * ny

        let closing = vx * nx + vy * ny
        guard closing > 0 else { return nil }
        // A little spring at mid speeds. Gentle taps and hard hits stay elastic.
        let spring = max(0, 1 - abs(closing - 200) / 170)
        let impulse = (2 + 0.16 * spring) * closing / sum
        a.v.dx -= impulse * invA * nx
        a.v.dy -= impulse * invA * ny
        b.v.dx += impulse * invB * nx
        b.v.dy += impulse * invB * ny
        return min(1, closing / 385)
    }

    /// Signed distance to the island edge. Positive inside and zero on the rim.
    static func margin(_ p: CGPoint, in rect: CGRect, corner: CGFloat) -> CGFloat {
        let r = max(0, min(corner, min(rect.width, rect.height) / 2))
        let x = abs(p.x - rect.midX) - rect.width / 2 + r
        let y = abs(p.y - rect.midY) - rect.height / 2 + r
        return r - hypot(max(x, 0), max(y, 0)) - min(max(x, y), 0)
    }
}
