import SpriteKit
import UIKit

extension SKSpriteNode {
    static func pixel(_ image:UIImage, width:CGFloat) -> SKSpriteNode {
        let texture = SKTexture(image:image)
        texture.filteringMode = .nearest
        return SKSpriteNode(texture:texture,size:CGSize(width:width,height:width*image.size.height/image.size.width))
    }
}

final class Critter {
    let index:Int
    var body:Physics.Body
    var hat:Int?
    let root = SKNode()
    let bounce = SKNode()
    let face:SKSpriteNode
    var cap:SKSpriteNode?
    lazy var acting = Personality(index,face:face)
    private var badgeNode:SKSpriteNode?
    private var halo:SKShapeNode?
    var trail = 0
    var isTitan = false
    private var nextTrail = 0.0
    var until:Double = 0
    var plan:Double = 0
    var target:CGPoint = .zero
    var respawn:Double = 0
    var flash:Double = 0
    var hopStart:Double = -1
    var nextImpact:Double = 0
    var nextWall:Double = 0
    var nextDig:Double = 0
    var nextDash:Double = 0
    var boostUntil:Double = 0
    var streak:UInt32 = 0x32fff1
    var width:CGFloat { face.size.width }
    var piece:Treasure?
    var drive = Drive()
    var nextBrake = 0.0, lastWave = -1.0, stopUntil = 0.0, spin:CGFloat = 0
    var lastHitter:Int?
    var lastHit = -10.0
    var cargo = 0, points = 0
    var gate = Evacuation(), storm = 0.0
    var tilt = CGVector.zero, stamp = 0.0
    var finished:Ending?
    var present:Bool { finished == nil && respawn == 0 }
    var hitCount = 0

    init(_ kind:Int, at p:CGPoint, width:CGFloat, item:Int?) {
        index = kind
        body = .init(p:p,v:.zero,radius:width*0.405,mass:Species.mass[kind])
        face = SKSpriteNode.pixel(BeastArt.image(kind),width:width)
        root.position = p
        let shadow = SKSpriteNode.pixel(Island.shadow,width:width*0.92)
        shadow.alpha = 0.32; shadow.position.y = -width*0.38
        root.addChild(shadow)
        root.addChild(bounce)
        face.zPosition = 2
        bounce.addChild(face)
        equip(item)
    }
    func equip(_ style:Int?) {
        cap?.removeFromParent()
        hat = style
        if let style {
            let node = SKSpriteNode.pixel(piece?.image ?? BeastArt.item(style),width:width*0.52)
            if let piece,piece.rarity>=4 {
                let textures = piece.frames.map { image -> SKTexture in
                    let t = SKTexture(image:image);t.filteringMode = .nearest;return t
                }
                node.run(.repeatForever(.animate(with:textures,timePerFrame:0.105)))
            }
            node.position = CGPoint(x:0,y:width * (style == 1 ? 0.52 : 0.47))
            node.zPosition = 3
            bounce.addChild(node)
            cap = node
        }
    }
    func customize(_ badge:Int?,trail:Int,reduce:Bool) {
        badgeNode?.removeFromParent();halo?.removeFromParent()
        self.trail = trail
        if let badge,Treasure.commemorative(badge) {
            let node = SKSpriteNode.pixel(BeastArt.item(badge),width:width*0.36)
            node.position = .init(x:width*0.32,y:-width*0.23);node.zPosition = 4
            bounce.addChild(node);badgeNode = node
        }
        if reduce && trail>0 {
            let node = SKShapeNode(circleOfRadius:width*0.55)
            node.strokeColor = UIColor(rgb:StyleShop.tint(trail,0,beast:index))
            node.lineWidth = 2.5;node.glowWidth = 3;node.zPosition = -0.5
            root.addChild(node);halo = node
        }
    }
    func afterimage(_ t:Double,in scene:SKScene) {
        guard t>=nextTrail, present,!body.pinned else { return }
        let v = body.v,speed = hypot(v.dx,v.dy)
        guard speed>210 else { return }
        nextTrail = t+0.047
        let color = UIColor(rgb:StyleShop.tint(trail,t,base:streak,beast:index))
        let trace = SKSpriteNode(texture:face.texture,size:face.size)
        trace.position = body.p;trace.zPosition = 9;trace.color = color
        trace.colorBlendFactor = 0.9;trace.alpha = 0.49;trace.blendMode = .add
        scene.addChild(trace)
        trace.run(.sequence([.group([.fadeOut(withDuration:0.19),.scale(to:0.69,duration:0.19)]),.removeFromParent()]))
        if speed>370 {
            let stripe = SKSpriteNode(color:color,size:.init(width:speed*0.072,height:2))
            let offset = CGFloat.random(in:-width*0.57...width*0.57)
            stripe.position = .init(x:body.p.x-v.dx*0.08+v.dy/speed*offset,y:body.p.y-v.dy*0.08-v.dx/speed*offset)
            stripe.zRotation = atan2(v.dy,v.dx);stripe.zPosition = 10;scene.addChild(stripe)
            stripe.run(.sequence([.fadeOut(withDuration:0.15),.removeFromParent()]))
        }
    }
    func animate(_ t:Double, home:Bool, digging:Bool = false, danger:Bool = false,reduce:Bool = false) {
        let speed = hypot(body.v.dx,body.v.dy)
        let bob = home || speed<40 ? Species.rhythm[index] : Species.rhythm[index]+6
        let wave = sin(t*bob+Double(index)*4)
        let bonk = t < until
        if !isTitan {
            acting.update(t,velocity:body.v,home:home,digging:digging,impact:bonk,dashing:t<boostUntil,danger:danger,reduce:reduce)
        }
        if reduce {
            root.position = body.p;root.zPosition = 20 - body.p.y*0.001
            bounce.position = .zero;bounce.zRotation = 0;bounce.setScale(1)
            return
        }
        let recoil = max(0,1-(t-until)*8)
        let squish = bonk ? 0.16 : -CGFloat(wave)*0.023-0.082*min(1,recoil)
        bounce.xScale = 1+squish; bounce.yScale = 1-squish
        bounce.position.y = max(0,CGFloat(wave))*(home ? width*0.067 : 3)
        if t-hopStart < 0.24 && t>=hopStart {
            bounce.position.y += 13*sin((t-hopStart)/0.24 * .pi)
        }
        bounce.zRotation = digging ? 0.10*sin(t*32) : home ? wave*0.026 : -body.v.dx/2400
        if !home {
            if t < until+0.22 { bounce.zRotation += spin*sin((t-until+0.15)*15)*max(0,min(1,1-(t-until)*4)) }
            if t<stopUntil { return }
        }
        if index == 1 && speed<42 { bounce.position.y += 5*pow(max(wave,0),4) }
        if index == 3 && speed<42 { bounce.zRotation += 0.08*wave }
        if index == 5 { bounce.yScale = 1+(bounce.yScale-1)*0.58 }
        root.position = body.p
        root.zPosition = 20 - body.p.y*0.001
    }
}

private struct Pickup {
    let drop:StreetDrop
    let node:SKNode
    let availableAt:Double
    var pending:Int?
    var declined = Set<Int>()
}

final class Island:SKScene {
    static let count = 24
    weak var game:Game!
    private var pack:[Critter] = []
    private var loot:[Pickup] = []
    private var nextID = 0
    private var local = 0
    private var humans:Int { game.roster.count }
    private var event:Streets.Event { .init(time:elapsed,seed:game.seed) }
    private var atmosphere:CityAtmosphere?
    private var streetArt:StreetArt?
    private var broken = Set<Int>()
    private var receipts:[Int:Bool] = [:]
    private var exitArrow = SKNode()
    private var lastArea = -1
    private var nextGateCue = 0.0
    private var watching:Critter { hero.present ? hero : (pack.first(where: { $0.present }) ?? hero) }
    private func allies(_ a:Int,_ b:Int) -> Bool {
        game.mode == .pairs && a<humans && b<humans && a/2 == b/2
    }
    private var hero:Critter { pack[local] }
    private var isHome = true
    private var lastTime:Double = 0
    private(set) var elapsed:Double = 0
    private var nextDrop:Double = 0
    private var nextPuff:Double = 0
    private var nextScan:Double = 0
    private var nextWave:Double = 0
    private var pointer = SKNode()
    private var hole = SKNode()
    private var homeArt:UIImage?
    private var lens = SKCameraNode()
    private var impact:CGFloat = 0
    private var impactAge:Double = 10
    private var nextPacket:Double = 0
    private var remoteFrame:[ActorState] = []
    private var waitPin = false
    private var suppressDash = false
    private var quiet = 0.0
    private var lastSync = 0.0
    private var titan = Titan()
    private var questMarker:QuestMarker?
    private var lastStrike = -1.0
    private var struck:Bool { game.mission?.quarry == true && !game.goalReached }
    private var deepDig = false
    func peerPoint(_ i:Int)->CGPoint { pack[i].body.p }
    private func mark(_ kind:Mission.Kind) {
        guard let mission = game.mission,mission.kind == kind,!game.goalReached,hero.present else { return }
        game.objectiveCount += 1
        if game.goalReached {
            if mission.quarry {
                let pet = pack[1];burst(pet.body.p,0xffda53,30,power:2)
                pet.root.isHidden = true;pet.finished = .defeated
            }
            if !mission.excavation && kind != .loot,let style = game.book.draw(district:mission.district,bonus:mission.giant ? 0.8:0.36) {
                _ = game.claim(style)
            }
            game.tell(L("目标达成 · 去绿框撤离","Done! Head to a green exit","達成！緑の出口へ","目標達成 · 去綠框撤離"))
            game.feedback.treasure()
        } else {
            burst(hero.body.p,0xffdb45,12)
            game.tell(mission.objective+"  \(game.objectiveCount)/\(mission.goal)",for:1.25)
        }
    }
    private func strikeQuarry() {
        guard struck,let m = game.mission,elapsed-lastStrike>0.66 else { return }
        lastStrike = elapsed;titan.stun(elapsed)
        mark(m.kind);game.sound.play(.clang);game.feedback.metal(0.8)
    }
    private func objectivePoint(_ p:CGPoint) -> CGPoint? {
        guard let m = game.mission,!game.goalReached else { return nil }
        if m.quarry { return pack[1].body.p }
        if m.excavation { return m.site }
        if m.kind == .crates {
            return Streets.crates.indices.filter { !broken.contains($0) }.map { Streets.crates[$0] }.min { $0.distance(p)<$1.distance(p) }
        }
        return nil
    }
    private func pursuit(_ pet:Critter,_ p:CGPoint) -> CGVector {
        let q = hero.body.p
        let dx = q.x-p.x,dy = q.y-p.y,r = max(1,hypot(dx,dy))
        if let mission = game.mission,mission.giant {
            let old = titan.phase
            let rage = game.objectiveCount*2 >= (game.mission?.goal ?? 4)
            if titan.advance(time:elapsed,from:p,towards:q,enraged:rage,velocity:hero.body.v) {
                let speed:CGFloat = rage ? 630:550
                pet.body.v = .init(dx:titan.aim.dx*speed,dy:titan.aim.dy*speed)
            }
            if old != titan.phase && titan.phase == .telegraph && r<540 {
                game.feedback.danger();game.sound.play(.event)
            }
            switch titan.phase {
            case .telegraph: pet.body.v = .zero;return .zero
            case .charge: return CGVector(dx:340*titan.aim.dx,dy:340*titan.aim.dy)
            case .stunned: return CGVector(dx:-pet.body.v.dx*2,dy:-pet.body.v.dy*2)
            case .follow: return titan.approach(from:p,towards:q)
            }
        }
        let pull = max(-130,min(350,(r-105)*2.5))
        let weave = 210*sin(elapsed*1.75)
        return CGVector(dx:(dx*pull-dy*weave)/r,dy:(dy*pull+dx*weave)/r)
    }
    #if DEBUG && targetEnvironment(simulator)
    private var simulatePair = false
    private var fixturePhase = 0
    #endif
    private var reduce = UIAccessibility.isReduceMotionEnabled
    static let shadow:UIImage = {
        var p = Pixels(24,6)
        p.oval(12,3,11,2,0x020416)
        return p.image()
    }()
    private static let marker:UIImage = {
        var p = Pixels(15,10)
        p.stamp(0,0,["###############","#yyyyyyyyyyyyy#",".#yyyyyyyyyyy#.","..#yyyyyyyyy#..","...#yyyyyyy#...","....#yyyyy#....",".....#yyy#.....","......#y#......",".......#......."],["#":Art.ink,"y":0xebff33])
        return p.image()
    }()
    override func didMove(to view:SKView) {
        if pack.isEmpty && size.width>100 { showHome() }
    }
    override func didChangeSize(_ oldSize:CGSize) {
        guard size.width>100,size.height>200,oldSize != size,game != nil else { return }
        homeArt = nil
        if isHome { showHome() }
    }
    func showHome() {
        reduce = UIAccessibility.isReduceMotionEnabled
        guard size.width>100,size.height>200 else { return }
        questMarker = nil;isHome = true; camera = nil; removeAllChildren();atmosphere = nil;streetArt = nil
        pack = []; loot = []; local = 0; elapsed = 0; lastTime = 0
        if homeArt == nil { homeArt = NeonHome.image(size) }
        let w = size.width, h = size.height
        let bg = SKSpriteNode.pixel(homeArt!,width:w)
        bg.size = size; bg.position = CGPoint(x:w/2,y:h/2);bg.zPosition = -90
        addChild(bg)
        let layout:[(CGFloat,CGFloat,CGFloat)] = [(0.5,0.505,0.276),(0.245,0.523,0.164),(0.75,0.538,0.175),(0.301,0.454,0.124),(0.71,0.46,0.139)]
        let pets = [game.book.beast]+Species.names.indices.filter { $0 != game.book.beast }
        for (idx,pos) in layout.enumerated() {
            let pet = Critter(pets[idx],at:CGPoint(x:w*pos.0,y:h*pos.1),width:w*pos.2,item:idx==0 ? game.book.equipped.style : nil)
            if idx == 0 {
                pet.piece = game.book.equipped;pet.equip(pet.piece?.style)
                pet.customize(game.book.badge?.style,trail:game.equippedTrail,reduce:reduce)
            }
            pack.append(pet); addChild(pet.root)
        }
        for _ in 0...26 {
            let spark = SKSpriteNode(color:.cyan,size:CGSize(width:2,height:3))
            spark.position = CGPoint(x:CGFloat.random(in:0...w),y:CGFloat.random(in:h*0.23...h*0.98))
            spark.alpha = 0;spark.zPosition = -10;addChild(spark)
            spark.run(.repeatForever(.sequence([.wait(forDuration:.random(in:0.3...3)),.fadeIn(withDuration:0.4),.fadeOut(withDuration:0.4)])))
        }
    }
    func celebrate() {
        guard pack.indices.contains(local) else { return }
        hero.acting.play(.surprise,at:elapsed)
    }
    func changeAccessory() {
        guard pack.indices.contains(local) else { return }
        hero.piece = isHome ? game.book.equipped : game.worn;hero.equip(hero.piece?.style)
        hero.customize(game.book.badge?.style,trail:game.equippedTrail,reduce:reduce)
        celebrate()
    }
    func begin() {
        reduce = UIAccessibility.isReduceMotionEnabled
        removeAllChildren();isHome = false;pack = [];loot = [];elapsed = 0;lastTime = 0
        nextDrop = 0;nextPuff = 0;nextScan = 0;nextWave = 3
        nextID = 0;nextPacket = 0;remoteFrame = [];broken = [];receipts = [:];lastArea = -1;nextGateCue = 0;lastSync = 0
        waitPin = false;suppressDash = false;impactAge = 10
        local = game.local
        NeonCity.install(in:self)
        titan = Titan(pattern:game.mission?.pattern ?? .straight);deepDig = false;lastStrike = -1;questMarker = nil
        let start = game.mission?.center ?? City.center
        let starts:[(CGFloat,CGFloat)] = [(0,0),(97,54),(-88,105),(-52,-143),(89,-89),(13,269),(-180,0),(200,33)]
        for i in 0..<Self.count {
            var p = i<starts.count ? CGPoint(x:start.x+starts[i].0,y:start.y+starts[i].1) : City.spawn()
            let target = i == 1 && game.mission?.quarry == true
            let giant = target && game.mission?.giant == true
            if game.mission != nil && i>0 {
                if target { p = CGPoint(x:start.x,y:start.y+164) }
                else if i<starts.count { p = City.spawn(near:start,distance:570) }
            }
            if i>=starts.count && p.distance(start)<720 { p = City.spawn(near:start,distance:1300) }
            let kind = target ? (giant ? 5:2) : i<humans ? game.roster[i].beast : (i+game.seed)%6
            let item:Int? = giant ? nil:i<humans ? game.roster[i].item.style : game.book.draw(district:City.district(p),bonus:0)
            let pet = Critter(kind,at:p,width:giant ? 116:i<humans ? 62:49+CGFloat(i%5),item:item)
            if giant { pet.body.mass = 2.3;pet.isTitan = true }
            // Let the player settle into their grip before the first AI charge.
            pet.target = p;pet.plan = i < starts.count ? 4.0+Double(i%6)*0.31 : Double(i%6)*0.3
            if i<humans {
                pet.piece = game.roster[i].item;pet.equip(item)
                pet.customize(game.roster[i].badge,trail:game.roster[i].trail,reduce:reduce)
                let ring = SKShapeNode(ellipseOf:CGSize(width:71,height:26))
                ring.strokeColor = UIColor(rgb:i == local ? 0xe0ff44 : allies(i,local) ? 0x26fbff : 0xff5691)
                ring.lineWidth = 2.3;ring.glowWidth = 2;ring.position.y = -21;ring.zPosition = -1
                pet.root.addChild(ring)
            }
            pack.append(pet);addChild(pet.root)
        }
        if let mission = game.mission { questMarker = QuestMarker(mission,scene:self,opponent:pack[1]) }
        pointer = SKSpriteNode.pixel(Self.marker,width:21);pointer.zPosition = 55;addChild(pointer)
        let core = SKShapeNode(circleOfRadius:44)
        core.strokeColor = .cyan;core.lineWidth = 3;core.glowWidth = 5;core.fillColor = .cyan.withAlphaComponent(0.08)
        hole = core;hole.isHidden = true;hole.zPosition = 1;addChild(hole)
        lens = SKCameraNode();addChild(lens);camera = lens
        lens.position = hero.body.p;lens.setScale(1.1)
        atmosphere = CityAtmosphere(scene:self,lens:lens)
        streetArt = StreetArt(scene:self,loot:game.mode.loot,survival:game.mode == .survival)
        let marker = SKShapeNode()
        let triangle = CGMutablePath()
        triangle.move(to:CGPoint(x:13,y:0));triangle.addLine(to:CGPoint(x:-9,y:9))
        triangle.addLine(to:CGPoint(x:-5,y:0));triangle.addLine(to:CGPoint(x:-9,y:-9));triangle.closeSubpath()
        marker.path = triangle;marker.fillColor = UIColor(rgb:0x56ffad);marker.strokeColor = UIColor(rgb:0x062842)
        marker.lineWidth = 2.5;marker.zPosition = 58;addChild(marker);exitArrow = marker
        #if DEBUG && targetEnvironment(simulator)
        // Isolate gesture tests from random AI collisions at the spawn point.
        if CommandLine.arguments.contains("-uitest"),!game.duo,game.mission == nil {
            for bot in pack.dropFirst() { bot.plan = 15;bot.target = bot.body.p }
        }
        simulatePair = !game.guest && game.mode == .pairs && humans == 2 && ProcessInfo.processInfo.arguments.contains("-qaPair")
        fixturePhase = 0
        if simulatePair {
            nextWave = 12
            for (i,bot) in pack.enumerated() where i>=humans {
                bot.plan = 12;bot.body.p = Streets.center(i%7);bot.target = bot.body.p
            }
        }
        #endif
        paint(0)
    }
    private func burst(_ p:CGPoint,_ color:UInt32,_ count:Int = 10, power:CGFloat = 1) {
        guard abs(p.x-lens.position.x)<480,abs(p.y-lens.position.y)<760 else { return }
        let ui = UIColor(rgb:color)
        for i in 0..<count {
            let side = CGFloat.random(in:3...7)
            let pixel = SKSpriteNode(color:i%3 == 0 ? .white : ui,size:CGSize(width:side,height:side))
            let angle = CGFloat.random(in:0...6.283), r = CGFloat.random(in:13...45)*power
            pixel.position = p;pixel.zPosition = 65
            let move = SKAction.moveBy(x:r*cos(angle),y:r*sin(angle),duration:0.32)
            move.timingMode = .easeOut;addChild(pixel)
            pixel.run(.sequence([.group([move,.scale(to:0,duration:0.36)]),.removeFromParent()]))
        }
    }
    private func paint(_ dt:Double) {
        let threatened = game.warning || hero.storm>0 || (game.mission?.giant == true && !game.goalReached &&
            titan.phase == .telegraph && hero.body.p.distance(pack[1].body.p)<450)
        for (i,pet) in pack.enumerated() where !pet.root.isHidden {
            let gap = pet.body.p.distance(watching.body.p)
            if i>=humans && !pet.isTitan && gap>910 {
                pet.root.position = pet.body.p
                continue
            }
            pet.animate(elapsed,home:false,digging:pet.body.pinned,danger:i == local && threatened,reduce:reduce)
            if i<humans && !reduce && gap<670 { pet.afterimage(elapsed,in:self) }
        }
        let focus = watching
        let p = focus.body.p, v = focus.body.v, speed = hypot(v.dx,v.dy)
        let district = City.district(p)
        game.sound.district(district)
        let e = event
        atmosphere?.update(time:elapsed,sky:e.sky,blackout:e.blackout,focus:p,reduce:reduce)
        streetArt?.update(time:elapsed,focus:p,treasure:game.mode.loot ? e.treasure:nil,broken:broken,reduce:reduce)
        questMarker?.draw(pack[1],titan:titan,count:game.objectiveCount,complete:game.goalReached)
        let target = objectivePoint(p)
        let exit = target ?? Streets.closest(p), distance = exit.distance(p)
        if let arrow = exitArrow as? SKShapeNode {
            arrow.fillColor = UIColor(rgb:target == nil ? 0x56ffad:0xffcc38)
        }
        exitArrow.isHidden = !game.mode.loot || (target == nil && (!game.goalReached || game.finds.isEmpty)) || distance<Streets.gateRadius || game.spectating
        exitArrow.zRotation = atan2(exit.y-p.y,exit.x-p.x)
        exitArrow.position = CGPoint(x:p.x+100*cos(exitArrow.zRotation),y:p.y+100*sin(exitArrow.zRotation))
        pointer.position = CGPoint(x:p.x,y:p.y+(hero.hat == nil ? 44 : 58)+3*sin(7*elapsed))
        pointer.isHidden = game.dig != nil || !hero.present
        hole.isHidden = game.dig == nil
        hole.position = p
        if let m = hole as? SKShapeNode,let dig = game.dig {
            m.strokeColor = !dig.blind && dig.ready ? .yellow : .cyan
            m.setScale(dig.blind ? 1 : 0.89+0.09*sin(elapsed*(5+dig.progress*32))+dig.progress*0.22)
        }
        // Short catch-up and a small velocity lead; hit-stop zoom, then a wider rebound.
        impactAge += dt
        let lead = reduce ? 0.0 : 0.043
        let follow = 1-exp(-18*dt)
        let t = CGFloat(impactAge)
        let kick = reduce ? 0 : impact * exp(-t*7)*6*sin(t*77)
        let x = p.x+v.dx*lead, y = p.y+v.dy*lead
        lens.position = CGPoint(x:lens.position.x+(x-lens.position.x)*follow+kick,y:lens.position.y+(y-lens.position.y)*follow+kick*0.4)
        let pinch = max(0,1-t/0.112)
        let rebound = max(0,1-abs(t-0.18)/0.23)
        let zoom = reduce ? 0 : (0.06+0.19*impact)*(-pinch+rebound*0.58)
        let base = 1.08+0.14*min(1,speed/550)
        lens.setScale(max(0.78,base+zoom))
        if elapsed >= nextScan {
            nextScan = elapsed+0.12
            let scale = lens.xScale
            let bots = pack.dropFirst(humans).compactMap { $0.root.isHidden ? nil : $0.body.p }
            let friends = (0..<humans).filter { $0 != local && pack[$0].present && allies(local,$0) }.map { pack[$0].body.p }
            let rivals = (0..<humans).filter { $0 != local && pack[$0].present && !allies(local,$0) }.map { pack[$0].body.p }
            game.radar.update(me:p,friends:friends,rivals:rivals,bots:bots,drops:loot.map(\.drop.point),
                              view:CGSize(width:size.width*scale,height:size.height*scale),speed:speed,
                              loot:game.mode.loot,treasure:target ?? e.treasure,zone:game.mode == .survival ? Streets.radius(elapsed):nil)
            refreshHUD(p,district,e)
        }
        if !hero.body.pinned && hero.present {
            let x = abs(p.x.truncatingRemainder(dividingBy:City.tile)-320)
            let y = abs(p.y.truncatingRemainder(dividingBy:City.tile)-320)
            let grating = (x < 73 && (102...136).contains(y)) || (y < 73 && (102...136).contains(x))
            let edge = Physics.margin(p,in:City.bounds,corner:36)
            if edge<136 { game.feedback.edge(max(0,1-edge/136)) }
            game.feedback.glide(min(1,speed/500),grating:grating)
        }
    }
    private func refreshHUD(_ p:CGPoint,_ area:Int,_ e:Streets.Event) {
        if game.alive != pack.filter(\.present).count { game.alive = pack.filter(\.present).count }
        guard !game.spectating else { return }
        let close = Physics.margin(p,in:City.bounds,corner:36)<115
        if game.warning != close { game.warning = close }
        if game.score != hero.points { game.score = hero.points }
        let rank = 1+pack.filter { $0.finished != .offline && $0.points>hero.points }.count
        if game.position != rank { game.position = rank }
        if hero.storm > 0 && game.stormTime == 0 { game.feedback.danger() }
        if game.stormTime != hero.storm { game.stormTime = hero.storm }
        let phase = Streets.pulse(elapsed,Streets.tile(p))
        let text:String
        if e.blackout { text = L("全城停电","City blackout","街が停電中","全城停電") }
        else if area == 2 && phase>7.4 { text = L("电磁干扰 · 转向减弱","Interference · steering reduced","電波障害・操縦が鈍ります","電磁干擾 · 轉向減弱") }
        else if area == 6 && phase>7.35 { text = L("核心即将释放冲击波","Shockwave incoming","衝撃波に注意","核心即將釋放衝擊波") }
        else if let treasure = e.treasure,game.mode.loot {
            text = treasure.distance(p)<170 ? L("已进入宝藏区 · 就地挖宝","Treasure zone · dig here","宝エリア・ここで発掘","已進入寶藏區 · 就地挖寶") : L("稀有宝藏 · 紫色星标","Rare loot at the violet star","紫の星にレアな宝","稀有寶藏 · 紫色星標")
        } else { text = "" }
        if game.event != text {
            if area == 6 && phase>7.35 && game.dig == nil { game.feedback.danger() }
            game.event = text
            if !text.isEmpty { game.sound.play(.event) }
        }
        if lastArea != area {
            if lastArea != -1 { game.tell(City.names[area]+" · "+Streets.effects[area]) }
            lastArea = area
        }
        let f = hero.gate.progress
        if game.extraction != f { game.extraction = f }
        if f>0 {
            game.feedback.extract(f)
            if elapsed>nextGateCue {
                nextGateCue = elapsed+0.52-0.31*f
                game.sound.play(.extract)
            }
        }
    }
    override func update(_ currentTime:TimeInterval) {
        let rawFrame = currentTime-lastTime
        let dt = lastTime == 0 ? 0 : min(0.05,max(0,currentTime-lastTime))
        lastTime = currentTime
        guard !pack.isEmpty,let game,game.sheet == nil else { return }
        if isHome {
            elapsed += dt
            for pet in pack { pet.animate(elapsed,home:true,reduce:reduce) }
            return
        }
        guard game.active,dt>0 else { return }
        game.stats.frame(rawFrame)
        elapsed += dt
        let left = max(0,game.mode.duration-Int(elapsed))
        if game.seconds != left { game.seconds = left }
        if !game.notice.isEmpty && elapsed > game.noticeUntil { game.notice = "" }
        let wait = max(0,Int(ceil(hero.nextDig-elapsed)))
        if game.cooldown != wait { game.cooldown = wait }
        let input = game.feedback.sample()
        if suppressDash {
            quiet = input.shake < 0.13 ? quiet+dt : 0
            if quiet>0.24 { suppressDash = false }
        }
        var impulse = CGVector.zero
        if game.dig != nil { advanceDig(input.shake,dt) }
        else if !suppressDash && !waitPin && input.impulse != .zero && !game.spectating {
            impulse = input.impulse
            dash(local,impulse)
        }
        if game.guest {
            if elapsed>=nextPacket || impulse != .zero {
                nextPacket = elapsed+0.048
                game.send(.control(tilt:input.tilt,impulse:impulse))
            }
            interpolate(dt)
            if elapsed-lastSync>8 { game.finish(.offline,notify:false);game.link.stop();return }
        } else {
            if elapsed>nextWave && game.mode != .survival { balance();nextWave = elapsed+2 }
            hero.tilt = input.tilt;hero.stamp = elapsed;hero.cargo = game.finds.count
            let parts = max(1,Int(ceil(dt*120)))
            for _ in 0..<parts { integrateBodies(dt/CGFloat(parts)) }
            if game.mode.loot { collect();smashCrates() }
            advanceMode(dt)
            if game.active && game.duo && elapsed>=nextPacket { transmit();nextPacket = elapsed+0.051 }
        }
        #if DEBUG && targetEnvironment(simulator)
        if simulatePair { runPairFixture() }
        #endif
        if game.active { paint(dt) }
    }
    private func dash(_ i:Int,_ v:CGVector) {
        let pet = pack[i]
        guard pet.present,!pet.body.pinned,elapsed>=pet.nextDash else { return }
        pet.nextDash = elapsed+(pet.index == 2 ? 0.13:0.18)
        let power = hypot(v.dx,v.dy)
        let mode = Flick(power)
        let delta = mode.velocity(v)
        let surge = pet.drive.burst(power,at:elapsed)
        let factor = Species.dash[pet.index]*(pet.drive.surgeUntil>elapsed ? 1.34 : 1)
        if !game.guest {
            pet.body.v.dx = pet.body.v.dx*0.44+delta.dx*factor;pet.body.v.dy = pet.body.v.dy*0.44+delta.dy*factor
        }
        pet.streak = mode.color
        if mode == .hop { pet.hopStart = elapsed }
        if mode == .boost {
            let blast = SKShapeNode(circleOfRadius:22)
            blast.position = pet.body.p;blast.zPosition = 13;blast.strokeColor = UIColor(rgb:mode.color)
            blast.lineWidth = 3;blast.glowWidth = 3;addChild(blast)
            blast.run(.sequence([.group([.scale(to:3.6,duration:0.24),.fadeOut(withDuration:0.24)]),.removeFromParent()]))
        }
        pet.boostUntil = elapsed+[0.09,0.23,0.43][mode.rawValue]
        burst(pet.body.p,mode.color,6+mode.rawValue*4,power:0.5+power)
        if i == local {
            game.stats.log("flick."+String(mode.rawValue))
            if surge {
                game.feedback.overdrive();game.sound.play(.overdrive);game.tell(L("超频爆发！","Overdrive!","オーバードライブ！","超頻爆發！"),for:1.5)
                return
            }
            game.feedback.dash(power)
            game.sound.play(mode == .boost ? .boost : .dash)
            if game.notice.isEmpty || game.notice.hasPrefix(L("速度","Move","加速","速度")) {
                game.tell(L("速度  /  ","Move  /  ","加速  /  ","速度  /  ")+mode.name,for:0.68)
            }
        }
    }
    // Keep opponents near both players while leaving other squads on the radar.
    private func balance() {
        for i in 0..<humans where pack[i].present {
            let p = pack[i].body.p
            let bots = pack.dropFirst(humans+(game.mission?.quarry == true ? 1:0)).filter(\.present)
            let nearby = bots.filter { hypot($0.body.p.x-p.x,$0.body.p.y-p.y)<540 }
            if nearby.count<4,let far = bots.first(where:{ b in
                pack.prefix(humans).allSatisfy { hypot(b.body.p.x-$0.body.p.x,b.body.p.y-$0.body.p.y)>1100 }
            }) {
                let dest = City.spawn(near:p,distance:755)
                if pack.prefix(humans).allSatisfy({ abs($0.body.p.x-dest.x)>350 || abs($0.body.p.y-dest.y)>585 }) {
                    far.body.p = dest;far.body.v = .zero;far.plan = elapsed
                }
            }
        }
    }
    private func integrateBodies(_ dt:CGFloat) {
        for i in pack.indices {
            let pet = pack[i], human = i<humans
            guard pet.finished == nil else { continue }
            if pet.respawn>0 {
                guard elapsed>=pet.respawn else { continue }
                pet.respawn = 0;pet.root.isHidden = false;pet.body.p = City.spawn(near:pack[i%humans].body.p)
                pet.body.v = .zero;if !human { pet.equip(game.book.draw()) };pet.plan = elapsed;pet.storm = 0
            }
            let p = pet.body.p, gap = Physics.margin(p,in:City.bounds,corner:36)
            var a:CGVector
            if human {
                let v = elapsed-pet.stamp>0.31 ? CGVector.zero:pet.tilt
                let free = elapsed>=pet.flash && elapsed>=pet.boostUntil
                let surging = pet.drive.surgeUntil>elapsed
                let drag = free ? Species.grip[pet.index]*(surging ? 0.5 : 1) : 0
                let speed = hypot(pet.body.v.dx,pet.body.v.dy)
                let opposing = -(v.dx*pet.body.v.dx+v.dy*pet.body.v.dy)
                if speed>123 && opposing>speed*0.69 && elapsed>pet.nextBrake && free && !pet.body.pinned {
                    let stop = pet.index == 4 ? 0.52 : 0.22
                    pet.body.v.dx *= stop;pet.body.v.dy *= stop;pet.nextBrake = elapsed+0.44
                    burst(p,0x6efffe,7)
                    if i == local { game.feedback.brake();game.sound.play(.brake) }
                    else { game.send(.brake,to:i) }
                }
                let carrying = 1-0.045*CGFloat(min(pet.cargo,6))
                let force = Species.thrust[pet.index]*carrying*(surging ? 1.52:1)
                a = CGVector(dx:v.dx*force-pet.body.v.dx*drag,dy:v.dy*force-pet.body.v.dy*drag)
            } else if i == 1 && struck { a = pursuit(pet,p) } else {
                if elapsed>=pet.plan {
                    let targets = (game.mode.loot ? Array(pack.prefix(humans)) : pack).filter { $0.present && $0 !== pet }
                    let focus = targets.min { $0.body.p.distance(p)<$1.body.p.distance(p) } ?? pet
                    let q = focus.body.p
                    pet.plan = elapsed+Double.random(in:1.35...2.7)
                    let attack = hypot(q.x-p.x,q.y-p.y)<810 && Int.random(in:0...4)<3
                    pet.target = attack ? q : City.spawn(near:p,distance:390)
                }
                if game.mode == .survival && p.distance(City.center)>Streets.radius(elapsed)*0.73 { pet.target = City.center }
                let dx = pet.target.x-p.x, dy = pet.target.y-p.y
                let f = (172+CGFloat(pet.index)*24+CGFloat(elapsed)*0.3)/max(42,hypot(dx,dy))
                a = CGVector(dx:dx*f,dy:dy*f)
            }
            if !pet.body.pinned { influence(pet,&a,i) }
            if gap<48 && pet.flash<=elapsed {
                let nx = min(max(p.x,48),City.span-48)-p.x
                let ny = min(max(p.y,48),City.span-48)-p.y
                a.dx += nx*42;a.dy += ny*42
            }
            Physics.advance(&pet.body,acceleration:a,dt:dt)
            let wall = City.resolve(&pet.body)
            if wall>0.21 && elapsed>pet.nextWall {
                pet.nextWall = elapsed+0.21;pet.until = elapsed+0.11
                if i == 1 && struck && game.mission?.giant == true && titan.phase == .charge { strikeQuarry() }
                if !human { pet.target = City.spawn(near:p,distance:320);pet.plan = elapsed+1.5 }
                else {
                    let facade = City.nearby(p).min { $0.rect.origin.distance(p)<$1.rect.origin.distance(p) }
                    let glass = [0,3,5].contains(facade?.kind ?? 1)
                    deliverHit(i,wall*0.79,wall:true,glass:glass,at:p)
                }
                if pet.index == 1 { pet.body.v.dx *= 1.23;pet.body.v.dy *= 1.23 }
            }
        }
        for i in pack.indices where pack[i].present {
            let a = pack[i]
            for j in (i+1)..<pack.count where pack[j].present && !allies(i,j) {
                let b = pack[j]
                // A light hop clears another animal for the airborne part of the arc.
                if elapsed-a.hopStart<0.145 || elapsed-b.hopStart<0.145 { continue }
                let reach = a.body.radius+b.body.radius
                if abs(a.body.p.x-b.body.p.x)>reach || abs(a.body.p.y-b.body.p.y)>reach { continue }
                let driver = hypot(a.body.v.dx,a.body.v.dy)*a.body.mass > hypot(b.body.v.dx,b.body.v.dy)*b.body.mass ? i:j
                if let power = Physics.collide(&a.body,&b.body),power>0.065 { bump(i,j,power,driver) }
            }
        }
        for (i,pet) in pack.enumerated() where pet.present {
            City.resolve(&pet.body)
            let p = pet.body.p
            guard Physics.margin(p,in:City.bounds,corner:36)<0 else { continue }
            if i<humans && (elapsed>=pet.flash || elapsed<2) {
                pet.body.p = CGPoint(x:min(max(14,p.x),City.span-14),y:min(max(14,p.y),City.span-14))
                if p.x<15 || p.x>City.span-15 { pet.body.v.dx *= -0.4 }
                if p.y<15 || p.y>City.span-15 { pet.body.v.dy *= -0.4 }
                continue
            }
            burst(p,0xff1177,20);pet.root.isHidden = true
            if let hitter = pet.lastHitter,elapsed-pet.lastHit<2 { pack[hitter].points += 4 }
            if game.mode == .survival || (i<humans && game.mode.loot) { retire(i,.water) }
            else { pet.respawn = elapsed+2.4 }
        }
    }
    private func deliverHit(_ i:Int,_ power:CGFloat,wall:Bool,glass:Bool = false,at p:CGPoint) {
        if i == local { jolt(power,wall:wall,glass:glass,at:p) }
        else { game.send(.hit(strength:power,wall:wall,glass:glass,at:p),to:i) }
    }
    func jolt(_ power:CGFloat,wall:Bool,glass:Bool = false,at p:CGPoint) {
        if impactAge>0.13 || power>=impact {
            impact = power;impactAge = 0
        }
        hero.until = elapsed+0.15
        if !reduce {
            hero.stopUntil = elapsed+power*0.057
            let r = hero.body.p
            let cross = (p.x-r.x)*hero.body.v.dy-(p.y-r.y)*hero.body.v.dx
            hero.spin = power*max(-0.64,min(0.64,cross/4000))
        }
        if glass { game.feedback.glass(power);game.sound.play(.glass) }
        else if wall { game.feedback.metal(power);game.sound.play(.clang) }
        else { game.feedback.impact(power);game.sound.play(power>0.57 ? .crash : .bonk) }
        if !wall { game.hits += 1 }
        burst(p,wall ? 0x3aeaff : 0xff4cd5,Int(power*17)+7,power:power+0.56)
        let wave = SKShapeNode(circleOfRadius:17)
        wave.lineWidth = 2.5;wave.glowWidth = 2;wave.position = p;wave.zPosition = 50
        wave.strokeColor = UIColor(rgb:wall ? 0x39efff : 0xff61e0)
        addChild(wave)
        wave.run(.sequence([.group([.scale(to:2.3+2*power,duration:0.25),.fadeOut(withDuration:0.25)]),.removeFromParent()]))
    }
    private func bump(_ i:Int,_ j:Int,_ power:CGFloat,_ driver:Int) {
        let a = pack[i],b = pack[j]
        let p = CGPoint(x:(a.body.p.x+b.body.p.x)/2,y:(a.body.p.y+b.body.p.y)/2)
        if i>=humans && elapsed>=a.until && elapsed>=b.until { burst(p,0x49faff,6) }
        var newHit = false
        for idx in [i,j] {
            let pet = pack[idx]
            if pet.body.pinned { continue }
            if pet.index == 1 { pet.body.v.dx *= 1.13;pet.body.v.dy *= 1.13 }
            if elapsed>=pet.nextImpact && power>0.16 {
                if idx == driver { pet.points += power>0.58 ? 3:1 }
                else { pet.lastHitter = driver;pet.lastHit = elapsed }
            }
            pet.until = elapsed+0.13
            if power>0.165 { pet.flash = elapsed+0.45+0.52*power }
            if idx<humans && elapsed>=pet.nextImpact {
                pet.hitCount += 1;pet.nextImpact = elapsed+0.15;deliverHit(idx,power,wall:false,at:p);newHit = true
            } else if idx>=humans {
                pet.nextImpact = elapsed+0.24;pet.target = City.spawn(near:p,distance:370);pet.plan = elapsed+1.4
            }
        }
        if i == 0 && newHit && power>0.12 && !a.body.pinned {
            if driver == 0 { mark(.ram) }
            if j == 1 && struck && (game.mission?.giant != true || elapsed<hero.boostUntil || driver == 0 && power>0.28) {
                strikeQuarry()
            }
        }
        guard game.mode.loot,newHit,elapsed>nextDrop,power>0.18 else { return }
        let candidates = [i,j].filter { idx in
            guard pack[idx].hat != nil,!pack[idx].body.pinned else { return false }
            if idx>=humans { return true }
            return elapsed>=2.5 && !game.roster[idx].item.isProtected && !game.protection
        }
        if j>=humans,candidates.contains(j), a.hitCount == 1 || Double.random(in:0...1)<0.38+power*0.5 { drop(j) }
        else if power>0.32,Double.random(in:0...1)<(City.district(p) == 1 ? 0.34:0.14)+power*0.35,let victim = candidates.randomElement() { drop(victim) }
    }
    private func drop(_ i:Int) {
        let pet = pack[i]
        guard let style = pet.hat,!Treasure.commemorative(style),
              i>=humans || !game.roster[i].item.isProtected else { return }
        pet.equip(nil);nextDrop = elapsed+1.25;nextID += 1
        if i == 0 { game.dropWorn() }
        else if i<humans { game.send(.lost,to:i) }
        else if hypot(hero.body.p.x-pet.body.p.x,hero.body.p.y-pet.body.p.y)<140 {
            game.tell(L("撞落了","Dropped ","落下 ","撞落了")+Treasure.names[style]+L("，靠近拾取"," · get close"," ・近づこう","，靠近拾取"));game.sound.play(.drop)
        }
        var point = City.spawn(near:pet.body.p,distance:91)
        if hypot(point.x-pet.body.p.x,point.y-pet.body.p.y)>96 { point = pet.body.p }
        showDrop(StreetDrop(id:nextID,style:style,owner:i,point:point),from:pet.body.p)
    }
    private func showDrop(_ drop:StreetDrop,from:CGPoint) {
        let node = SKNode();node.position = from;node.zPosition = 5
        let ring = SKShapeNode(circleOfRadius:19)
        ring.fillColor = UIColor(rgb:0x1f1240)
        ring.strokeColor = UIColor(rgb:drop.owner == local ? 0xff4288 : 0xf8ef4c);ring.lineWidth = 2.5;ring.glowWidth = 3
        node.addChild(ring)
        let item = SKSpriteNode.pixel(BeastArt.item(drop.style),width:28)
        item.zPosition = 1;node.addChild(item);addChild(node)
        node.run(.sequence([.move(to:drop.point,duration:0.22),.repeatForever(.sequence([.moveBy(x:0,y:4,duration:0.4),.moveBy(x:0,y:-4,duration:0.4)]))]))
        loot.append(Pickup(drop:drop,node:node,availableAt:elapsed+0.48))
    }
    private func collect() {
        for i in 0..<humans where pack[i].present && !pack[i].body.pinned {
            let p = pack[i].body.p
            for k in loot.indices.reversed() {
                let l = loot[k], d = l.drop
                guard elapsed>l.availableAt,hypot(p.x-d.point.x,p.y-d.point.y)<39 else { continue }
                guard l.pending == nil,!l.declined.contains(i) else { continue }
                let hits = (0..<humans).contains(d.owner) ? pack[d.owner].hitCount:0
                loot[k].pending = i
                if i == local {
                    receipt(d.id,from:i,accepted:game.claim(d.style,owner:d.owner,dropHits:hits))
                } else { game.send(.acquired(d,hits),to:i) }
            }
        }
    }
    // A full collection can reject a pickup. Keep it on the street until the
    // receiving inventory confirms, and make a repeated packet idempotent.
    func accept(_ drop:StreetDrop,hits:Int) {
        let ok = receipts[drop.id] ?? game.claim(drop.style,owner:drop.owner,dropHits:hits)
        receipts[drop.id] = ok
        game.send(.receipt(drop.id,ok))
    }
    func receipt(_ id:Int,from i:Int,accepted:Bool) {
        guard let k = loot.firstIndex(where:{$0.drop.id == id && $0.pending == i}) else { return }
        if !accepted { loot[k].pending = nil;loot[k].declined.insert(i);return }
        let item = loot.remove(at:k)
        item.node.removeFromParent()
        if item.drop.owner == i { pack[i].equip(item.drop.style) }
        burst(pack[i].body.p,0xffde2d,16)
    }
    private func influence(_ pet:Critter,_ a:inout CGVector,_ i:Int) {
        let p = pet.body.p, tile = Streets.tile(p), center = Streets.center(tile)
        let phase = Streets.pulse(elapsed,tile)
        switch City.district(p) {
        case 2 where phase>7.4:
            a.dx *= 0.42;a.dy *= 0.42
        case 3 where pet.flash>elapsed:
            // The exposed roof has less grip and a crosswind after an impact.
            a.dx += 170*sin(elapsed*1.8)+pet.body.v.dx*0.61
            a.dy += pet.body.v.dy*0.61
        case 4 where abs(p.y-center.y)<54: a.dx += tile%2 == 0 ? 425 : -425
        case 6 where phase<1.2 && elapsed-pet.lastWave>1.25:
            let r = p.distance(center)
            if abs(r-(40+phase*245))<30 {
                pet.lastWave = elapsed;pet.flash = elapsed+0.55
                pet.body.v.dx += 267*(p.x-center.x)/max(1,r)
                pet.body.v.dy += 267*(p.y-center.y)/max(1,r)
                if i<humans { deliverHit(i,0.51,wall:true,at:p) }
                if i == local { game.sound.play(.pulse) }
            }
        default: break
        }
    }
    private func smashCrates() {
        for i in 0..<humans where pack[i].present {
            let pet = pack[i],p = pet.body.p
            guard hypot(pet.body.v.dx,pet.body.v.dy)>202 else { continue }
            for (id,point) in Streets.crates.enumerated() where !broken.contains(id) && p.distance(point)<pet.body.radius+24 {
                if i == local { mark(.crates) }
                broken.insert(id);pet.body.v.dx *= 0.64;pet.body.v.dy *= 0.64
                burst(point,0x00ffda,19);deliverHit(i,0.42,wall:true,glass:true,at:point)
                if let style = game.book.draw(district:City.district(point),bonus:event.bonus(point)) {
                    nextID += 1;showDrop(.init(id:nextID,style:style,owner:-1,point:point),from:point)
                }
            }
        }
    }
    private func retire(_ i:Int,_ reason:Ending,standing:Int? = nil) {
        let pet = pack[i]
        guard pet.finished == nil else { return }
        let rank:Int
        if let standing { rank = standing }
        else if game.mode == .survival {
            rank = max(1,pack.filter(\.present).count)
        } else { rank = 1+pack.filter { $0.finished != .offline && $0.points>pet.points }.count }
        pet.root.isHidden = true;pet.finished = reason;pet.body.pinned = false
        guard i<humans else { return }
        if i == local {
            game.score = pet.points;game.position = rank
            if reason == .extracted { game.feedback.extract(1);game.sound.play(.gate) }
            game.settle(reason)
        } else { game.send(.settled(reason,pet.points,rank),to:i) }
    }
    func forfeit(_ slot:Int) {
        guard slot>0,slot<humans else { return }
        for k in loot.indices where loot[k].pending == slot { loot[k].pending = nil }
        retire(slot,.offline)
    }
    private func updateStandings() {
        guard game.duo else { return }
        let list = (0..<humans).map {
            Standing(id:$0,points:pack[$0].points,cargo:pack[$0].cargo,end:pack[$0].finished)
        }
        if list != game.standings { game.standings = list;game.send(.standings(list)) }
    }
    private func advanceMode(_ dt:Double) {
        if game.mode.loot {
            let gates:[Int?] = pack.prefix(humans).map { pet in
                guard game.goalReached,pet.present,!pet.body.pinned,pet.cargo>0,pet.flash<elapsed else { return nil }
                return Streets.exits.firstIndex { $0.distance(pet.body.p)<Streets.gateRadius }
            }
            for i in 0..<humans where pack[i].present {
                let partner = i^1
                let helped = allies(i,partner) && gates[partner] != nil && gates[partner] == gates[i]
                let pet = pack[i]
                if pet.gate.tick(inside:gates[i] != nil,interrupted:elapsed<pet.nextImpact,assisted:helped,dt:dt) {
                    retire(i,.extracted)
                }
            }
        } else if game.mode == .survival {
            let r = Streets.radius(elapsed)
            for (i,pet) in pack.enumerated() where pet.present {
                pet.storm = pet.body.p.distance(City.center)>r ? pet.storm+dt:0
                if pet.storm>=3 && pack.filter(\.present).count>1 { retire(i,.storm) }
            }
            if pack.filter(\.present).count == 1,let last = pack.firstIndex(where:\.present) { retire(last,.winner) }
        }
        if game.seconds == 0 {
            let finalists = pack.indices.filter { pack[$0].finished == nil }
            let order = finalists.sorted { a,b in
                if game.mode == .survival {
                    let x = pack[a].body.p.distance(City.center),y = pack[b].body.p.distance(City.center)
                    return x == y ? a<b:x<y
                }
                return pack[a].points>pack[b].points
            }
            for (index,i) in order.enumerated() where i<humans {
                let rank = game.mode == .survival ? index+1 : 1+finalists.filter { pack[$0].points>pack[i].points }.count
                retire(i,game.mode.loot ? .timeout:(rank == 1 ? .winner:.defeated),standing:rank)
            }
        }
        if elapsed>=nextScan || game.seconds == 0 { updateStandings() }
        if pack.prefix(humans).allSatisfy({ $0.finished != nil }) {
            updateStandings();game.send(.end(.leave));game.finish(game.ending ?? .defeated,notify:false)
        }
    }
    /// A tap can request mining only under a settled animal.
    func requestDig() {
        guard game.active,game.mode.loot,hero.present,!game.spectating,game.dig == nil,!waitPin else { return }
        guard elapsed>=hero.nextDig else { return }
        guard !game.book.available.isEmpty else { game.tell(L("本机限定饰品已全部发完","No more local editions","発行上限に到達","本機限定飾品已全部發完"));return }
        if Streets.closest(hero.body.p).distance(hero.body.p)<Streets.gateRadius { game.tell(L("请离开撤离点再挖宝","Dig outside the exit","出口を離れて掘ろう","請離開撤離點再挖寶"));return }
        guard canPin(hero) else { game.tell(L("先减速，远离平台边缘","Slow down, away from edges","端を避けて減速しよう","先減速，遠離平台邊緣"));return }
        if game.guest { waitPin = true;game.send(.dig(true)) }
        else { confirmDig(true) }
    }
    private func canPin(_ pet:Critter) -> Bool {
        pet.present && Streets.closest(pet.body.p).distance(pet.body.p)>=Streets.gateRadius && elapsed>=pet.nextDig && elapsed>=pet.flash && hypot(pet.body.v.dx,pet.body.v.dy)<86 &&
        Physics.margin(pet.body.p,in:City.bounds,corner:36)>44
    }
    func confirmDig(_ success:Bool) {
        guard !game.spectating, !game.guest || waitPin else { return }
        waitPin = false
        guard success else { game.tell(L("先减速，远离平台边缘","Slow down, away from edges","端を避けて減速しよう","先減速，遠離平台邊緣"));return }
        hero.body.v = .zero;hero.body.pinned = true
        game.stats.log("dig.start")
        if game.guest,let challenge = game.matchRules.challenge {
            game.dig = challenge;burst(hero.body.p,0x42fff0);game.touch();return
        }
        let p = hero.body.p,d = City.district(p)
        deepDig = false
        if let m = game.mission,m.excavation,!game.goalReached {
            deepDig = m.site.distance(p)<=76
        }
        let blind = game.blind && game.book.haptics
        guard let style = game.book.draw(district:d,bonus:event.bonus(p)+(blind ? 0.18:0)+(deepDig ? 0.43:0)) else {
            cancelDig();game.tell(L("这里的限定款已发完","No editions left here","この場所は発行上限です","這裡的限定款已發完"));return
        }
        game.notice = ""
        game.dig = Excavation(target:deepDig ? 0.42 : .random(in:0.52...0.71),grade:Treasure.rarity(style),style:style,
                              blind:blind,ground:[1,3,2,3,2,3,2][d])
        burst(hero.body.p,0x42fff0);game.touch()
    }
    func cancelDig(_ delay:Double = 1) {
        game.dig = nil;hero.nextDig = elapsed+delay
        hero.body.pinned = false;hole.isHidden = true
        if game.guest { game.send(.dig(false)) }
        quiet = 0;suppressDash = true
    }
    private func advanceDig(_ shake:Double,_ dt:Double) {
        guard var dig = game.dig else { return }
        if game.guest { game.logStroke(shake,dt) }
        let before = dig.ready
        let result = dig.update(strength:shake,dt:dt)
        if !before && dig.ready && !dig.blind { game.sound.play(.stop) }
        if shake>=0.14 {
            game.feedback.digPulse(dig.proximity,material:dig.material)
            if elapsed>nextPuff {
                nextPuff = elapsed+0.155
                burst(hero.body.p,!dig.blind && dig.ready ? 0xffcc1d : 0x42f2ff,6,power:0.9)
                game.sound.play(.dig)
            }
        }
        switch result {
        case .digging:game.dig = dig
        case .found:
            if game.guest { game.submitDig();cancelDig(4);return }
            if deepDig,let mission = game.mission,!game.goalReached {
                mark(mission.kind);game.stats.log("dig.layer")
                if !game.goalReached {
                    let n = game.objectiveCount
                    game.dig = Excavation(target:0.45+Double(n)*0.075,grade:dig.grade,style:dig.style,blind:dig.blind,ground:n == 1 ? 2:3)
                    game.feedback.success();game.sound.play(.gate)
                    return
                }
            }
            cancelDig(4)
            let style = dig.style
            if game.claim(style) {
                game.foundDig(blind:dig.blind)
                burst(hero.body.p,0xffcf2d,23,power:1.4)
                let prize = SKSpriteNode.pixel(BeastArt.item(style),width:46)
                prize.position = hero.body.p;prize.zPosition = 62;addChild(prize)
                prize.run(.sequence([.moveBy(x:0,y:83,duration:0.25),.wait(forDuration:0.6),.fadeOut(withDuration:0.24),.removeFromParent()]))
            }
        case .damaged:
            game.stats.log("dig.damaged")
            cancelDig(2);game.tell(L("用力过猛，宝藏碎了","Too hard! Dig gently","強すぎ！優しく振ろう","用力過猛，寶藏碎了"));game.feedback.glass(0.75);game.sound.play(.glass)
        case .tooFar,.timeout:
            game.stats.log(result == .tooFar ? "dig.over":"dig.timeout")
            cancelDig()
            game.tell(result == .tooFar ? L("挖过头了，下次双震就停","Too deep! Stop at two taps","掘りすぎ！振動2回で止めよう","挖過頭了，下次雙震就停") : L("挖掘超时，换个位置试试","Time’s up. Try again","時間切れ・もう一度","挖掘超時，換個位置試試"))
            game.sound.play(.drop)
        }
    }
    // MARK: - Host simulation and guest rendering
    func remoteInput(_ i:Int,_ tilt:CGVector,_ impulse:CGVector) {
        pack[i].tilt = tilt;pack[i].stamp = elapsed
        if impulse != .zero { dash(i,impulse) }
    }
    func cargo(_ i:Int,_ count:Int) {
        if game.mode.loot,count == pack[i].cargo+1,count<=256 { pack[i].cargo = count }
    }
    func remoteDig(_ i:Int,_ pin:Bool) {
        let peer = pack[i]
        if pin {
            let accepted = game.active && game.mode.loot && canPin(peer)
            if accepted { peer.body.pinned = true;peer.body.v = .zero }
            game.send(.pin(accepted),to:i)
        } else {
            peer.body.pinned = false;peer.nextDig = elapsed+0.9
        }
    }
    private func transmit() {
        let actors = pack.map { pet in
            let b = pet.body
            return ActorState(x:b.p.x,y:b.p.y,dx:b.v.dx,dy:b.v.dy,hat:pet.hat,hidden:pet.root.isHidden,pinned:b.pinned,score:pet.points,gate:pet.gate.progress,storm:pet.storm,surge:pet.drive.surgeUntil>elapsed)
        }
        game.send(.frame(time:elapsed,actors:actors,drops:loot.map(\.drop),broken:Array(broken)))
    }
    func sync(_ time:Double,_ actors:[ActorState],_ drops:[StreetDrop],_ crates:[Int]) {
        broken = Set(crates)
        let first = remoteFrame.isEmpty
        lastSync = time;elapsed = time;remoteFrame = actors
        for (i,state) in actors.enumerated() {
            let pet = pack[i]
            if pet.hat != state.hat { pet.equip(state.hat) }
            pet.root.isHidden = state.hidden
            pet.respawn = state.hidden ? 1:0;pet.points = state.score;pet.gate.progress = state.gate;pet.storm = state.storm
            if state.surge { pet.streak = 0xd1ff46 }
            pet.body.pinned = state.pinned
            pet.body.v = CGVector(dx:state.dx,dy:state.dy)
            if first || hypot(pet.body.p.x-state.x,pet.body.p.y-state.y)>170 {
                pet.body.p = CGPoint(x:state.x,y:state.y)
            }
        }
        for idx in loot.indices.reversed() where !drops.contains(where:{ $0.id == loot[idx].drop.id }) {
            loot[idx].node.removeFromParent();loot.remove(at:idx)
        }
        for drop in drops where !loot.contains(where:{ $0.drop.id == drop.id }) { showDrop(drop,from:drop.point) }
    }
    private func interpolate(_ dt:Double) {
        let f = 1-exp(-27*dt)
        let predict = min(0.075,max(0,elapsed-lastSync))
        for (i,s) in remoteFrame.enumerated() {
            let pet = pack[i]
            pet.body.p.x += (s.x+s.dx*predict-pet.body.p.x)*f
            pet.body.p.y += (s.y+s.dy*predict-pet.body.p.y)*f
        }
    }
}

#if DEBUG && targetEnvironment(simulator)
extension Island {
    private func runPairFixture() {
        if elapsed>1.4 && fixturePhase == 0 {
            hero.body.p = City.center
            hero.hitCount = 5;game.hits = 5;game.claim(3)
            drop(0)
            if let destination = loot.last(where:{$0.drop.owner == 0})?.drop.point {
                pack[1].body.p = destination;pack[1].body.v = .zero
                hero.body.p.x -= 180
            }
            fixturePhase = 1
        } else if elapsed>5 && fixturePhase == 1 && pack[1].cargo == 1 {
            for k in 0...1 {
                pack[k].body.p = Streets.exits[3]
                pack[k].body.p.x += k == 1 ? 33:-33
                pack[k].body.v = .zero
            }
            simulatePair = false
        }
    }
    // Simulator smoke test for mission integration. Run the real verification
    // and bank path. No on-screen gesture drives these actors.
    func prepareMissionFixture() {
        guard !isHome,!game.duo,let m = game.mission else { return }
        nextWave = 12
        for bot in pack.dropFirst(1) {
            bot.body.p = Streets.center(0);bot.target = bot.body.p;bot.plan = 15
        }
        switch m.kind {
        case .daily,.strata,.sakura,.loot:
            hero.body.p = m.site
            requestDig()
            var steps = 0
            while let layer = game.dig,steps<2400 {
                advanceDig(layer.ready ? 0:0.42,1/60)
                steps += 1
            }
        case .crates:
            hero.body.p = objectivePoint(m.center)!
            hero.body.v.dx = 340
            smashCrates()
        case .ram,.courier,.boss,.weekly:
            for _ in 0..<m.goal {
                elapsed += 0.86
                hero.boostUntil = elapsed+0.32
                bump(0,1,0.5,0)
            }
        }
        precondition(game.goalReached && game.finds.count>0 && game.dig == nil)
        hero.body.v = .zero;hero.body.p = Streets.exits[3]
        hero.cargo = game.finds.count;lens.position = hero.body.p
    }
    func prepareFixture() {
        guard !isHome,game.mode.loot else { return }
        game.claim(3);game.claim(4)
        hero.cargo = 2;hero.body.p = Streets.exits[3]
        lens.position = hero.body.p
        for bot in pack.dropFirst(humans) { bot.plan = 10;bot.body.p = City.center;bot.body.p.x += CGFloat(bot.index)*55 }
    }
}
#endif
