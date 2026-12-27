import Foundation

@main enum JourneyCheck {
    static func main() throws {
        for (tag,code) in [("zh-Hans-CN",Language.zh),("zh-Hant-HK",.tw),("zh_TW",.tw),("en-US",.en),("ja-JP",.ja),("de",.en)] {
            precondition(Language.resolve(tag) == code)
        }
        var state = JourneyProgress()
        let chapters = Mission.Kind.allCases.prefix(7).map { Mission($0) }
        precondition(chapters.map(\.district) == Array(0...6))
        for (idx,m) in chapters.enumerated() {
            precondition(state.open(m) && !state.completed(m) && City.free(m.center))
            precondition(Streets.closest(m.center).distance(m.center)>100)
            if idx<6 { precondition(!state.open(chapters[idx+1])) }
            precondition(state.reward(for:m,count:m.goal-1,extracted:true)==0)
            precondition(state.reward(for:m,count:m.goal,extracted:false)==0)
            precondition(state.reward(for:m,count:m.goal,extracted:true)==m.reward)
            precondition(state.reward(for:m,count:m.goal,extracted:true)==0)
        }
        var dates = Set<Int>()
        let start = Date(timeIntervalSince1970:1_704_067_200)
        for d in 0..<365 {
            let date = start.addingTimeInterval(Double(d)*86400)
            let daily = Mission(.daily,at:date),weekly = Mission(.weekly,at:date)
            dates.insert(daily.tile)
            precondition(daily == Mission(.daily,at:date.addingTimeInterval(86399)))
            precondition(City.free(daily.site) && Streets.closest(daily.site).distance(daily.site)>85)
            precondition(daily.site.distance(daily.center)>100)
            precondition(state.reward(for:daily,count:3,extracted:true)==6)
            precondition(state.reward(for:weekly,count:6,extracted:true)==(d%7 == 0 ? 18:0))
            precondition(state.reward(for:daily,count:3,extracted:true)==0)
        }
        precondition(state.days==365 && state.titans==53 && dates.count==14)
        precondition(state.reward(for:Mission(.daily,at:start),count:3,extracted:true)==0)
        var ai = Titan()
        let target = CGPoint(x:30,y:40)
        precondition(!ai.advance(time:3,from:.zero,towards:target,enraged:false))
        precondition(ai.phase == .telegraph && abs(ai.aim.dx-0.6)<0.0001)
        precondition(ai.advance(time:4.2,from:.zero,towards:.zero,enraged:true))
        precondition(ai.phase == .charge && abs(ai.aim.dy-0.8)<0.0001)
        ai.stun(4.3)
        precondition(!ai.advance(time:5,from:.zero,towards:.zero,enraged:true) && ai.phase == .stunned)
        let variants = (0..<6).map { Mission(.weekly,at:start.addingTimeInterval(Double($0)*604800)).pattern }
        precondition(Set(variants.prefix(3)).count==3 && variants.prefix(3).elementsEqual(variants.suffix(3)))
        var twin = Titan(pattern:.twin)
        _ = twin.advance(time:3,from:.zero,towards:target,enraged:false)
        precondition(twin.advance(time:4.2,from:.zero,towards:target,enraged:false))
        var interrupted = twin
        interrupted.stun(4.4)
        _ = interrupted.advance(time:5.2,from:target,towards:.zero,enraged:false)
        precondition(!interrupted.second && interrupted.phase == .stunned)
        _ = twin.advance(time:5.2,from:target,towards:.zero,enraged:false)
        precondition(twin.second && twin.phase == .telegraph && twin.aim.dy<0)
        precondition(twin.advance(time:6.1,from:.zero,towards:target,enraged:false))
        _ = twin.advance(time:7,from:.zero,towards:target,enraged:false)
        precondition(twin.phase == .stunned && !twin.second)
        var lead = Titan(pattern:.intercept)
        _ = lead.advance(time:3,from:.zero,towards:target,enraged:true,velocity:.init(dx:100,dy:0))
        let locked = lead.aim
        precondition(locked.dx>0.8 && lead.advance(time:4,from:target,towards:.zero,enraged:true) && lead.aim==locked)
        var flank = Titan(pattern:.orbit)
        let p = CGPoint(x:200,y:0)
        precondition(flank.approach(from:.zero,towards:p).dy>0)
        flank.stun(3)
        _ = flank.advance(time:5,from:.zero,towards:p,enraged:false)
        precondition(flank.approach(from:.zero,towards:p).dy<0)
        let name = "PingMo.Tests."+UUID().uuidString
        let defaults = UserDefaults(suiteName:name)!
        defer { defaults.removePersistentDomain(forName:name) }
        state.save(defaults);precondition(JourneyProgress.load(defaults)==state)
        let metrics = PlayStats(defaults)
        metrics.log("start");metrics.frame(0.04);metrics.save()
        precondition(metrics.sample == nil && defaults.data(forKey:"play.sample.1")==nil)
        metrics.setEnabled(true,date:start);metrics.log("start");metrics.frame(0.042);metrics.frame(0.016)
        for d in [1,7,31] { metrics.visit(start.addingTimeInterval(Double(d)*86400)) }
        let snapshot = PlayStats(defaults).sample!
        precondition(snapshot.count("start")==1 && snapshot.returns==[0,1,7])
        precondition(snapshot.slowRate==50 && snapshot.playMilliseconds==58)
        let export = snapshot.export()
        precondition(!export.contains("dayZero") && !export.contains("uuid") && !export.contains("170406"))
        metrics.setEnabled(false);precondition(PlayStats(defaults).sample == nil && JourneyProgress.load(defaults)==state)
        print("Journey passed: 7 chapters, 365 maps, 53 first kills, 3 rotating weekly patterns, frozen aim, single rewards, local opt-in, retention and deletion")
    }
}
