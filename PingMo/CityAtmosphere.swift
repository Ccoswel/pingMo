import SpriteKit
import UIKit

/// Pixel art is shared by all blocks. Only facades near the camera have animated nodes.
final class CityAtmosphere {
    private weak var scene: SKScene?
    private weak var lens: SKCameraNode?
    private let street = SKNode()
    private let air = SKNode()
    private let drizzle = SKNode()
    private let sunset = SKSpriteNode(texture: CityAtmosphere.warm)
    private let cloud = SKSpriteNode(texture: CityAtmosphere.cool)
    private let shade = SKSpriteNode(texture: CityAtmosphere.iris)
    private var flyers: [SKSpriteNode] = []
    private var window = CGRect.null
    private var last: Double?
    private var power: CGFloat = 1
    private var pools: [Pool] = []

    private final class Pool {
        let puddle = SKSpriteNode()
        let hologram = SKSpriteNode()
        var building = 0
        var isSign = false
        var phase = -1
        init(_ group: SKNode) {
            for node in [puddle, hologram] {
                node.blendMode = .add
                group.addChild(node)
            }
        }
    }

    init(scene: SKScene, lens: SKCameraNode) {
        self.scene = scene
        self.lens = lens
        street.zPosition = -61
        scene.addChild(street)
        air.zPosition = -50
        lens.addChild(air)
        for layer in [sunset, cloud] {
            layer.blendMode = .add
            layer.alpha = 0
            air.addChild(layer)
        }
        // Camera-space rain has a single shared texture and a single moving parent.
        air.addChild(drizzle)
        for j in -1...2 {
            for i in -1...1 {
                let tile = SKSpriteNode(texture: Self.rain)
                tile.size = CGSize(width: 396, height: 396)
                tile.position = CGPoint(x: i * 396, y: j * 396)
                tile.blendMode = .add
                drizzle.addChild(tile)
            }
        }
        drizzle.alpha = 0
        shade.zPosition = -43
        shade.size = CGSize(width: 2048, height: 2048)
        shade.alpha = 0
        scene.addChild(shade)
        for i in 0..<2 {
            let car = SKSpriteNode(texture: Self.taxis[i])
            car.size = CGSize(width: 84, height: 28)
            car.xScale = i == 0 ? 1 : -1
            car.isHidden = true
            car.zPosition = 2
            air.addChild(car)
            flyers.append(car)
        }
    }

    deinit {
        street.removeFromParent()
        air.removeFromParent()
        shade.removeFromParent()
    }

    /// Reassign pooled nodes at most once per 140 points of travel.
    private func refresh(_ focus: CGPoint, view: CGSize) {
        guard !window.contains(focus) else { return }
        window = CGRect(x: focus.x - 140, y: focus.y - 140, width: 280, height: 280)
        let visible = window.insetBy(dx: -(view.width * 0.75 + 95), dy: -(view.height * 0.75 + 160))
        var count = 0
        for (i, block) in City.blocks.enumerated() where visible.contains(CGPoint(x: block.rect.midX, y: block.rect.midY)) {
            if count == pools.count { pools.append(Pool(street)) }
            let pool = pools[count]
            count += 1
            pool.building = i
            pool.phase = -1
            let r = block.rect
            pool.puddle.isHidden = false
            pool.puddle.position = CGPoint(x: r.midX, y: r.minY - 29)
            pool.puddle.size = CGSize(width: r.width * 0.94, height: 60)
            // Two diagonal rooftops project district signs. The street below stays clear.
            pool.hologram.isHidden = false
            pool.isSign = i % 4 == 0 || i % 4 == 3
            pool.hologram.size = CGSize(width: 76, height: pool.isSign ? 52 : 36)
            pool.hologram.position = CGPoint(x: r.midX, y: r.maxY + (pool.isSign ? 18 : 9))
        }
        for pool in pools.dropFirst(count) {
            pool.puddle.isHidden = true
            pool.hologram.isHidden = true
        }
    }

    func update(time: Double, sky: Int, blackout: Bool, focus: CGPoint, reduce: Bool) {
        guard let scene, let lens else { return }
        let view = scene.size
        if sunset.size != view {
            sunset.size = view
            cloud.size = view
            window = .null
        }
        refresh(focus, view: view)
        let dt = min(0.1, max(0, time - (last ?? time)))
        let fade: CGFloat = last == nil ? 1 : 1 - exp(-dt * 3.6)
        last = time
        power += ((blackout ? 0 : 1) - power) * min(1, fade * 2)
        shade.position = focus
        shade.alpha = 1 - power
        sunset.alpha += ((sky == 2 ? 0.29 : 0) - sunset.alpha) * fade
        cloud.alpha += ((sky == 1 ? 0.18 : 0) - cloud.alpha) * fade
        drizzle.alpha += ((sky == 1 ? (reduce ? 0.08 : 0.36) : 0) - drizzle.alpha) * fade
        let t = reduce ? 0 : time
        if drizzle.alpha > 0.005 {
            // The car and rainfall scroll more slowly than the buildings below.
            let dx = (t * 118 + lens.position.x * 0.24).truncatingRemainder(dividingBy: 396)
            let dy = (t * 590 + lens.position.y * 0.24).truncatingRemainder(dividingBy: 396)
            drizzle.position = CGPoint(x: 198 - dx.rounded(), y: -dy.rounded())
        }
        let phase = Int(t * 6)
        let wet: CGFloat = (0.12 + cloud.alpha * 1.42) * power
        for pool in pools where !pool.puddle.isHidden {
            let i = pool.building
            let frame = (phase + i) & 3
            if pool.phase != frame {
                pool.phase = frame
                let b = City.blocks[i]
                let lamp = (b.kind + b.theme % 2) % 4
                pool.puddle.texture = Self.reflections[lamp][frame]
                pool.hologram.texture = (pool.isSign ? Self.signs : Self.roofs)[b.theme][frame]
            }
            pool.puddle.alpha = wet
            let pulse = sin(t * 2.8 + Double(i))
            pool.hologram.alpha = (0.80 + pulse * 0.08) * power
        }
        for (i, car) in flyers.enumerated() {
            let u = (time + Double(i) * 5.3 + 0.42).truncatingRemainder(dividingBy: 11.6)
            car.isHidden = reduce || u > 2.96
            guard !car.isHidden else { continue }
            let x = (u / 2.96 - 0.5) * (view.width + 126)
            let side: CGFloat = i == 0 ? 1 : -1
            let y = 0.25 * view.height + 8 * sin(u * 2.2) + 0.072 * x
            car.position = CGPoint(x: (x * side).rounded(), y: (y * side).rounded())
            car.alpha = 0.41 + 0.40 * power
        }
    }

    private static func texture(_ p: Pixels) -> SKTexture {
        let result = SKTexture(image: p.image())
        result.filteringMode = .nearest
        return result
    }

    // Camera washes are deliberately behind the character layer and combat indicators.
    private static let warm = wash(0xff7b44, 0x48105e)
    private static let cool = wash(0x257ac5, 0x141e65)
    private static func wash(_ a: UInt32, _ b: UInt32) -> SKTexture {
        var p = Pixels(24, 64)
        for y in 0..<64 { for x in 0..<24 {
            p[x,y] = Art.mix(a, b, Double(y + x) / 70)
        }}
        return texture(p)
    }

    private static let iris: SKTexture = {
        var p = Pixels(256, 256)
        for y in 0..<256 { for x in 0..<256 {
            let distance = hypot(Double(x) - 127.5, Double(y) - 127.5)
            let u = min(1, max(0, (distance - 9) / 23))
            let alpha = UInt32(26 + 157 * u * u * (3 - 2 * u))
            // Pixels stores premultiplied BGRA.
            p.data[y * 256 + x] = (alpha << 24) | 0x020514
        }}
        return texture(p)
    }()

    private static let rain: SKTexture = {
        var p = Pixels(264, 264)
        var seed = 11
        func pick(_ n: Int) -> Int {
            seed = (seed * 16807) % 2147483647
            return seed % n
        }
        for _ in 0..<42 {
            let x = pick(264), y = pick(264), length = 5 + pick(14)
            for i in 0..<length {
                let color = Art.mix(0x153468, 0x9fe3ff, Double(i) / Double(length))
                p[(x + 264 - i/5) % 264, (y + i) % 264] = color
            }
        }
        return texture(p)
    }()

    private static let reflections: [[SKTexture]] = [UInt32(0x37f7ff), 0xfc48bf, 0x86ffe4, 0xfed85c].map { neon in
        (0..<4).map { step in
            var p = Pixels(64, 32)
            for row in 0..<30 {
                let color = Art.mix(neon, 0x060629, Double(row) / 30)
                let shift = Int(sin(Double(row * 3 + step * 2)) * 2)
                for i in 0..<8 {
                    let hash = (row * 73 + i * 29 + step * 7) % 43
                    if hash > 35 - row / 2 { continue }
                    let x = 4 + i * 7 + hash % 3 + shift
                    p.box(x, row, 2 + hash % 5, 1, Art.mix(color, 0x19133d, Double(hash % 8) * 0.097))
                }
            }
            for j in 0..<2 {
                let x = 17 + 31 * j, y = 13 + 8 * j
                let size = (step + j * 2) % 4
                p.box(x - size, y - 1, 2 * size + 1, 1, 0x76c6fa)
                if size > 0 {
                    p.box(x - size - 2, y, 2, 1, 0x5c98d7)
                    p.box(x + size + 1, y, 2, 1, 0x5c98d7)
                }
            }
            return texture(p)
        }
    }

    private static let taxis: [SKTexture] = [UInt32(0xf555a8), 0x1ccfdd].map { body in
        var p = Pixels(42, 14)
        let deep = Art.mix(body, 0x100d4c, 0.68)
        p.box(0, 8, 19, 1, deep)
        p.box(6, 10, 16, 1, body)
        p.box(11, 5, 9, 1, 0xa9efff)
        p.stamp(14, 0, [
            "..........####..............",
            ".........#yyyy#.............",
            ".......##########...........",
            "......#bb#cwwwccb##.........",
            "..##.#bbb#cddbccdbb#........",
            ".#bb####################....",
            "..#bbbbbbbbbbbbbbbbbbbbb##..",
            ".#rwwwbwyybbbbbbbbbbwwwww#..",
            "##rbbbbbyybbbbbbbbbbbbyyy#..",
            "#ddddddddddddddddddddddd#...",
            ".#######################....",
            "...#cccc#.......#cccc#......",
            "....#ww#.........#ww#.......",
            "............................"
        ], ["#": 0x0e1231, "y": 0xffcf46, "b": body, "d": deep, "r": 0xff285e,
            "w": 0xe5fdff, "c": 0x4be2ff])
        return texture(p)
    }

    // The other two roofs carry small, animated pieces of street infrastructure.
    private static let roofs: [[SKTexture]] = (0..<7).map { district in
        (0..<4).map { f in
            var p = Pixels(38, 18)
            switch district {
            case 0:
                for x in [5, 18, 31] {
                    let shift = [0, 1, 0, -1][(x+f)%4]
                    p.box(x, 4, 1, 10, 0x99453a)
                    p.oval(x+shift, 7, 3, 4, 0xff3852)
                    p.box(x+shift-1, 5, 2, 5, 0xffcd74)
                }
            case 1:
                for j in 0..<3 {
                    for i in 0..<9 {
                        let shift = Int(1.8 * sin(1.6 * Double(f) + Double(i) * 0.72))
                        p.box(7 + j*11 + shift, 13-i, 2, 1, Art.mix(0xff39b0, 0x25173a, Double(i)/9))
                    }
                }
            case 2:
                for i in 0..<8 {
                    let y = (f * 3 + i * 5) % 12
                    p.box(i*4+4, y, 2, 4, 0x164591)
                    p.box(i*4+4, y+4, 2, 1, 0x70fcff)
                }
            case 3:
                for j in 0..<2 {
                    let x = 7+j*22
                    p.box(x, 4, 1, 11, 0x7c548b)
                    p.box(x-1, 2, 3, 3, f == j ? 0xff6a8d : 0x953670)
                    p.box(x-3, 11, 7, 1, 0xaa78e4)
                }
            case 4:
                for x in [9, 27] {
                    for j in 0..<4 {
                        let a = Double(j)*1.571 + Double(f)*0.393
                        for r in 0...6 {
                            p.box(x+Int(Double(r)*cos(a)), 8+Int(Double(r)*sin(a)), 2, 2, 0xe79345)
                        }
                    }
                    p.oval(x, 8, 2, 2, 0xffcf54)
                }
            case 5:
                for i in 0..<8 {
                    let x = (i*11 + f*2) % 35, y = (i*7 + f*3) % 15
                    p.box(x, y, 3, 1, 0xff90ab)
                    p.box(x+1, y+1, 2, 1, 0xff49ac)
                }
            default:
                for x in [4, 33] { p.box(x-1, 7, 3, 9, 0xff615d) }
                for i in 0..<30 {
                    let y = Int(1.9 * sin(Double(i+f*3) * 0.8))
                    p.box(4+i, 7+y, 1, 2, (i+f)%5 == 0 ? 0xff9889 : 0xffdc99)
                }
            }
            return texture(p)
        }
    }

    private static let signs: [[SKTexture]] = (0..<7).map { district in
        (0..<4).map { sign(district, $0) }
    }

    /// A roof-mounted projector with seven four-frame neon loops.
    private static func sign(_ district: Int, _ f: Int) -> SKTexture {
        let ink: [UInt32] = [0x36f9ff, 0xff3fa3, 0x538fff, 0xb896ff, 0xffac39, 0xff6598, 0xff534c]
        let neon = ink[district]
        let muted = Art.mix(neon, 0x050924, 0.60)
        let white: UInt32 = 0xccffff
        var p = Pixels(38, 26)
        for i in 0...6 {
            let width = 4 + 2 * i
            p.box(19 - width, 23 - i, width * 2, 1, Art.mix(muted, 0x06122e, Double(i)/7))
        }
        p.box(12, 24, 14, 1, neon)
        p.box(16, 24, 6, 1, white)
        // Open brackets and a rolling scan line read as projected light.
        for x in [2, 31] {
            p.box(x, 1, 5, 1, neon)
            p.box(x, 18, 5, 1, neon)
            let side = x == 2 ? 2 : 35
            p.box(side, 2, 1, 4, neon)
            p.box(side, 14, 1, 4, neon)
        }
        p.box(4, 3 + f * 4, 30, 1, muted)
        switch district {
        case 0: // A steaming noodle bowl.
            for i in 0..<3 {
                for j in 0..<5 {
                    let wave = [0, 1, 0, -1][(f + i + j) % 4]
                    p.box(13 + 5 * i + wave, 3 + j, 2, 1, white)
                }
            }
            p.box(9, 9, 20, 2, 0xff78af)
            for i in 0..<4 { p.box(11+i, 11+i, 16-2*i, 1, neon) }
            p.box(15, 16, 8, 1, neon)
        case 1: // Blinking contraband market mask.
            p.stamp(7, 3, [
                "##........##", "###......###", ".##########.",
                ".##..##..##.", ".###.##.###.", "..##....##..", "....####...."
            ], ["#": neon], scale: 2)
            p.box(13, 10, 4, f == 3 ? 1 : 3, white)
            p.box(21, 10, 4, f == 3 ? 1 : 3, white)
        case 2: // Live data columns.
            for i in 0..<6 {
                let height = 2 + (i * 3 + f * 2) % 6
                for k in 0..<height {
                    p.box(8 + i * 4, 16 - k * 2, 3, 1, k == height - 1 ? white : neon)
                }
            }
        case 3: // Rooftop windsock.
            p.box(10, 4, 2, 13, white)
            p.box(7, 16, 8, 1, neon)
            for i in 0..<18 {
                let wave = Int((1 + Double(i) / 11) * sin(Double(i) / 3 + Double(f) * 1.57))
                p.box(12 + i, 5 + wave + i / 7, 1, 7 - i / 5, i / 4 % 2 == 0 ? neon : white)
            }
        case 4: // Three running conveyor chevrons.
            for i in 0..<3 {
                for j in -5...5 {
                    p.box(7 + i * 8 + 5 - abs(j), 10 + j, 3, 1,
                          f == i ? white : ((i+1)%3 == f ? muted : neon))
                }
            }
        case 5: // Cherry petals and a luminous blossom.
            for i in 0..<5 {
                let a = Double(i) * 1.257 + 0.1 * Double(f)
                p.oval(19 + Int(5 * sin(a)), 10 - Int(5 * cos(a)), 3, 3, neon)
            }
            p.oval(19, 10, 2, 2, 0xffeb83)
            p.box(7+f, 4+f*3, 2, 2, white)
            p.box(29-f, 15-f*3, 2, 1, white)
        default: // A bolt inside two charged brackets.
            p.stamp(14, 3, [
                "..###.", ".###..", "###...", "######", "...##.", "..##..", ".##..."
            ], ["#": f == 2 ? white : 0xffcf45], scale: 2)
            for j in 0...f {
                p.box(8, 14-j*3, 3, 2, neon)
                p.box(28, 14-j*3, 3, 2, neon)
            }
        }
        return texture(p)
    }
}
