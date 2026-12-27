import SpriteKit
import UIKit

enum QuarryArt {
    /// Mirrored 32×32 armored badger. The visor changes color during wind-up.
    static func king(_ frame:Int,pattern:Titan.Pattern = .straight) -> UIImage {
        var p = Pixels(32,32)
        let rows = [
            ".............ggg","....g.......gwwg","...gwg.....gwwgg","...gwwg....gpppg",
            "...ggggg..pppppp","..pppppppppppppp","..prrppppggggggg",".ppprpppgwwwwggg",
            ".pddrpppgggggggg",".pddrpppppgggppp","..pppppvvvvvvvvv","..pppvdddddddddd",
            ".pppvddddddddddd",".pppvddwwddddddd",".prrvddwweeedddd","prrrvdddeeeeeedd",
            "prrpvddddeeeeedd","ppppvddddddddddd","ppppvddggddddddd","pppppvdggdvvvvvv",
            "pvvpppvvvvwggggg","pddvpppvvvgggggd","pddvpplpppgggggg","pppppplllppggggg",
            ".ppppppllvpppppp",".pggggppvvllllll",".pggggpppvpppppp",".pppppppvvpppppp",
            "..pppppppppdpppp","...vvvvvvvvddddd","...pggggppp.....","...pppppppp....."
        ]
        let colors:[Character:UInt32] = ["g":0xffb429,"w":0xffffcc,"p":pattern.color,"r":0xff3a7f,"v":0x282054,"d":0x0c102c,"l":0x19dbff,"e":frame == 1 ? 0xff184c:frame == 2 ? 0xffd830:0x27fffc]
        for (y,row) in rows.enumerated() {
            for (x,ch) in row.prefix(16).enumerated() {
                if let color = colors[ch] { p[x,y] = color;p[31-x,y] = color }
            }
        }
        p.outlined(Art.ink,1)
        return p.image()
    }
    static func ring(radius:CGFloat,tint:UInt32) -> SKShapeNode {
        let ring = SKShapeNode(circleOfRadius:radius)
        ring.strokeColor = UIColor(rgb:tint);ring.fillColor = UIColor(rgb:tint).withAlphaComponent(0.09)
        ring.zPosition = -1;ring.lineWidth = 3;ring.glowWidth = 4
        return ring
    }
}

final class QuestMarker {
    let ring:SKShapeNode
    let aim = SKShapeNode(rect:CGRect(x:0,y:-7,width:393,height:14))
    let textures:[SKTexture]
    let bars:[SKSpriteNode]
    init(_ m:Mission,scene:SKScene,opponent:Critter) {
        ring = QuarryArt.ring(radius:m.giant ? 65 : m.quarry ? 42:73,tint:m.quarry ? 0xffdb38:0xd871ff)
        ring.position = m.site;ring.zPosition = 3
        textures = m.giant ? (0...2).map { frame in
            let texture = SKTexture(image:QuarryArt.king(frame,pattern:m.pattern));texture.filteringMode = .nearest;return texture
        } : []
        bars = m.quarry ? (0..<m.goal).map { i in
            let node = SKSpriteNode(color:UIColor(rgb:0xff3367),size:CGSize(width:12,height:6))
            node.position = CGPoint(x:(CGFloat(i)-CGFloat(m.goal-1)*0.5)*15,y:m.giant ? 74:52);node.zPosition = 66
            opponent.root.addChild(node)
            return node
        } : []
        if m.quarry {
            ring.position = .zero;ring.zPosition = -1;opponent.root.addChild(ring)
        } else if m.excavation {
            scene.addChild(ring)
            let beacon = SKSpriteNode.pixel(BeastArt.item(3),width:34)
            beacon.position.y = 55;ring.addChild(beacon)
        }
        if m.giant {
            aim.fillColor = UIColor(rgb:0xff2855).withAlphaComponent(0.44)
            aim.strokeColor = UIColor(rgb:0xff386e);aim.lineWidth = 1.5;aim.zPosition = 4
            for x in stride(from:75,through:370,by:52) {
                let path = CGMutablePath();path.addLines(between:[.init(x:-7,y:8),.zero,.init(x:-7,y:-8)])
                let arrow = SKShapeNode(path:path)
                arrow.lineWidth = 3;arrow.strokeColor = .white;arrow.position.x = CGFloat(x)
                aim.addChild(arrow)
            }
            aim.isHidden = true;scene.addChild(aim)
        }
    }
    func draw(_ opponent:Critter,titan:Titan,count:Int,complete:Bool) {
        ring.isHidden = complete
        for (i,node) in bars.enumerated() { node.isHidden = i<count }
        guard !textures.isEmpty else { return }
        let charging = titan.phase == .telegraph || titan.phase == .charge
        opponent.face.texture = textures[charging ? 1 : titan.phase == .stunned ? 2:0]
        aim.position = opponent.body.p;aim.zRotation = atan2(titan.aim.dy,titan.aim.dx)
        aim.isHidden = complete || titan.phase != .telegraph
        ring.strokeColor = UIColor(rgb:charging ? 0xff386e:0xffd834)
    }
}
