import Foundation

/// A mission freezes its calendar key at entry, including across midnight.
struct Mission:Equatable,Identifiable {
    enum Kind:Int,CaseIterable { case loot, courier, strata, ram, crates, sakura, boss, daily, weekly }
    let kind:Kind
    let token:Int
    var id:Int { kind.rawValue }
    init(_ kind:Kind,at date:Date = Date()) {
        self.kind = kind
        let day = Int(floor(date.timeIntervalSince1970 / 86400))
        token = kind == .daily ? day : kind == .weekly ? (day+3)/7 : kind.rawValue
    }
    var seed:Int { (max(0,token) * 137 + 17*id + 29) % 239 }
    var tile:Int {
        if kind == .daily { return [9,10,15,16,18,19,22,24,26,30,32,37,38,39][seed%14] }
        if kind == .weekly { return [10,16,18,22,24,26,30,32,38][seed%9] }
        return [24,30,26,32,16,22,18][id]
    }
    var center:CGPoint { Streets.center(tile) }
    var district:Int { City.district(center) }
    var giant:Bool { kind == .boss || kind == .weekly }
    var pattern:Titan.Pattern { kind == .weekly ? [.twin,.intercept,.orbit][max(0,token)%3]:.straight }
    var quarry:Bool { giant || kind == .courier }
    var excavation:Bool { [.daily,.strata,.sakura].contains(kind) }
    var site:CGPoint {
        if kind == .daily {
            let x = CGFloat(seed%2 == 0 ? 1 : -1), y = CGFloat((seed/2)%2 == 0 ? 1 : -1)
            return CGPoint(x:center.x+x*CGFloat(150+seed%100),y:center.y+y*16)
        }
        return center
    }
    var goal:Int { [1,2,3,3,1,2,4,3,6][id] }
    var reward:Int { [5,6,7,8,9,10,16,6,18][id] }
    var title:String {
        if kind == .daily { return L("每日藏宝图","Daily map","今日の宝の地図","每日藏寶圖") }
        if kind == .weekly { return L("每周巨兽","Weekly titan","今週の巨獣","每週巨獸") }
        return "0\(id+1)  "+City.names[district]
    }
    var objective:String {
        switch kind {
        case .loot: return L("取得一件战利品","Collect a find","宝を入手","取得一件戰利品")
        case .courier: return L("撞击金环信使","Bump the gold courier","金の配達員に体当たり","撞擊金環信使")
        case .strata,.daily,.sakura: return L("紫星处逐层挖掘","Dig layers at the star","星印で層を掘る","紫星處逐層挖掘")
        case .ram: return L("主动撞击对手","Ram rivals","相手に体当たり","主動撞擊對手")
        case .crates: return L("冲碎补给箱","Smash a crate","補給箱を壊す","衝碎補給箱")
        case .boss,.weekly: return L("冲撞或引巨兽撞墙","Ram or bait into walls","突進か壁で装甲を破る","衝撞或引巨獸撞牆")
        }
    }
    var detail:String {
        switch kind {
        case .loot: return L("原地轻摇挖宝，双震停手。也可撞击对手再靠近掉落物。","Dig here and stop at the double buzz, or bump a rival and pick up the drop.","その場で発掘し、振動が2回来たら止めよう。敵の落とし物でもOK。","原地輕搖挖寶，雙震停手。也可撞擊對手再靠近掉落物。")
        case .courier: return L("跟住金环信使。它会绕行躲避，等它转向时冲刺。","Follow the gold ring. Dash when the courier turns.","金の輪を追い、配達員が曲がる瞬間にダッシュ。","跟住金環信使。等牠轉向時衝刺。")
        case .strata,.daily,.sakura: return L("在紫星圈内固定。每层都要双震停手，换层后再轻摇。","Dig inside the violet ring. Pause at each double buzz, then shake gently for the next layer.","紫の輪で発掘。各層で2回振動したら止め、次の層でまた軽く振ろう。","在紫星圈內固定。每層都要雙震停手，換層後再輕搖。")
        case .ram: return L("借助横风从侧面撞击。自己速度太慢不会计数。","Use crosswinds. Hit faster than your rival to score.","横風に乗って、相手より速く体当たり。","借助側風撞擊。自己速度太慢不會計數。")
        case .crates: return L("瞄准黄箭头指向的箱子，短促快摇加速撞碎。","Follow the gold arrow. Shake briefly to dash through a crate.","金の矢印を追い、短く振って箱に突進。","瞄準黃箭頭指向的箱子，短促快搖加速撞碎。")
        case .weekly: return pattern.instruction
        case .boss: return L("巨兽「伏特王」亮红线后会直冲。诱它撞墙或冲刺破甲，半血后会加速。","Volt King charges along the red line. Dodge near a wall or dash into its armor. It speeds up at half health.","赤い線に沿って突進するボルト王。壁に誘うかダッシュで攻撃。体力が半分になると加速。","巨獸「伏特王」亮紅線後會直衝。誘牠撞牆或衝刺破甲，半血後會加速。")
        }
    }
}

struct JourneyProgress:Codable,Equatable {
    var cleared = 0, lastDaily = -1, lastWeekly = -1
    var days = 0, titans = 0, perfectDigs = 0, soloRuns = 0
    func open(_ mission:Mission) -> Bool { mission.id>=7 || mission.id<=cleared }
    func completed(_ mission:Mission) -> Bool {
        if mission.kind == .daily { return lastDaily>=mission.token }
        if mission.kind == .weekly { return lastWeekly>=mission.token }
        return cleared>mission.id
    }
    mutating func reward(for mission:Mission?,count:Int,extracted:Bool) -> Int {
        guard let m = mission, extracted,count>=m.goal,open(m),!completed(m) else { return 0 }
        switch m.kind {
        case .daily: lastDaily = m.token; days += 1
        case .weekly: lastWeekly = m.token; titans += 1
        default: cleared = min(7,cleared+1)
        }
        return m.reward
    }
    static func load(_ defaults:UserDefaults = .standard) -> Self {
        if let data = defaults.data(forKey:"journey.1"),let progress = try? JSONDecoder().decode(Self.self,from:data) { return progress }
        // Existing solo players keep the experience they have already earned.
        var fresh = Self()
        if let data = defaults.data(forKey:"book.v2"),
           let object = try? JSONSerialization.jsonObject(with:data) as? [String:Any] {
            fresh.soloRuns = min(3,object["rounds"] as? Int ?? 0)
        }
        return fresh
    }
    func save(_ defaults:UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data,forKey:"journey.1") }
    }
}

// No dependence on frame rate or touch input. The giant commits to the displayed
// heading before each charge, so players can sidestep to exploit walls.
struct Titan {
    enum Phase { case follow, telegraph, charge, stunned }
    enum Pattern:CaseIterable {
        case straight,twin,intercept,orbit
        var color:UInt32 {
            switch self {
            case .straight: return 0x652689
            case .twin: return 0x9e2052
            case .intercept: return 0x12569e
            case .orbit: return 0x108378
            }
        }
        var instruction:String {
            switch self {
            case .straight: return L("红线预警 · 侧闪引它撞墙","Dodge the red line near a wall","赤い線を壁際で避けよう","紅線預警 · 側閃引牠撞牆")
            case .twin: return L("双冲 · 第一击落空后再次蓄力。引它撞墙可中断连冲。","Double dash · dodge twice. Bait a wall hit to stop the second charge.","二連突進・続けて2回よけよう。壁に誘えば2回目を止められる。","雙衝 · 第一擊落空後再次蓄力。引牠撞牆可中斷連衝。")
            case .intercept: return L("预判 · 伏特王会瞄准你的前方。红线出现后立刻急刹。","Intercept · it aims ahead of you. Brake when the red line appears.","先読み・進行方向を狙う。赤い線が出たら急停止。","預判 · 伏特王會瞄準你的前方。紅線出現後立刻急煞。")
            case .orbit: return L("绕行 · 伏特王会交替从两侧切入。看准红线再侧闪。","Flank · it circles on alternating sides. Sidestep when the red line appears.","回り込み・左右交互に接近。赤い線が出たら横によけよう。","繞行 · 伏特王會交替從兩側切入。看準紅線再側閃。")
            }
        }
    }
    let pattern:Pattern
    var phase = Phase.follow
    var until = 3.0
    var aim = CGVector(dx:0,dy:-1)
    private(set) var second = false
    private var side:CGFloat = 1
    init(pattern:Pattern = .straight) { self.pattern = pattern }
    func approach(from p:CGPoint,towards q:CGPoint) -> CGVector {
        let d = max(1,p.distance(q)),x = (q.x-p.x)/d,y = (q.y-p.y)/d
        guard pattern == .orbit,d<510 else { return CGVector(dx:300*x,dy:300*y) }
        let pull = max(-125,min(300,(d-195)*2.2))
        return .init(dx:pull*x-280*y*side,dy:pull*y+280*x*side)
    }
    mutating func advance(time:Double,from p:CGPoint,towards q:CGPoint,enraged:Bool,velocity:CGVector = .zero) -> Bool {
        guard time>=until else { return false }
        switch phase {
        case .follow:
            lock(time,from:p,to:q,velocity:velocity,enraged:enraged)
        case .telegraph:
            phase = .charge;until = time+0.87;return true
        case .charge:
            if pattern == .twin && !second {
                second = true
                lock(time,from:p,to:q,velocity:.zero,enraged:enraged)
            } else { stun(time) }
        case .stunned:
            phase = .follow;side *= -1;until = time+(enraged ? 1.4:2.2)
        }
        return false
    }
    private mutating func lock(_ time:Double,from p:CGPoint,to q:CGPoint,velocity:CGVector,enraged:Bool) {
        let lead:CGFloat = pattern == .intercept ? min(0.55,145/max(1,hypot(velocity.dx,velocity.dy))):0
        let dx = q.x+velocity.dx*lead-p.x,dy = q.y+velocity.dy*lead-p.y
        let r = hypot(dx,dy)
        if r>0.01 { aim = CGVector(dx:dx/r,dy:dy/r) }
        phase = .telegraph;until = time+(second ? 0.82:enraged ? 0.82:1.12)
    }
    mutating func stun(_ time:Double) { phase = .stunned;second = false;until = time+1.4 }
}
