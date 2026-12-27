import SwiftUI
import SpriteKit

final class RushDriver: ObservableObject {
    enum Phase { case lobby, countdown, live, paused, finished }
    let game:Game
    @Published private(set) var phase = Phase.lobby
    @Published private(set) var countdown = 3
    @Published private(set) var course = RushCourse.relay
    @Published private(set) var refresh = 0
    private(set) var round = RushRound(.relay,beast:0)
    private(set) var prize:RushBook.Prize?
    private(set) var oldBest = 0
    private(set) var ghost:[Int] = []
    private var remaining = 3.0
    private var day = 0
    private var nextDraw = 0.0
    lazy var stage = RushStage(self)
    var beast:Int { game.book.beast }
    var accent:Color { .hex(course.color) }
    init(_ game:Game) { self.game = game }

    func choose(_ c:RushCourse) {
        guard phase == .lobby else { return }
        course = c;game.touch()
    }
    func start() {
        guard phase == .lobby || phase == .finished,game.foreground else { return }
        if phase == .finished { game.stats.log("rush.replay") }
        day = PlayStats.day(Date())
        round = RushRound(course,beast:beast)
        let best = game.rush.record(course,beast)
        oldBest = best?.score ?? 0;prize = nil
        ghost = game.rush.ghost ? best?.line ?? []:[]
        stage.prepare()
        game.stats.log("rush.start");game.stats.log("rush.track.\(course.rawValue)");game.stats.save()
        game.sound.district([0,4,5][course.rawValue])
        game.sound.setMusic(active:true,playing:true)
        ready()
    }
    private func ready() {
        game.feedback.start();game.feedback.calibrate()
        remaining = 2.4;countdown = 3;nextDraw = 0
        phase = .countdown;stage.speed = 1
        game.sound.play(.click)
    }
    func pause() {
        guard phase == .countdown || phase == .live else { return }
        phase = .paused;stage.speed = 0
        game.feedback.stop()
        game.sound.setMusic(active:game.foreground,playing:false)
    }
    func resume() {
        guard phase == .paused,game.foreground else { return }
        game.sound.setMusic(active:true,playing:true)
        ready()
    }
    func leave() {
        if phase != .finished && phase != .lobby { game.stats.log("rush.abandon") }
        game.stats.save()
        phase = .lobby;game.feedback.stop()
        game.sound.setMusic(active:game.foreground,playing:false)
        game.sound.district(0)
    }
    func tick(_ dt:Double) {
        guard (phase == .countdown || phase == .live),game.foreground,dt>0 else { return }
        let input = game.feedback.sample()
        if phase == .countdown {
            remaining -= min(dt,0.1)
            let number = max(0,Int(ceil(remaining/0.8)))
            if number != countdown {
                countdown = number;game.feedback.click(suppressInput:false)
                game.sound.play(number == 0 ? .enter:.click)
            }
            if remaining<=0 { phase = .live }
            return
        }
        var tilt = input.tilt
        #if DEBUG && targetEnvironment(simulator)
        if Self.pilot { tilt = round.testTilt() }
        #endif
        game.stats.frame(dt)
        let cues = round.advance(dt:dt,tilt:tilt,flick:input.impulse)
        stage.paint(round,cues:cues)
        if !round.ended {
            if round.time >= nextDraw || !cues.isEmpty { refresh += 1;nextDraw = round.time+0.065 }
            return
        }
        phase = .finished
        var book = game.rush
        prize = book.finish(&round,day:day)
        book.save();game.rush = book
        game.stats.log("rush.finish");game.stats.log("rush.targets",by:round.hits)
        if course.stars(round.score)>0 { game.stats.log("rush.medal") }
        game.stats.save()
        game.sound.setMusic(active:true,playing:false)
        if course.stars(round.score)>0 { game.feedback.success();game.sound.play(.win) }
        else { game.sound.play(.gate) }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.6) { [weak self] in
            if let self,self.phase == .finished { self.game.feedback.stop() }
        }
    }
    #if DEBUG && targetEnvironment(simulator)
    private static let pilot = CommandLine.arguments.contains("-rushFixture")
    #endif
}

final class RushStage:SKScene {
    private weak var driver:RushDriver?
    private var player:Critter!
    private var shadow:SKSpriteNode?
    private var rings:[SKSpriteNode] = []
    private var dots:[SKSpriteNode] = []
    private let stopGauge = SKShapeNode()
    private var last = 0.0
    private var oldTarget = -1
    private var reduce = false
    init(_ driver:RushDriver) {
        self.driver = driver
        super.init(size:RushRound.size)
        scaleMode = .aspectFit;backgroundColor = UIColor(rgb:Art.ink)
        isUserInteractionEnabled = false
    }
    required init?(coder:NSCoder) { fatalError() }
    func prepare() {
        guard let driver else { return }
        removeAllChildren();removeAllActions()
        rings = [];dots = [];last = 0;oldTarget = -1;shadow = nil
        reduce = UIAccessibility.isReduceMotionEnabled
        let course = driver.course, game = driver.game
        let image = SKSpriteNode.pixel(RushArt.floor(course),width:size.width)
        image.position = .init(x:size.width/2,y:size.height/2);image.zPosition = -10;addChild(image)
        let b = game.book
        let pet = Critter(b.beast,at:RushRound.start,width:43,item:nil)
        pet.piece = b.equipped;pet.equip(b.equipped.style)
        pet.customize(b.badge?.style,trail:game.equippedTrail,reduce:reduce)
        player = pet;addChild(pet.root)
        if !driver.ghost.isEmpty {
            let g = SKSpriteNode.pixel(BeastArt.image(b.beast),width:39)
            g.alpha = 0.32;g.color = UIColor(rgb:0xaa92ff);g.colorBlendFactor = 0.71
            g.blendMode = .add;g.zPosition = 11;g.position = RushRound.start;addChild(g);shadow = g
        }
        if course == .rebound {
            for p in course.route {
                let pin = SKSpriteNode.pixel(RushArt.pin(course,lit:false),width:61)
                pin.zPosition = 4;pin.position = p;addChild(pin);rings.append(pin)
            }
        } else {
            for i in 0..<2 {
                let width:CGFloat = course == .relay ? 74:94
                let pin = SKSpriteNode.pixel(RushArt.pin(course,lit:i==0),width:i==0 ? width:width*0.68)
                pin.zPosition = 4;pin.alpha = i==0 ? 1:0.55;addChild(pin);rings.append(pin)
            }
            for _ in 0..<12 {
                let dot = SKSpriteNode(color:UIColor(rgb:course.color),size:CGSize(width:4,height:4))
                dot.zPosition = 2;addChild(dot);dots.append(dot)
            }
        }
        if course == .precision {
            stopGauge.strokeColor = UIColor(rgb:0x77ff9d);stopGauge.lineWidth = 6;stopGauge.glowWidth = 2
            stopGauge.zPosition = 16;addChild(stopGauge)
        }
        paint(driver.round,cues:[])
    }
    private func indicators(_ r:RushRound) {
        let route = r.course.route
        let point = route[r.target]
        if oldTarget != r.target {
            if r.course == .rebound {
                for (i,pin) in rings.enumerated() {
                    let t = SKTexture(image:RushArt.pin(.rebound,lit:i==r.target))
                    t.filteringMode = .nearest;pin.texture = t
                }
            } else {
                rings[0].position = point;rings[1].position = route[r.next]
                for (i,dot) in dots.enumerated() {
                    let f = CGFloat(i+1)/CGFloat(dots.count+1)
                    let q = route[r.next]
                    dot.position = CGPoint(x:point.x+(q.x-point.x)*f,y:point.y+(q.y-point.y)*f)
                    dot.isHidden = dot.position.distance(point)<47 || dot.position.distance(q)<32
                }
                stopGauge.position = point
            }
            oldTarget = r.target
        }
        if r.course == .precision {
            stopGauge.isHidden = r.hold==0
            if r.hold>0 {
                let path = CGMutablePath()
                path.addArc(center:.zero,radius:46,startAngle:.pi/2,endAngle:.pi/2-r.hold*2 * .pi,clockwise:true)
                stopGauge.path = path
            }
        }
        if r.course != .rebound {
            rings[0].setScale(reduce ? 1:1+0.04*sin(r.time*5))
            for (i,dot) in dots.enumerated() where !dot.isHidden {
                dot.alpha = reduce ? 0.7:0.55+0.34*cos(r.time*7-Double(i))
            }
        } else {
            for (i,pin) in rings.enumerated() { pin.alpha = i == r.lastBumper ? 0.4:1 }
        }
    }
    func paint(_ r:RushRound,cues:[RushRound.Cue]) {
        guard let driver else { return }
        let game = driver.game, t = r.time
        indicators(r)
        if let shadow,let p = RushRound.replay(driver.ghost,at:t) { shadow.position = p }
        for cue in cues {
            switch cue {
            case let .score(points,p):
                game.feedback.combo(r.chain);game.sound.play(.combo)
                award(points,p,r.course.color)
                player.acting.play(.surprise,at:t)
            case let .flick(power,boost):
                player.boostUntil = t+0.34;player.streak = Flick(power).color
                if power<0.44 { player.hopStart = t }
                if boost { game.feedback.overdrive();game.sound.play(.overdrive) }
                else { game.feedback.dash(power);game.sound.play(.dash) }
            case .brake:game.feedback.brake();game.sound.play(.brake)
            case let .wall(power):
                game.feedback.metal(power*0.57);game.sound.play(.clang);player.until = t+0.08
            case let .knock(power,i):
                player.until = t+0.12
                if !reduce { rings[i].run(.sequence([.scale(to:0.8,duration:0.06),.scale(to:1,duration:0.12)])) }
                if !cues.contains(where:{ if case .score = $0 { return true };return false }) {
                    game.feedback.impact(power);game.sound.play(.bonk)
                }
            }
        }
        player.body = r.body;player.animate(t,home:false,reduce:reduce)
        if !reduce { player.afterimage(t,in:self) }
    }
    private func award(_ points:Int,_ p:CGPoint,_ hue:UInt32) {
        let label = SKLabelNode(fontNamed:"Menlo-Bold")
        label.text = "+\(points)";label.fontSize = 19;label.fontColor = UIColor(rgb:0xfffc78)
        label.zPosition = 40;label.position = .init(x:p.x,y:p.y+28)
        addChild(label)
        label.run(.sequence([.group([.moveBy(x:0,y:reduce ? 0:25,duration:0.5),.fadeOut(withDuration:0.63)]),.removeFromParent()]))
        guard !reduce else { return }
        for i in 0..<12 {
            let angle = CGFloat(i) * .pi/6
            let star = SKSpriteNode(color:UIColor(rgb:i%2==0 ? hue:0xfff991),size:CGSize(width:5,height:5))
            star.position = p;star.zPosition = 29;addChild(star)
            let distance:CGFloat = i%2==0 ? 57:39
            star.run(.sequence([.group([.moveBy(x:cos(angle)*distance,y:sin(angle)*distance,duration:0.32),.scale(to:0,duration:0.37)]),.removeFromParent()]))
        }
    }
    override func update(_ currentTime:TimeInterval) {
        let dt = last == 0 ? 0:currentTime-last
        last = currentTime;driver?.tick(dt)
    }
}
