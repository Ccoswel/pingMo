// swiftc PingMo/Physics.swift Tests/PhysicsCheck.swift -o /tmp/PhysicsCheck && /tmp/PhysicsCheck
import CoreGraphics
import Foundation

@main
enum PhysicsCheck {
    static func near(_ value: CGFloat, _ expected: CGFloat, file: StaticString = #file, line: UInt = #line) {
        precondition(abs(value - expected) < 0.00001, "Expected \(expected), got \(value)", file: file, line: line)
    }

    static func body(_ x: CGFloat, _ dx: CGFloat, mass: CGFloat = 1, pinned: Bool = false) -> Physics.Body {
        .init(p: CGPoint(x: x, y: 0), v: CGVector(dx: dx, dy: 0), radius: 20, mass: mass, pinned: pinned)
    }

    static func main() {
        var a = body(0, 210)
        for _ in 0..<120 { Physics.advance(&a, acceleration: .zero, dt: 1 / 120) }
        near(a.v.dx, 210 * exp(-1.45))
        precondition(abs(a.p.x - (210 - a.v.dx) / 1.45) < 0.002)
        Physics.advance(&a, acceleration: CGVector(dx: -100_000, dy: 100_000), dt: 1 / 120)
        near(hypot(a.v.dx, a.v.dy), 640)

        // A head-on collision conserves momentum, with some extra spring at mid speed.
        a = body(0, 200, mass: 1.2)
        a.v.dy = 20
        var b = body(38, 0, mass: 0.8)
        near(Physics.collide(&a, &b)!, 200 / 385)
        near(b.p.x - a.p.x, 40)
        near(a.p.x * a.mass + b.p.x * b.mass, 38 * 0.8)
        near(a.v.dx * a.mass + b.v.dx * b.mass, 200 * 1.2)
        near(a.v.dy, 20)
        near(b.v.dy, 0)
        precondition(b.v.dx - a.v.dx > 200)
        precondition(Physics.collide(&a, &b) == nil)

        // Overlap while separating must not cause a second hit.
        a = body(0, -100)
        b = body(30, 100)
        precondition(Physics.collide(&a, &b) == nil)
        near(a.v.dx, -100)
        near(b.p.x - a.p.x, 40)

        // A hard hit transfers speed elastically and caps the haptic output.
        a = body(0, 400)
        b = body(40, -50)
        near(Physics.collide(&a, &b)!, 1)
        near(a.v.dx, -50)
        near(b.v.dx, 400)

        // Pinning over another body should move only the other body.
        a = body(10, 300, pinned: true)
        b = body(10, -60)
        Physics.advance(&a, acceleration: CGVector(dx: 500, dy: 20), dt: 1 / 120)
        near(Physics.collide(&a, &b)!, 60 / 385)
        near(a.p.x, 10)
        near(a.v.dx, 0)
        near(b.p.x, 50)
        precondition(b.v.dx > 0)
        b = body(10, 0, pinned: true)
        precondition(Physics.collide(&a, &b) == nil)
        near(b.p.x, 10)
        b.pinned = false
        precondition(Physics.collide(&a, &b) == nil)
        near(b.p.x, 50)

        let island = CGRect(x: 10, y: 60, width: 360, height: 500)
        func margin(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
            Physics.margin(CGPoint(x: x, y: y), in: island, corner: 50)
        }
        near(margin(190, 310), 180)
        near(margin(190, 560), 0)
        near(margin(373, 310), -3)
        near(margin(10, 60), 50 - hypot(50, 50))
        near(margin(30, 70), 0)
        near(margin(350, 550), 0)
        print("Physics checks passed")
    }
}
