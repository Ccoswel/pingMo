import SpriteKit
import UIKit

/// All motion is sampled from the shared match clock. Replays, late network
/// packets and reduced motion can use the same nodes without restarting actions.
final class StreetArt {
    private let root = SKNode()
    private var crates: [SKSpriteNode] = []
    private var broken = Set<Int>()
    private var gates: [SKSpriteNode] = []
    private var fields: [(tile: Int, kind: Int, sprite: SKSpriteNode)] = []
    private var treasureZone: SKSpriteNode?
    private var jewel: SKSpriteNode?
    private var storm: SKSpriteNode?

    init(scene: SKScene, loot: Bool, survival: Bool) {
        scene.addChild(root)
        if loot {
            for p in Streets.exits {
                let pad = place(Self.evac, at: p, z: 1.2)
                pad.alpha = 0.93
                let sign = place(Self.door, at: p, z: 3.2)
                gates.append(sign)
            }
            for p in Streets.crates {
                crates.append(place(Self.supply, at: p, z: 6.4))
            }
            treasureZone = place(Self.bonus, at: .zero, z: 2.2)
            treasureZone?.isHidden = true
            jewel = place(Self.gem, at: .zero, z: 5.6)
            jewel?.isHidden = true
        }
        if survival {
            let ring = place(Self.stormRings[2], at: City.center, z: 12)
            ring.isHidden = true
            storm = ring
        }
        for tile in 0..<(City.side * City.side) {
            let p = Streets.center(tile)
            let kind = City.district(p)
            let sprite: SKSpriteNode
            switch kind {
            case 2:
                sprite = place(Self.jamming[0], at: p, z: 4.1)
                sprite.setScale(2)
                sprite.blendMode = .add
            case 4:
                let belt = place(Self.belt, at: p, z: 0.2)
                sprite = place(Self.arrows[0], at: p, z: 0.3)
                if tile % 2 != 0 { sprite.xScale = -1; belt.xScale = -1 }
            case 6:
                sprite = place(Self.shock, at: p, z: 8.5)
            default:
                continue
            }
            sprite.isHidden = true
            fields.append((tile, kind, sprite))
        }
    }

    deinit { root.removeFromParent() }

    private func place(_ texture: SKTexture, at point: CGPoint, z: CGFloat) -> SKSpriteNode {
        let sprite = SKSpriteNode(texture: texture)
        sprite.size = CGSize(width: texture.size().width * 2, height: texture.size().height * 2)
        sprite.position = point
        sprite.zPosition = z
        root.addChild(sprite)
        return sprite
    }

    func update(time: Double, focus: CGPoint, treasure: CGPoint?, broken: Set<Int>, reduce: Bool) {
        let t = max(0, time)
        let bob = reduce ? 0.0 : sin(t * 3.4)
        if !crates.isEmpty && self.broken != broken {
            for i in self.broken.symmetricDifference(broken) where crates.indices.contains(i) {
                let spent = broken.contains(i)
                crates[i].texture = spent ? Self.scraps : Self.supply
                crates[i].alpha = spent ? 0.56 : 1
                crates[i].zPosition = spent ? 0.8 : 6.4
            }
            self.broken = broken
        }
        for (i, sign) in gates.enumerated() {
            sign.position.y = Streets.exits[i].y + 2 + (bob * 3).rounded()
            sign.alpha = 0.91 + 0.09 * bob
        }
        treasureZone?.isHidden = treasure == nil
        jewel?.isHidden = treasure == nil
        if let p = treasure {
            treasureZone?.position = p
            treasureZone?.alpha = 0.88 + 0.10 * bob
            jewel?.position = CGPoint(x: p.x, y: p.y + 122 + (5 * bob).rounded())
        }

        let step = reduce ? 0 : Int(t * 16) % Self.arrows.count
        for (tile, kind, sprite) in fields {
            let p = sprite.position
            if abs(p.x - focus.x) > 1000 || abs(p.y - focus.y) > 1400 {
                sprite.isHidden = true
                continue
            }
            let phase = Streets.pulse(t, tile)
            switch kind {
            case 2:
                sprite.isHidden = phase < 7.4
                if !sprite.isHidden {
                    let index = reduce ? 0 : Int(phase * 6) % Self.jamming.count
                    sprite.texture = Self.jamming[index]
                    sprite.alpha = reduce ? 0.54 : 0.58 + 0.07 * sin(phase * 9)
                }
            case 4:
                sprite.isHidden = false
                if sprite.texture !== Self.arrows[step] { sprite.texture = Self.arrows[step] }
            default:
                // Converging hazard brackets give 1.65 seconds of advance notice.
                sprite.isHidden = phase > 1.2 && phase < 7.35
                guard !sprite.isHidden else { continue }
                if phase <= 1.2 {
                    sprite.texture = Self.shock
                    sprite.setScale((40 + phase * 245) / 220)
                    sprite.alpha = 0.96
                } else {
                    sprite.texture = Self.warning
                    sprite.setScale(reduce ? 0.4 : 0.21 + (9 - phase) * 0.24)
                    sprite.alpha = reduce ? 0.9 : 0.62 + 0.35 * (phase - 7.35) / 1.65
                }
            }
        }

        if let storm {
            let r = Streets.radius(t)
            // Draw just the rim. Avoid allocating or tessellating a map-sized
            // circle every frame, even when the whole city is still safe.
            storm.isHidden = abs(focus.distance(City.center) - r) > 1500
            if !storm.isHidden {
                let level = r > 1050 ? 2 : r > 290 ? 1 : 0
                let texture = Self.stormRings[level]
                let diameter = r * texture.size().width / CGFloat(Self.stormRadii[level])
                storm.texture = texture
                storm.size = CGSize(width: diameter, height: diameter)
            }
        }
    }

    private static let ink: UInt32 = 0x0b0e26
    private static func texture(_ p: Pixels) -> SKTexture {
        let result = SKTexture(image: p.image())
        result.filteringMode = .nearest
        return result
    }

    /// Rasterise only the occupied annulus, including pixel-scale light strips
    /// on both sides of the physical boundary. Angles are in turns.
    private static func ring(_ r: Int, inner: Int, outer: Int,
                             shade: (Double, Double) -> UInt32?) -> Pixels {
        let edge = r + outer
        var p = Pixels(2 * edge + 1, 2 * edge + 1)
        for y in -edge...edge {
            let first = Int(sqrt(Double(max(0, (r-inner)*(r-inner) - y*y))))
            let last = Int(sqrt(Double(max(0, edge*edge - y*y))))
            for x in first...last {
                let offset = sqrt(Double(x*x + y*y)) - Double(r)
                let angle = atan2(Double(y), Double(x)) / (2 * Double.pi)
                if let c = shade(offset, angle + 1) { p[edge+x,edge+y] = c }
                if x > 0, let c = shade(offset, 0.5-angle) { p[edge-x,edge+y] = c }
            }
        }
        return p
    }

    private static let evac: SKTexture = {
        var p = ring(43, inner: 12, outer: 5) { d, turn in
            let dash = Int(turn * 64) % 8
            if abs(d) < 0.84 { return 0xcbffdf }
            if abs(d) < 2.2 { return 0x27fc88 }
            if abs(d) < 3.3 { return 0x0b8055 }
            if d < -3.3 && d > -6.4 && dash != 0 { return dash == 1 ? 0xb7ff59 : 0x1db36c }
            if d > 4 && dash == 0 { return 0x75ff91 }
            return nil
        }
        // A translucent checkerboard leaves the original road and belt visible.
        for y in -36...36 { for x in -36...36 where x*x+y*y < 36*36 {
            if (x-y+80) % 6 < 2 { p[x+48,y+48] = 0x124438 }
        }}
        for side in [-1,1] {
            for k in -4...4 {
                let u = 48 + side * (27 + abs(k))
                p.box(u-1,48+k,3,1,0x58ff9c)
                p.box(48+k,u-1,1,3,0x58ff9c)
            }
        }
        return texture(p)
    }()

    private static let door: SKTexture = {
        var p = Pixels(39, 39)
        p.stamp(7, 5, [
            "ggggggggg....","g.......g....","g.......g....","g.......g.w..",
            "g.......g.ww.","g..wwwwwwwwww","g..wwwwwwwwww","g.......g.ww.",
            "g.......g.w..","g.......g....","ggggggggg...."
        ], ["g":0x66ff94,"w":0xf0ffd0], scale:2)
        p.stamp(10,29,["####.#..#.###.#####","#....#..#..#....#..","###...##...#....#..",
                       "#....#..#..#....#..","####.#..#.###...#.."],["#":0xc2ffc6])
        p.outlined(ink, 1)
        return texture(p)
    }()

    private static let supply: SKTexture = {
        var p = Pixels(28,28)
        p.oval(14,24,13,3,0x08091d)
        p.box(2,6,24,19,ink); p.box(4,3,20,21,ink)
        p.box(4,6,20,17,0x8e342c); p.box(5,7,18,14,0xe86827)
        p.box(4,5,20,4,0xffd568); p.box(6,4,16,1,0xfff4bc)
        p.box(3,11,22,3,ink); p.box(5,9,18,1,0xff9538)
        for x in [5,20] {
            p.box(x,4,3,19,0x2b2047); p.box(x,6,2,4,0x8776a4)
            p.box(x,15,2,6,0x655777)
            p[x,6] = 0xceebff; p[x,19] = 0xffb652
        }
        p.box(9,10,10,8,ink); p.box(10,11,8,6,0x33546e)
        p.stamp(11,11,["..##..",".####.","##ww##","##ww##",".####.","..##.."],["#":0x26faff,"w":0xf0fff1])
        p.box(10,20,8,1,0xffbc3d)
        p.box(3,22,5,2,0xffbe51); p.box(20,22,5,2,0xffbe51)
        return texture(p)
    }()

    private static let scraps: SKTexture = {
        var p = Pixels(28,28)
        for i in 0..<13 {
            p.box(2+(i*5)%22,4+(i*9)%20,i%3+1,i%2+1,i%3 == 0 ? 0xf3822c : 0x817899)
        }
        return texture(p)
    }()

    private static let bonus: SKTexture = {
        var p = ring(85, inner: 8, outer: 5) { d, turn in
            let index = Int(turn * 96) % 12
            if abs(d) < 1.2 { return index % 4 == 0 ? 0xb649e7 : 0xf4aaff }
            if abs(d) < 2.2 && index < 6 { return 0x8733ca }
            if d < -4 && d > -6 && index % 3 != 0 { return 0xffb53f }
            return nil
        }
        for i in 0..<12 {
            let a = Double(i) * Double.pi / 6
            let x = 90 + Int(cos(a)*85), y = 90 + Int(sin(a)*85)
            p.stamp(x-4,y-4,["....g....","...ggg...","...gwg...",".gggwggg.","ggwwwwwgg",
                             ".gggwggg.","...gwg...","...ggg...","....g...."],["g":0xcf70ff,"w":0xfffaff])
        }
        return texture(p)
    }()

    private static let gem: SKTexture = {
        var p = Pixels(35,30)
        p.stamp(5,3,["..wwwwwww..",".wyywwyyyw.","wyywyywyyyw","wwwwwwwwwww",
                     ".oyywyywyo.","..oywyywo..","...oywyo...","....owo....",".....o....."],
                ["w":0xffffdb,"y":0xffdb34,"o":0xff8039],scale:2)
        for (x,y) in [(3,7),(28,17),(6,21)] {
            p.stamp(x,y,["..#..","..#..","#####","..#..","..#.."],["#":0xed9bff])
        }
        p.outlined(ink,1)
        return texture(p)
    }()

    private static let belt: SKTexture = {
        var p = Pixels(320,54)
        p.box(0,0,320,54,ink)
        for i in 0..<32 {
            let x = i*10
            p.box(x+1,6,9,42,0x292743)
            p.box(x+2,6,1,42,0x484569)
            p.box(x+4,10,3,1,0x16152b); p.box(x+4,43,3,1,0x16152b)
            for y in [1,49] {
                for k in 0..<4 { p.box(x+k,y+k,5,1,0xfabd37) }
            }
        }
        return texture(p)
    }()

    private static let arrows: [SKTexture] = (0..<10).map { frame in
        var p = Pixels(320,20)
        for x in stride(from:-40+frame*4,to:320,by:40) {
            for row in -8...8 {
                for offset in [0,8] {
                    let u = x+offset+9-abs(row)
                    p.box(u,10+row,5,1,0x8e4930)
                    p.box(u,9+row,4,1,offset == 0 ? 0xf69a34 : 0xffe471)
                }
            }
        }
        return texture(p)
    }

    private static let jamming: [SKTexture] = (0..<3).map { frame in
        var p = Pixels(160,160)
        for i in 0..<74 {
            let x = (i*71+frame*47)%160, y = (i*43+frame*23)%160
            let color: UInt32 = i % 3 == 0 ? 0xcf52ff : 0x54aaff
            p.box(x,y,2+i%13,1,color)
            p.box(x+1,y+2,2,1,0x4473a5)
        }
        for y in stride(from: 0, to: 160, by: 5) { p.box(0,y,160,1,0x152357) }
        for x in [29,117] {
            p.stamp(x,72,["......###",".....###.","....###..","...###...","..######.",
                          ".######..","....##...","...##....","..##.....",".##......","#........"],
                    ["#":0x89dfff])
        }
        return texture(p)
    }

    private static let shock: SKTexture = {
        texture(ring(110, inner: 16, outer: 5) { d, turn in
            if abs(d) < 1.3 { return 0xfffad1 }
            if abs(d) < 3.2 { return 0xff8045 }
            if abs(d) < 5.1 { return 0xff284e }
            if d < -6 && d > -9 && Int(turn*96) % 3 != 0 { return 0xb21143 }
            if d < -12 && d > -14 && Int(turn*48) % 4 == 0 { return 0xff7652 }
            return nil
        })
    }()

    private static let warning: SKTexture = {
        var p = ring(110, inner: 15, outer: 5) { d, turn in
            guard Int(turn * 32) % 4 < 3 else { return nil }
            if abs(d) < 4 { return 0xffb720 }
            if abs(d) < 8 { return 0xe53a26 }
            return nil
        }
        for side in [-1,1] {
            for k in -16...16 {
                let pos = 115 + side * (68 + abs(k))
                p.box(pos-5, 115+k, 10, 1, 0xffdf42)
                p.box(115+k, pos-5, 1, 10, 0xffdf42)
            }
        }
        return texture(p)
    }()

    private static let stormRadii = [74,185,384]
    private static let stormRings: [SKTexture] = stormRadii.map { r in
        texture(ring(r, inner: 5, outer: 13) { d, turn in
            if abs(d) < 0.8 { return 0xffe9e8 }
            if abs(d) < 2.7 { return 0xff1d4f }
            if abs(d) < 3.9 { return 0x991446 }
            guard d > 5, d < 10 else { return nil }
            return Int(turn * Double(r) * 0.5 + d * 0.07) % 2 == 0 ? 0xf12347 : nil
        })
    }
}
