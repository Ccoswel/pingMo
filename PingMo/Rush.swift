import Foundation
import CoreGraphics

enum RushCourse:Int,CaseIterable {
    case relay, rebound, precision
    var title:String {
        switch self {
        case .relay:return L("追光","Relay","光を追え","追光")
        case .rebound:return L("弹球","Pinball","ピンボール","彈球")
        case .precision:return L("定点","Brake","急停止","定點")
        }
    }
    var hint:String {
        switch self {
        case .relay:return L("穿过亮环，沿虚线追下一环。","Cross the lit ring. Follow the dots to the next.","光る輪をくぐり、点線を追おう。","穿過亮環，沿虛線追下一環。")
        case .rebound:return L("撞亮弹簧，换目标连击。金色双倍。","Hit different bumpers. Gold scores double.","別のバンパーへ連続で体当たり。金は2倍。","撞亮彈簧，換目標連擊。金色雙倍。")
        case .precision:return L("反向倾斜刹车，在亮环内停稳半秒。","Tilt back to brake. Hold in the ring for 0.5s.","逆に傾けてブレーキ。輪の中で0.5秒停止。","反向傾斜煞車，在亮環內停穩半秒。")
        }
    }
    var color:UInt32 { [0x35fcec,0xff71bb,0xffbd40][rawValue] }
    var thresholds:[Int] { [[40,140,285],[50,170,345],[30,95,190]][rawValue] }
    var window:Double { [2.5,2.1,3.8][rawValue] }
    var route:[CGPoint] {
        switch self {
        case .relay: return Self.gates
        case .rebound: return Self.bumpers
        case .precision: return Self.stops
        }
    }
    private static let gates = [(177,179),(87,272),(147,369),(263,310),(275,145),(157,97),(78,164),(195,259),(269,363),(101,364),(135,212),(251,118)].map { CGPoint(x:$0.0,y:$0.1) }
    private static let bumpers = [(180,235),(82,143),(270,339),(90,339),(278,143)].map { CGPoint(x:$0.0,y:$0.1) }
    private static let stops = [(180,195),(83,320),(267,345),(222,144),(82,110),(185,275),(276,199),(132,360),(92,225),(255,98)].map { CGPoint(x:$0.0,y:$0.1) }
    func stars(_ score:Int) -> Int { thresholds.filter { $0 <= score }.count }
}

/// All three events run on a 120 Hz simulation. Only inertial input reaches this layer.
struct RushRound {
    static let size = CGSize(width:360,height:484)
    static let floor = CGRect(x:23,y:25,width:314,height:402)
    static let frequency = 120
    static let limit = 30*frequency
    static let start = CGPoint(x:180,y:78)
    let course:RushCourse
    let beast:Int
    private(set) var body:Physics.Body
    private(set) var frames = 0
    private(set) var score = 0, chain = 0, bestChain = 0, hits = 0, target = 0
    private(set) var hold = 0.0
    private(set) var trajectory:[Int] = []
    private(set) var lastScore = -5.0
    private var bank = 0.0
    private var lastBrake = -1.0, lastFlick = -1.0, lastWall = -1.0
    private(set) var lastBumper = -1
    private var pending = CGVector.zero
    private var drive = Drive()
    var time:Double { Double(frames)/Double(Self.frequency) }
    fileprivate var settled = false
    var ended:Bool { frames == Self.limit }
    var remaining:Double { 30-time }
    var next:Int { (target+1)%course.route.count }
    var chainLife:Double { max(0,1-(time-lastScore)/course.window) }
    var speed:CGFloat { hypot(body.v.dx,body.v.dy) }
    var radius:CGFloat { course == .precision ? 42:32 }
    var inside:Bool { body.p.distance(course.route[target]) < radius }
    enum Cue {
        case score(Int,CGPoint), wall(CGFloat), flick(CGFloat,Bool), brake, knock(CGFloat,Int)
    }
    init(_ course:RushCourse,beast:Int) {
        self.course = course; self.beast = beast
        body = .init(p:Self.start,v:.zero,radius:17,mass:Species.mass[beast])
        trajectory = [Self.pack(body.p)]
    }
    mutating func advance(dt:Double,tilt:CGVector,flick:CGVector) -> [Cue] {
        guard !ended,dt.isFinite,dt>0,tilt.dx.isFinite,tilt.dy.isFinite,flick.dx.isFinite,flick.dy.isFinite else { return [] }
        var cues:[Cue] = []
        if flick != .zero { pending = flick }
        let slice = 1/Double(Self.frequency)
        bank += min(0.2,dt)
        while bank+1e-10>=slice && !ended {
            bank -= slice; frames += 1
            step(tilt,slice,&cues)
            // One quantized playfield position per 0.1 seconds. No sensor values.
            if frames.isMultiple(of:12) { trajectory.append(Self.pack(body.p)) }
        }
        return cues
    }
    private mutating func step(_ tilt:CGVector,_ dt:Double,_ cues:inout [Cue]) {
        let t = time
        if pending != .zero && t-lastFlick >= (beast == 2 ? 0.13:0.18) {
            let p = min(1,hypot(pending.dx,pending.dy))
            let kick = Flick(p).velocity(pending)
            let surge = drive.burst(p,at:t)
            let k = Species.dash[beast]*(drive.surgeUntil>t ? 1.25:1)
            body.v = .init(dx:body.v.dx*0.4+kick.dx*k,dy:body.v.dy*0.4+kick.dy*k)
            lastFlick = t;cues.append(.flick(p,surge))
        }
        pending = .zero
        if t-lastFlick>0.15 && t-lastBrake>0.4 && speed>120 && -(body.v.dx*tilt.dx+body.v.dy*tilt.dy)>speed*0.65 {
            lastBrake = t
            body.v.dx *= 0.23;body.v.dy *= 0.23;cues.append(.brake)
        }
        let grip = t-lastFlick<0.17 ? 0 : Species.grip[beast]
        let thrust = Species.thrust[beast]*(drive.surgeUntil>t ? 1.33:1)
        Physics.advance(&body,acceleration:.init(dx:thrust*tilt.dx-grip*body.v.dx,dy:thrust*tilt.dy-grip*body.v.dy),dt:dt)
        let rect = Self.floor.insetBy(dx:body.radius,dy:body.radius)
        let bounce:CGFloat = beast == 1 ? 0.96:0.73
        var wall:CGFloat = 0
        if body.p.x<rect.minX || body.p.x>rect.maxX {
            body.p.x = max(rect.minX,min(rect.maxX,body.p.x))
            wall = abs(body.v.dx);body.v.dx *= -bounce
        }
        if body.p.y<rect.minY || body.p.y>rect.maxY {
            body.p.y = max(rect.minY,min(rect.maxY,body.p.y))
            wall = max(wall,abs(body.v.dy));body.v.dy *= -bounce
        }
        if wall>93 && t-lastWall>0.2 { lastWall = t;cues.append(.wall(min(1,wall/530))) }
        if chainLife<=0 { chain = 0;lastBumper = -1 }
        switch course {
        case .rebound:
            for (i,p) in course.route.enumerated() {
                var pin = Physics.Body(p:p,v:.zero,radius:24,mass:4,pinned:true)
                guard let power = Physics.collide(&body,&pin),power>0.18 else { continue }
                cues.append(.knock(power,i))
                if i != lastBumper {
                    lastBumper = i
                    award(at:p,bonus:power>0.72 ? 4:0,multiplier:i == target ? 2:1,&cues)
                    target = (i+1)%course.route.count
                }
            }
        case .relay:
            if inside {
                award(at:course.route[target],bonus:speed>320 ? 4:0,multiplier:1,&cues)
                target = next
            }
        case .precision:
            hold = inside && speed<95 ? min(1,hold+dt*2):0
            if hold>=1-1e-9 {
                award(at:course.route[target],bonus:body.p.distance(course.route[target])<16 ? 5:0,multiplier:1,&cues)
                target = next;hold = 0
            }
        }
    }
    private mutating func award(at p:CGPoint,bonus:Int,multiplier:Int,_ cues:inout [Cue]) {
        lastScore = time;hits += 1;chain += 1;bestChain = max(chain,bestChain)
        let value = (10+min(5,chain-1)*2+bonus)*multiplier
        score += value;cues.append(.score(value,p))
    }
    static func pack(_ p:CGPoint) -> Int { Int(p.x.rounded()) + Int(p.y.rounded())*512 }
    static func replay(_ data:[Int],at t:Double) -> CGPoint? {
        guard data.count == 301,t.isFinite else { return nil }
        let f = min(300,max(0,t*10)), i = Int(f),k = f-Double(i)
        let a = data[i], b = data[min(300,i+1)]
        guard (0...248167).contains(a),(0...248167).contains(b) else { return nil }
        return CGPoint(x:Double(a%512)*(1-k)+Double(b%512)*k,y:Double(a/512)*(1-k)+Double(b/512)*k)
    }
}

/// Progress is per animal and per course. Replaying a result cannot re-award a star.
struct RushBook:Codable {
    struct Best:Codable {
        var score:Int
        var chain:Int
        var line:[Int]
    }
    private(set) var best:[Int:Best] = [:]
    private(set) var friendship:[Int:Int] = [:]
    private(set) var ghost = false
    private(set) var attempts = 0
    private(set) var day = -1
    private(set) var medals:Set<Int> = []
    static let levels = [0,10,30,65,110]
    static let key = "rush.book.1"
    func xp(_ beast:Int) -> Int { friendship[beast] ?? 0 }
    func level(_ beast:Int) -> Int { Self.levels.filter { $0<=xp(beast) }.count }
    mutating func bond(_ beast:Int,_ amount:Int) -> Int {
        guard (0..<6).contains(beast),amount>0 else { return 0 }
        let old = xp(beast)
        friendship[beast] = min(Self.levels.last!,old+amount)
        return xp(beast)-old
    }
    func record(_ course:RushCourse,_ beast:Int) -> Best? { best[beast*3+course.rawValue] }
    func stars(_ beast:Int) -> Int { RushCourse.allCases.map { $0.stars(record($0,beast)?.score ?? 0) }.reduce(0,+) }
    var total:Int { (0..<6).map(stars).reduce(0,+) }
    mutating func keepGhost(_ enabled:Bool) {
        ghost = enabled
        if !enabled { for key in Array(best.keys) { best[key]?.line = [] } }
    }
    struct Prize {
        let best:Bool,extra:Int,bond:Int,daily:Bool
    }
    mutating func finish(_ round:inout RushRound,day today:Int) -> Prize? {
        guard round.ended,!round.settled else { return nil }
        round.settled = true
        let c = round.course, b = round.beast, k = b*3+c.rawValue
        attempts += 1
        let old = best[k]?.score ?? 0, improved = round.score>old
        let extra = max(0,c.stars(round.score)-c.stars(old))
        if improved || (ghost && round.score == old && old>0 && best[k]?.line.isEmpty == true) {
            best[k] = Best(score:round.score,chain:round.bestChain,line:ghost ? round.trajectory:[])
        }
        let qualifies = c.stars(round.score)>0
        if today>day { medals.removeAll();day = today }
        let first = qualifies && day == today && !medals.contains(c.rawValue)
        if first { medals.insert(c.rawValue) }
        let gain = bond(b,qualifies ? 2+extra*2+(first ? 3:0):0)
        return Prize(best:improved,extra:extra,bond:gain,daily:first)
    }
    func save(_ defaults:UserDefaults = .standard) {
        if let bytes = try? JSONEncoder().encode(self) { defaults.set(bytes,forKey:Self.key) }
    }
    static func load(_ defaults:UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey:key),
              let book = try? JSONDecoder().decode(Self.self,from:data) else { return Self() }
        return book
    }
}

#if (DEBUG && targetEnvironment(simulator)) || !os(iOS)
// Closed-loop simulation input for tests. Absent from device builds.
extension RushRound {
    func testTilt() -> CGVector {
        let p = course.route[target]
        let damping:CGFloat = course == .precision ? 0.21:0.095
        let x = p.x-body.p.x-damping*body.v.dx
        let y = p.y-body.p.y-damping*body.v.dy
        let f = max(course == .precision ? 47:18,hypot(x,y))
        return .init(dx:x/f,dy:y/f)
    }
}
#endif
