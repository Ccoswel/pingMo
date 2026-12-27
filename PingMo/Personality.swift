import Foundation
import SpriteKit
#if os(iOS)
import SwiftUI
#endif

enum BeastMood: Int,CaseIterable {
    case idle, surprise, charge, dash, impact, recover, danger, victory, dig, rest
}

extension BeastMood {
    /// Shared by the portrait and SpriteKit caches. Four contiguous tiles per pose.
    func tile(_ species:Int,_ frame:Int) -> Int {
        (species * Self.allCases.count + rawValue) * 4 + (frame & 3)
    }

    /// Four poses per cycle. The longer holds let the readable poses land.
    func frame(at time:Double, species:Int, reduced:Bool = false) -> Int {
        if reduced { return self == .idle ? 0 : 2 }
        let t = time.isFinite ? max(0,min(time,1e12)) : 0
        switch self {
        case .idle:
            let period = [3.6,3.3,2.9,2.4,4.2,4.7][min(5,max(0,species))]
            let step = t.truncatingRemainder(dividingBy:period)
            if step < period-0.98 { return 0 }
            if step < period-0.69 { return 1 }
            if step < period-0.13 { return 2 }
            return 3
        case .charge: return min(3,Int(t/0.027))
        case .impact: return min(3,Int(t/0.034))
        case .recover: return min(3,Int(t/0.062))
        case .dash: return Int(t/0.060) & 3
        case .surprise: return min(3,Int(t/0.19))
        case .victory: return Int(t/0.155) & 3
        case .danger: return Int(t/0.17) & 3
        case .dig: return Int(t/0.108) & 3
        case .rest: return Int(t/0.30) & 3
        }
    }

    /// Slow very short gameplay beats down for the partner cards. A hit resolves
    /// into recovery and a crouch leads into a sprint without a frozen final pose.
    func portrait(at time:Double,species:Int,reduced:Bool) -> (mood:BeastMood,frame:Int) {
        if reduced { return (self,frame(at:0,species:species,reduced:true)) }
        let t = time.isFinite ? max(0,time) : 0
        let beat = t.truncatingRemainder(dividingBy:2.4)
        switch self {
        case .charge,.impact:
            if beat < 0.40 { return (self,Int(beat*10)) }
            if beat < 0.96 { return (self == .impact ? .recover:.dash,min(3,Int((beat-0.40)/0.14))) }
        case .recover,.surprise:
            if beat < 0.92 { return (self,min(3,Int(beat/0.21))) }
        case .dash:
            // Sampling the 60 ms gameplay cadence every 80 ms skips a pose.
            return (.dash,Int(beat/0.12) & 3)
        default:
            return (self,frame(at:t,species:species))
        }
        return (.idle,.zero)
    }
}

struct BeastPerformance {
    let species:Int
    var next:BeastMood?
    var triggered = -10.0
    private var struck = -10.0
    private var launched = -10.0
    private var lastImpact = false, lastDash = false
    private var lastTime = -1.0
    private var lastMotion = 0.0

    init(_ index:Int) { species = (0...5).contains(index) ? index : 0 }
    mutating func play(_ mood:BeastMood,at time:Double) {
        next = mood
        triggered = time
    }

    mutating func sample(_ t:Double, speed:CGFloat, home:Bool, digging:Bool, impact:Bool,
                         dashing:Bool, danger:Bool, reduce:Bool) -> (mood:BeastMood, frame:Int) {
        guard t.isFinite else { return (.idle,0) }
        // Small backwards corrections are normal on a guest's interpolated clock.
        if lastTime - t > 1 { self = BeastPerformance(species) }
        lastTime = t
        if impact && !lastImpact {
            struck = t; launched = -10
            // In the pinball course a hit and a prize can share a frame. Show
            // the contact first, then the prize. An older celebration ends here.
            if triggered < t-0.01 { next = nil }
        }
        if dashing && !lastDash { launched = t }
        lastImpact = impact;lastDash = dashing
        if speed > 30 || digging || dashing || impact || danger { lastMotion = t }
        let hitAge = t-struck, dashAge = t-launched
        let pose:BeastMood, time:Double
        if impact || hitAge < 0.135 {
            pose = .impact; time = hitAge
        } else if danger && !digging {
            pose = .danger;time = t
        } else if let next,t >= triggered,t-triggered < (next == .victory ? 1.7:0.85) {
            pose = next;time = t-triggered
        } else if hitAge < 0.38 {
            pose = .recover;time = hitAge-0.135
        } else if digging {
            pose = .dig;time = t
        } else if dashAge < 0.106 {
            pose = .charge;time = dashAge
        } else if dashing || dashAge < 0.34 || (!home && speed > 340) {
            pose = .dash;time = dashAge-0.106
        } else if t-lastMotion > 4.8 && (t-lastMotion+Double(species)*1.64).truncatingRemainder(dividingBy:10)<1.20 {
            pose = .rest;time = t
        } else {
            pose = .idle;time = t+Double(species)*0.66
        }
        return (pose,pose.frame(at:time,species:species,reduced:reduce))
    }
}

final class Personality {
    // Bounded by 6 species × 10 reactions × 4 frames. No new actions or
    // emitters per hit. The visible actor only needs one extra sprite node.
    private static var bodies = [Int:SKTexture]()
    private static var accents = [Int:SKTexture]()
    private weak var face:SKSpriteNode?
    private let marks = SKSpriteNode()
    private var performance:BeastPerformance
    private var rendered = -1
    private var vertical = false

    init(_ index:Int,face:SKSpriteNode) {
        self.face = face
        performance = BeastPerformance(index)
        marks.size = CGSize(width:face.size.width*1.5,height:face.size.height*1.5)
        marks.zPosition = 0.5
        marks.isHidden = true
        face.addChild(marks)
    }

    func play(_ mood:BeastMood,at time:Double) { performance.play(mood,at:time) }

    func update(_ t:Double,velocity:CGVector,home:Bool,digging:Bool,impact:Bool,
                dashing:Bool,danger:Bool = false,reduce:Bool = false) {
        guard let face else { return }
        let i = performance.species
        let result = performance.sample(t,speed:hypot(velocity.dx,velocity.dy),home:home,digging:digging,
                                        impact:impact,dashing:dashing,danger:danger,reduce:reduce)
        let pose = result.mood, f = result.frame
        let key = pose.tile(i,f)
        let angle:CGFloat
        if pose == .dash && !reduce {
            // With a nearly diagonal tilt, tiny sensor changes shouldn't flip the
            // streaks by 90 degrees on every refresh.
            if abs(velocity.dx)*1.12 < abs(velocity.dy) { vertical = true }
            if abs(velocity.dy)*1.12 < abs(velocity.dx) { vertical = false }
            if vertical { angle = velocity.dy < 0 ? -.pi/2 : .pi/2 }
            else { angle = velocity.dx < 0 ? .pi : 0 }
        } else { angle = 0 }
        if marks.zRotation != angle { marks.zRotation = angle }
        let stamp = key*2 + (reduce ? 1:0)
        guard rendered != stamp else { return }
        rendered = stamp
        if Self.bodies[key] == nil {
            let body = SKTexture(image:BeastArt.expression(i,pose,frame:f))
            body.filteringMode = .nearest
            Self.bodies[key] = body
        }
        face.texture = Self.bodies[key]
        marks.isHidden = reduce || (pose == .idle && f != 2)
        guard !marks.isHidden else { return }
        if Self.accents[key] == nil {
            let mark = SKTexture(image:BeastArt.accent(i,pose,frame:f))
            mark.filteringMode = .nearest
            Self.accents[key] = mark
        }
        marks.texture = Self.accents[key]
    }
}

#if os(iOS)
struct BeastReaction:View {
    let index:Int
    let mood:BeastMood
    let size:CGFloat
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduced
    init(_ index:Int,_ mood:BeastMood,size:CGFloat) {
        self.index = index;self.mood = mood;self.size = size
    }

    var body:some View {
        TimelineView(.animation(minimumInterval:0.08,paused:reduced)) { context in
            let time = context.date.timeIntervalSince(start)
            let (pose,f) = mood.portrait(at:time,species:index,reduced:reduced)
            let up = reduced ? 0 : pose == .victory ? [0,3,5,2][f] : pose == .surprise ? [0,3,2,0][f] : 0
            Image(uiImage:BeastArt.expression(index,pose,frame:f)).interpolation(.none)
                .resizable().frame(width:size,height:size)
                .overlay {
                    if !reduced && (pose != .idle || f == 2) {
                        Image(uiImage:BeastArt.accent(index,pose,frame:f)).interpolation(.none)
                            .resizable().frame(width:size*1.5,height:size*1.5)
                    }
                }.offset(y:-CGFloat(up)*size/64)
        }.frame(width:size,height:size)
            .onChange(of:mood) { _ in start = Date() }
            .onChange(of:index) { _ in start = Date() }
    }
}
#endif


extension Personality {
    /// Short barks for reactions, results and apartment conversations.
    static func line(_ index:Int,_ mood:BeastMood) -> String {
        switch (index,mood) {
        case (0,.idle): return L("跟着我的拍子！","Catch my beat!","リズムに乗って！","跟著我的拍子！")
        case (0,.surprise): return L("这声叮，真好听。","Love that little chime.","いい音がしたね。","這聲叮，真好聽。")
        case (0,.charge): return L("一、二、三……","One, two, three…","いち、に、さん…","一、二、三……")
        case (0,.dash): return L("踩中鼓点！","Right on the beat!","ぴったりだ！","踩中鼓點！")
        case (0,.impact): return L("耳机歪啦！","My headphones!","ヘッドホンが！","耳機歪啦！")
        case (0,.recover): return L("刚才那段重来。","From the top.","もう一度いこう。","剛才那段重來。")
        case (0,.danger): return L("停，换个方向！","Stop! Other way!","待って、逆だ！","停，換個方向！")
        case (0,.victory): return L("再来一首！","Encore!","アンコール！","再來一首！")
        case (0,.dig): return L("听，地下有节拍。","Hear that beat below?","地面からリズムが！","聽，地下有節拍。")
        case (0,.rest): return L("小声一点，喵。","Volume down, meow.","静かにね、にゃ。","小聲一點，喵。")

        case (1,.idle): return L("今天跳多高？","How high today?","今日はどこまで跳ぶ？","今天跳多高？")
        case (1,.surprise): return L("呱！亮晶晶！","Ribbit! So shiny!","ケロッ！キラキラ！","呱！亮晶晶！")
        case (1,.charge): return L("蹲低一点……","Down low…","ぐっとしゃがんで…","蹲低一點……")
        case (1,.dash): return L("弹出去咯！","Boing!","ぴょーん！","彈出去囉！")
        case (1,.impact): return L("咕噜！","Glub!","ぶくっ！","咕嚕！")
        case (1,.recover): return L("弹回来啦！","Back I bounce!","跳ね返った！","彈回來啦！")
        case (1,.danger): return L("往里面跳！","Hop back in!","内側へ跳ぼう！","往裡面跳！")
        case (1,.victory): return L("这一跳，满分！","Perfect landing!","着地は満点！","這一跳，滿分！")
        case (1,.dig): return L("泥里有泡泡。","Bubbles in the mud.","泥にぶくぶく。","泥裡有泡泡。")
        case (1,.rest): return L("借片荷叶躺躺。","Got a lily pad?","ハスの葉でお昼寝。","借片荷葉躺躺。")

        case (2,.idle): return L("等你发令。","On your mark.","合図を待ってるよ。","等你發令。")
        case (2,.surprise): return L("我先看到的！","Spotted it first!","先に見つけた！","我先看到的！")
        case (2,.charge): return L("耳朵收好。","Ears tucked.","耳をたたんで。","耳朵收好。")
        case (2,.dash): return L("别眨眼！","Don’t blink!","瞬き厳禁！","別眨眼！")
        case (2,.impact): return L("刹晚了！","Braked too late!","止まれなかった！","煞晚了！")
        case (2,.recover): return L("热身结束。","Warm-up’s over.","準備運動おわり。","熱身結束。")
        case (2,.danger): return L("急转弯！","Sharp turn!","急カーブ！","急轉彎！")
        case (2,.victory): return L("风都追不上我。","Outran the wind.","風より速かった！","風都追不上我。")
        case (2,.dig): return L("我的耳朵听见了。","My ears caught that.","耳がキャッチしたよ。","我的耳朵聽見了。")
        case (2,.rest): return L("就歇十秒。","Ten-second break.","10秒だけ休憩。","就歇十秒。")

        case (3,.idle): return L("看我这对翅膀！","Check out these wings!","この翼を見て！","看我這對翅膀！")
        case (3,.surprise): return L("比蛋还大！","Bigger than my egg!","卵より大きい！","比蛋還大！")
        case (3,.charge): return L("准备起飞！","Ready for takeoff!","離陸準備！","準備起飛！")
        case (3,.dash): return L("飞起来啦！","I’m flying!","飛んでる！","飛起來啦！")
        case (3,.impact): return L("啾？！","Peep?!","ピヨッ？！","啾？！")
        case (3,.recover): return L("羽毛都在。","Feathers intact.","羽は無事。","羽毛都在。")
        case (3,.danger): return L("先别飞了！","Time to land!","着陸しよう！","先別飛了！")
        case (3,.victory): return L("我真的飞起来了！","I really flew!","ほんとに飛べたよ！","我真的飛起來了！")
        case (3,.dig): return L("啄一下试试。","One little peck.","つついてみよう。","啄一下試試。")
        case (3,.rest): return L("翅膀借你靠。","Rest on my wing.","翼を貸すよ。","翅膀借你靠。")

        case (4,.idle): return L("慢慢漂就好。","Let’s drift a little.","ふわっと行こう。","慢慢漂就好。")
        case (4,.surprise): return L("送给我的吗？","Is this for me?","私にくれるの？","送給我的嗎？")
        case (4,.charge): return L("深吸一口气。","Deep breath.","深呼吸して。","深吸一口氣。")
        case (4,.dash): return L("顺着水流走。","Ride the current.","流れに乗って。","順著水流走。")
        case (4,.impact): return L("泡泡破了……","My bubble popped…","泡が割れた…","泡泡破了……")
        case (4,.recover): return L("还好有你。","Glad you’re here.","いてくれてよかった。","還好有你。")
        case (4,.danger): return L("拉我一把！","Pull me back!","引っ張って！","拉我一把！")
        case (4,.victory): return L("这一颗留给你。","This one’s for you.","ひとつあげる。","這一顆留給你。")
        case (4,.dig): return L("轻一点，它在动。","Gently. It moved.","そっとね。動いたよ。","輕一點，它在動。")
        case (4,.rest): return L("一起发会儿呆？","Daydream with me?","一緒にぼーっとする？","一起發會兒呆？")

        case (5,.idle): return L("电量足，心情好。","Full charge. Good mood.","満充電。気分良好。","電量足，心情好。")
        case (5,.surprise): return L("检测到心跳。","Heartbeat detected.","鼓動を検知。","偵測到心跳。")
        case (5,.charge): return L("蓄力中。","Charging.","充電開始。","蓄力中。")
        case (5,.dash): return L("全速前进。","Full speed ahead.","全速前進。","全速前進。")
        case (5,.impact): return L("螺丝呢？","Where’s my bolt?","ネジはどこ？","螺絲呢？")
        case (5,.recover): return L("自检通过。","Systems nominal.","点検完了。","自檢通過。")
        case (5,.danger): return L("注意平台边缘。","Platform edge ahead.","足元注意。","注意平台邊緣。")
        case (5,.victory): return L("拥抱模式已开启。","Hug mode activated.","ハグモード起動。","擁抱模式已開啟。")
        case (5,.dig): return L("扫描地下信号。","Scanning below.","地下をスキャン。","掃描地下訊號。")
        case (5,.rest): return L("充电时也能抱抱。","Hugs while charging?","充電中もハグ可。","充電時也能抱抱。")
        default: return ""
        }
    }
}
