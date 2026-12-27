// swiftc PingMo/Physics.swift PingMo/City.swift Tests/CityCheck.swift -o /tmp/CityCheck && /tmp/CityCheck
import CoreGraphics
import Foundation

@main
enum CityCheck {
    static let radius: CGFloat = 23
    static func close(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.00001 }

    // Compare the spatial lookup with every wall, including the far side of tile seams.
    static func clear(_ p: CGPoint, _ distance: CGFloat = 36) -> Bool {
        Physics.margin(p, in: City.bounds, corner: 36) > distance &&
        City.blocks.allSatisfy { Physics.margin(p, in: $0.rect, corner: 12) <= -distance }
    }

    static func main() {
        checkFlicks()
        checkSpawn()
        precondition(City.blocks.count == 4 * City.side * City.side)
        var missedWalls: [CGPoint] = []
        var missedClearance: [CGPoint] = []
        for (index, block) in City.blocks.enumerated() {
            let i = index / 4 % City.side, j = index / 4 / City.side
            let tile = CGRect(x: CGFloat(i) * City.tile, y: CGFloat(j) * City.tile,
                              width: City.tile, height: City.tile)
            let r = block.rect
            precondition(!r.isEmpty && tile.contains(r) && City.bounds.contains(r))
            precondition((0..<8).contains(block.kind) && City.names.indices.contains(block.theme))
            precondition(City.district(CGPoint(x: r.midX, y: r.midY)) == block.theme)
            precondition(!City.free(CGPoint(x: r.midX, y: r.midY)))
            for other in City.blocks.dropFirst(index + 1) {
                precondition(!r.intersects(other.rect))
            }

            // Four straight faces plus all four rounded corners.
            for dx in -1...1 {
                for dy in -1...1 where dx != 0 || dy != 0 {
                    let x = CGFloat(dx), y = CGFloat(dy)
                    let nx = x / hypot(x, y), ny = y / hypot(x, y)
                    func point(_ distance: CGFloat) -> CGPoint {
                        CGPoint(x: r.midX + x * (r.width / 2 - 12) + nx * (12 + distance),
                                y: r.midY + y * (r.height / 2 - 12) + ny * (12 + distance))
                    }
                    for d: CGFloat in [22, 35, 37] {
                        let p = point(d)
                        if City.free(p) != clear(p) { missedClearance.append(p) }
                    }
                    let p = point(radius - 1)
                    let v = CGVector(dx: -240 * nx - 20 * ny, dy: -240 * ny + 20 * nx)
                    var body = Physics.Body(p: p, v: v, radius: radius, mass: 1)
                    let hit = City.resolve(&body)
                    if !close(hit, 240 / 500) || !close(Physics.margin(body.p, in: r, corner: 12), -radius) {
                        missedWalls.append(p)
                        continue
                    }
                    precondition(close(body.v.dx * nx + body.v.dy * ny, 240 * 0.71))
                    precondition(close(-body.v.dx * ny + body.v.dy * nx, 20))
                    precondition(City.resolve(&body) == 0)
                }
            }
        }
        if !missedWalls.isEmpty || !missedClearance.isEmpty {
            print("Missed walls: \(missedWalls.count), examples: \(missedWalls.prefix(3))")
            print("Wrong clearance: \(missedClearance.count), examples: \(missedClearance.prefix(3))")
            exit(1)
        }
        print("City checks passed: \(City.blocks.count) blocks, wall response, clearance, spawn and flicks")
    }

    static func checkSpawn() {
        precondition(!City.free(.zero) && !City.free(CGPoint(x: -1, y: City.span)))
        precondition(City.free(City.center) && clear(City.center))
        // Radius zero fixes the sampled point independently of the random angle.
        let street = CGPoint(x: City.tile / 2, y: City.tile / 2)
        precondition(City.spawn(near: street, distance: 0) == street)
        let r = City.blocks[0].rect
        precondition(City.spawn(near: CGPoint(x: r.midX, y: r.midY), distance: 0) == City.center)
    }

    static func checkFlicks() {
        precondition(Flick(0.43) == .hop && Flick(0.44) == .dash)
        precondition(Flick(0.73) == .dash && Flick(0.74) == .boost)
        var previous: CGFloat = 0
        for mode in [Flick.hop, .dash, .boost] {
            let v = mode.velocity(CGVector(dx: 0.6, dy: -0.8))
            let speed = hypot(v.dx, v.dy)
            precondition(mode.velocity(.zero) == .zero && speed > previous)
            precondition(close(v.dx / speed, 0.6) && close(v.dy / speed, -0.8))
            precondition(close(mode.velocity(CGVector(dx: 2, dy: 0)).dx, speed))
            previous = speed
        }
        let r = City.blocks[0].rect
        let start = CGPoint(x: r.maxX + 48, y: r.midY)
        let velocity = Flick.boost.velocity(CGVector(dx: -1, dy: 0))
        var body = Physics.Body(p: start, v: velocity, radius: radius, mass: 1)
        var hits = 0
        for _ in 0..<20 {
            Physics.advance(&body, acceleration: .zero, dt: 1 / 120)
            if City.resolve(&body) > 0 { hits += 1 }
            precondition(body.p.x >= r.maxX + radius)
        }
        precondition(hits == 1 && body.v.dx > 0)
    }
}
