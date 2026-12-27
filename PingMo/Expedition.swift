import Foundation
import CoreGraphics

enum Species {
    static var names:[String] { [L("橘猫","Momo","モモ","橘貓"),L("青蛙","Poko","ポコ","青蛙"),L("兔子","Zip","ジップ","兔子"),L("小鸡","Pip","ピップ","小雞"),L("水螈","Lulu","ルル","水螈"),L("机械熊","Bolt","ボルト","機械熊")] }
    static var traits:[String] { [L("均衡稳定，容易控制落点","Balanced and easy to steer","安定した着地が得意","穩定均衡，容易控制落點"),L("碰撞后回弹更强","Extra bounce on impact","衝突で強く跳ね返る","碰撞後回彈更強"),L("起步快，冲刺间隔短","Quick starts and rapid dashes","スタートと連続ダッシュに強い","起步快，衝刺間隔短"),L("轻巧灵活，转向刹停快","Tight turns and quick stops","小回りと急ブレーキが得意","輕巧靈活，轉向煞停快"),L("低阻力，擅长长距离漂移","Glides around long corners","長いドリフトが得意","低阻力，擅長長距離漂移"),L("重装低速，擅长正面冲撞","Slow, heavy and hits hard","重い体で正面突破","重裝低速，擅長正面衝撞")] }
    static let mass:[CGFloat] = [1.12,1.03,0.94,0.76,1.02,1.60]
    static let thrust:[CGFloat] = [890,844,1090,980,740,756]
    static let grip:[CGFloat] = [1.56,1.21,1.74,2.34,0.58,1.55]
    static let dash:[CGFloat] = [1,1.02,1.11,0.94,0.97,0.91]
    static let rhythm = [4.25,2.8,5.7,7.0,3.2,2.15]
}

enum Mode:Int,Codable,CaseIterable {
    case raid, pairs, rumble, survival
    var title:String { [L("寻宝撤离","Loot Run","宝探し","尋寶撤離"),L("双人组队","Duos","ペア戦","雙人組隊"),L("自由混战","Brawl","乱闘","自由混戰"),L("末圈生存","Survival","サバイバル","末圈生存")][rawValue] }
    var duration:Int { [150,150,90,120][rawValue] }
    var loot:Bool { self == .raid || self == .pairs }
    var detail:String {
        switch self {
        case .raid: return L("挖宝或碰撞夺宝，带着收获在绿色出口守住 3 秒。","Dig or bump for loot. Bring it to a green exit and hold for 3s.","掘るかぶつかって宝を入手し、緑の出口で3秒キープ。","挖寶或碰撞奪寶，帶著收穫在綠色出口守住 3 秒。")
        case .pairs: return L("每两人一队，队友互不撞击。两人同进出口只需 1.5 秒，分别带出各自的收获。","Teammates never collide. Each needs loot. Leave together in 1.5s at the same exit.","味方同士は衝突しません。各自が宝を持ち、同じ出口で1.5秒キープ。","隊友互不撞擊。各自帶上戰利品，兩人同進出口只需 1.5 秒。")
        case .rumble: return L("主动撞击得分，重击加分，坠落后重生。倒计时结束时比分最高者获胜。","Ram rivals for points. Hard hits score more. Respawn after falls. High score wins.","体当たりで得点。強打でボーナス。落ちても復活。最高得点で勝利。","主動撞擊得分，重擊加分，墜落後重生。倒數結束時最高分獲勝。")
        case .survival: return L("红圈持续收缩，在圈外连续停留 3 秒会被淘汰。留到最后一只获胜。","Stay in the shrinking red ring. Three seconds outside knocks you out. Last one wins.","縮む赤い円の外に3秒いると脱落。最後まで残れば勝利。","紅圈持續縮小，在圈外連續停留 3 秒會被淘汰。留到最後獲勝。")
        }
    }
    var risk:String {
        loot ? L("佩戴的饰品可能被撞落，未捡回就会失去。未撤离只保留本局最珍贵的 1 件收获。","Gear can drop on impact. Retrieve it or lose it. Your best new find is insured.","装備はぶつかると落ちることがあります。回収しないと失います。最高レアの戦利品1個は保証。","佩戴的飾品可能被撞落，未撿回就會失去。未撤離只保留最珍貴的 1 件。") : L("竞技模式锁定饰品，无掉落和挖掘。","Gear stays safe. No drops or digging.","装備は安全。ドロップと発掘は無効。","競技模式鎖定飾品，無掉落和挖掘。")
    }
}

enum Ending:String,Codable {
    case extracted, water, leave, offline, timeout, winner, defeated, storm
    var won:Bool { self == .extracted || self == .winner }
    var title:String {
        switch self {
        case .extracted: return L("撤离成功","Extracted!","脱出成功！","撤離成功")
        case .water: return L("掉下平台了","Over the edge","場外に落下","掉下平台了")
        case .leave: return L("提前返航","Back early","途中帰還","提前返航")
        case .offline: return L("联机中断","Disconnected","切断されました","連線中斷")
        case .timeout: return L("错过撤离","Out of time","時間切れ","錯過撤離")
        case .winner: return L("夺得冠军","Champion!","優勝！","奪得冠軍")
        case .defeated: return L("对战结束","Match over","対戦終了","對戰結束")
        case .storm: return L("被风暴吞没","Lost in the storm","嵐に飲まれた","被風暴吞沒")
        }
    }
}

struct Career:Codable {
    var month = currentMonth
    var points = 0, wins = 0, games = 0, best = 0, saves = 0
    static var currentMonth:Int {
        let c = Calendar(identifier:.gregorian), now = Date()
        return c.component(.year,from:now)*100+c.component(.month,from:now)
    }
    var title:String { [L("街头新星","Rookie","ルーキー","街頭新星"),L("电光骑手","Rider","ライダー","電光騎手"),L("霓虹猎手","Hunter","ハンター","霓虹獵手"),L("夜城传说","Legend","レジェンド","夜城傳說")][min(points/50,3)] }
    mutating func record(_ end:Ending, hits:Int, saved:Int, score:Int) -> Int {
        if month != Self.currentMonth { self = Career() }
        let gain:Int
        switch end {
        case .leave, .offline: return 0
        case .extracted, .winner: gain = 12 + min(8,saved*2+score/5+hits/5)
        default: gain = min(6,hits/3+saved+score/4)
        }
        games += 1; points += gain; wins += end.won ? 1:0
        best = max(best,score); saves += saved
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data,forKey:"city.season") }
        return gain
    }
    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey:"city.season"),
              let value = try? JSONDecoder().decode(Career.self,from:data),
              value.month == currentMonth else { return Career() }
        return value
    }
}

extension CGPoint {
    func distance(_ p:CGPoint) -> CGFloat { hypot(p.x-x,p.y-y) }
}

enum Streets {
    static var effects:[String] { [L("补给箱密集","More crates","箱が多い","補給箱密集"),L("稀有率高 · 易掉落","Rare gear, high risk","レア多め・紛失注意","稀有率高 · 易掉落"),L("电磁干扰","Interference","電波障害","電磁干擾"),L("高空横风 · 易坠落","Crosswinds","横風注意","高空側風 · 易墜落"),L("横向传送带","Conveyor belts","ベルトコンベア","橫向輸送帶"),L("限定花饰","Blossom loot","限定の花飾り","限定花飾"),L("周期冲击波","Shockwaves","衝撃波","週期衝擊波")] }
    static func center(_ i:Int) -> CGPoint {
        .init(x:CGFloat(i%7)*City.tile+320,y:CGFloat(i/7)*City.tile+320)
    }
    static func tile(_ p:CGPoint) -> Int {
        max(0,min(6,Int(p.x/City.tile)))+7*max(0,min(6,Int(p.y/City.tile)))
    }
    static let exits = [2,6,8,12,14,17,23,25,27,31,36,40,42,46].map(center)
    static func closest(_ p:CGPoint) -> CGPoint {
        exits.min { $0.distance(p)<$1.distance(p) }!
    }
    static let gateRadius:CGFloat = 85
    static let crates:[CGPoint] = (0..<49).flatMap { i -> [CGPoint] in
        let p = center(i)
        let a = CGPoint(x:p.x+CGFloat(i%2 == 0 ? 181 : -181),y:p.y-26)
        return City.district(p) == 0 ? [a,CGPoint(x:p.x-28,y:p.y+218)] : [a]
    }
    static func radius(_ t:Double) -> CGFloat {
        let u = min(1,max(0,(t-7)/110))
        return 68 + 2960*pow(1-u,1.68)
    }
    static func pulse(_ t:Double,_ tile:Int) -> Double { (t+Double(tile%5)).truncatingRemainder(dividingBy:9) }
    struct Event {
        let time:Double, seed:Int
        var sky:Int { (Int(time/25)+seed)%3 }
        var phase:Double { time.truncatingRemainder(dividingBy:32) }
        var slot:Int { Int(time/32) }
        var blackoutStart:Double { 23+Double((seed*11+slot*17+seed*slot)%6) }
        var blackout:Bool { phase>=blackoutStart && phase<blackoutStart+3.6 }
        var treasure:CGPoint? {
            guard (6..<23).contains(phase) else { return nil }
            return center([16,18,30,32,22,26,10,38][(seed+slot*3)%8])
        }
        func bonus(_ p:CGPoint) -> Double {
            if let treasure,treasure.distance(p)<170 { return 0.72 }
            return City.district(p) == 1 ? 0.34 : 0
        }
    }
}

struct Excavation {
    let target:Double
    let grade:Int
    let style:Int
    let blind:Bool
    let ground:Int
    var progress = 0.0, quiet = 0.0, duration = 0.0, heat = 0.0
    var width:Double { 0.23-Double(grade)*0.022+(blind ? 0.025 : 0) }
    var ready:Bool { progress >= target && progress <= target+width }
    var proximity:Double { ready ? 1 : min(0.91,progress/target*0.91) }
    var material:Int {
        if grade>=2 && proximity>0.68 { return 4 }
        if progress < target*0.25 { return 0 }
        if progress < target*0.57 { return 1 }
        return ground
    }
    var stratum:String { [L("泥土","Soil","土","泥土"),L("砂石","Gravel","砂利","砂石"),L("金属","Metal","金属","金屬"),L("水晶","Crystal","水晶","水晶"),L("心跳","Pulse","鼓動","心跳")][material] }
    enum Result { case digging, found, tooFar, damaged, timeout }
    mutating func update(strength:Double,dt:Double) -> Result {
        duration += dt
        if strength>=0.14 {
            quiet = 0
            let drag = [1,0.97,0.84,0.9,0.93][material]
            progress += dt*(0.15+min(1,strength)*0.218)*drag
            if grade>=2 && strength>0.82 { heat += dt*(strength-0.75)*5.8 }
            else { heat = max(0,heat-dt*0.6) }
        } else {
            heat = max(0,heat-dt*1.4);quiet += dt
            if ready && quiet>=0.31 { return .found }
        }
        if heat>=1 { return .damaged }
        if progress>target+width { return .tooFar }
        return duration>13 ? .timeout : .digging
    }
}

struct Drive {
    private(set) var chain = 0
    private(set) var surgeUntil = 0.0
    private var cooldown = 0.0, last = -3.0
    mutating func burst(_ p:CGFloat,at time:Double) -> Bool {
        guard p>=0.51,time>=cooldown else { chain = 0;return false }
        chain = time-last<0.67 ? chain+1 : 1
        last = time
        guard chain>=3 else { return false }
        surgeUntil = time+1.55; cooldown = time+4; chain = 0
        return true
    }
}

struct Evacuation {
    var progress = 0.0
    mutating func tick(inside:Bool,interrupted:Bool,assisted:Bool,dt:Double) -> Bool {
        guard inside,!interrupted else { progress = 0;return false }
        progress = min(1,progress+dt/(assisted ? 1.5 : 3))
        if progress>=1-1e-9 { progress = 1 }
        return progress>=1
    }
}
