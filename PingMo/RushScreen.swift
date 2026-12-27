import SwiftUI
import SpriteKit

struct RushScreen:View {
    @ObservedObject var game:Game
    @StateObject private var driver:RushDriver
    @Environment(\.scenePhase) private var scene
    @State private var confirmErase = false
    init(game:Game) {
        self.game = game
        _driver = StateObject(wrappedValue:RushDriver(game))
    }
    private var c:RushCourse { driver.course }
    private var b:Int { driver.beast }
    private var best:Int { game.rush.record(c,b)?.score ?? 0 }
    private var ink:Color { driver.accent }
    private var progress:Bool { driver.phase == .lobby || driver.phase == .finished }
    var body:some View {
        GeometryReader { geo in
            let h = geo.size.height, w = min(420,geo.size.width-28)
            ZStack {
                LinearGradient(colors:[.hex(0x2d204b),.ink,.hex(0x1e1840)],startPoint:.topLeading,endPoint:.bottomTrailing)
                VStack(spacing:12) {
                    bar
                    if progress {
                        ScrollView(showsIndicators:false) {
                            if driver.phase == .lobby { lobby } else { finish }
                        }
                        if driver.phase == .lobby {
                            GameButton(text:L("开始挑战","Start challenge","挑戦開始","開始挑戰"),icon:.play,big:true,action:driver.start)
                        } else {
                            HStack {
                                GameButton(text:L("换项目","Events","種目変更","換項目"),primary:false,action:driver.leave)
                                GameButton(text:L("再来一次","Retry","もう一度","再來一次"),icon:.play,action:driver.start)
                            }
                        }
                    } else { playfield }
                }.frame(width:w).padding(.top,h>750 ? 65:34).padding(.bottom,h>750 ? 32:15)
            }.foregroundStyle(.white)
        }.onDisappear { driver.leave() }
            .onChange(of:scene) { if $0 != .active { driver.pause() } }
            .alert(L("清除全部影子？","Erase all ghosts?","全ゴーストを消去？","清除全部影子？"),isPresented:$confirmErase) {
                Button(L("取消","Cancel","キャンセル","取消"),role:.cancel) {}
                Button(L("关闭并清除","Disable & erase","オフにして消去","關閉並清除"),role:.destructive) { setGhost(false) }
            } message: {
                Text(L("保留分数和星星，删除本机的全部挑战回放。","Keep scores and stars. Delete all saved paths on this device.","スコアと星は残し、端末内の走行記録をすべて削除します。","保留分數和星星，刪除本機的全部挑戰回放。"))
            }
            #if DEBUG && targetEnvironment(simulator)
            .onAppear {
                guard let arg = CommandLine.arguments.first(where:{$0.hasPrefix("-rushTrack=")}),
                      let key = Int(arg.dropFirst(11)),let track = RushCourse(rawValue:key) else { return }
                driver.choose(track)
                DispatchQueue.main.asyncAfter(deadline:.now()+0.15) { if game.sheet == .rush { driver.start() } }
            }
            #endif
    }
    private func setGhost(_ enabled:Bool) {
        var book = game.rush;book.keepGhost(enabled);book.save();game.rush = book
    }
    private var bar:some View {
        HStack {
            VStack(alignment:.leading,spacing:2) {
                Text("PINGMO    /    RUSH  30").font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(ink)
                Text(driver.phase == .lobby ? RushLabels.title:c.title).font(.game(25))
            }
            Spacer()
            if progress {
                Text("★ \(game.rush.total)/54").font(.game(16)).foregroundStyle(Color.golden)
                IconButton(icon:.close,label:RushLabels.close,action:game.dismiss)
            } else {
                Text(String(format:"%.1f",driver.round.remaining)).font(.system(size:29,weight:.black,design:.monospaced))
                    .foregroundStyle(driver.round.remaining<=5 ? Color.pink:ink)
                IconButton(icon:.pause,label:L("暂停","Pause","一時停止","暫停"),action:driver.pause)
                    .disabled(driver.phase == .paused)
            }
        }
    }
    private var lobby:some View {
        VStack(spacing:14) {
            HStack(spacing:6) {
                ForEach(RushCourse.allCases,id:\.rawValue) { track in
                    courseButton(track)
                }
            }
            VStack(alignment:.leading,spacing:11) {
                HStack {
                    Text(RushLabels.best).font(.game(15))
                    Text("\(best)").font(.game(24)).foregroundStyle(ink)
                    Spacer()
                    RushStars(count:c.stars(best),size:18)
                }
                Text(c.hint).font(.game(16)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                targets(best)
                let claimed = game.rush.day == PlayStats.day(Date()) && game.rush.medals.contains(c.rawValue)
                Label(claimed ? L("今日首星已领","Daily bonus claimed","今日のボーナス獲得済み","今日首星已領"):
                        L("本项今日首星  ·  亲密度 +3","First star today · +3 bond","今日の初スターで きずな +3","本項今日首星  ·  親密度 +3"),
                      systemImage:claimed ? "checkmark.circle.fill":"heart.fill")
                    .font(.game(14)).foregroundStyle(Color.pink)
            }.padding(18).background(Tile(edge:ink,size:6))
            BuddyStrip(game:game)
            HStack {
                Text(Species.names[b]).foregroundStyle(ink)
                Text(Species.traits[b]).foregroundStyle(Color.lilac)
                Spacer(minLength:0)
            }.font(.game(14)).lineLimit(1).minimumScaleFactor(0.73)
            Toggle(isOn:Binding(get:{ game.rush.ghost },set:{ if $0 { setGhost(true) } else { confirmErase = true } })) {
                VStack(alignment:.leading,spacing:4) {
                    Text(L("挑战自己的影子","Race my ghost","自分のゴーストと対戦","挑戰自己的影子")).font(.game(16))
                    Text(L("仅在本机保存追平或刷新纪录的路线。","Save your next best or tied path on this device only.","最高点以上の軌跡をこの端末だけに保存。","僅在本機保存追平或刷新紀錄的路線。"))
                        .font(.game(13,.medium)).foregroundStyle(Color.lilac).fixedSize(horizontal:false,vertical:true)
                }
            }.tint(Color.hex(0x13989d)).padding(13).background(Cut(c:4).fill(Color.paper))
            Text(L("倾斜移动，轻摇加速。挑战不掉饰品。","Tilt to steer, flick to dash. Gear stays safe.","傾けて移動、軽く振って加速。装備は失いません。","傾斜移動，輕搖加速。挑戰不掉飾品。"))
                .font(.game(14)).foregroundStyle(Color.golden)
        }.padding(.vertical,3)
    }
    private func courseButton(_ course:RushCourse) -> some View {
        let active = c == course
        let hue = Color.hex(course.color)
        return Button { driver.choose(course) } label: {
            VStack(spacing:6) {
                PixelsImage(RushArt.pin(course),43)
                Text(course.title).font(.game(16)).lineLimit(1).minimumScaleFactor(0.76)
                RushStars(count:course.stars(game.rush.record(course,b)?.score ?? 0),size:11)
            }.foregroundStyle(active ? hue:.white).frame(maxWidth:.infinity).frame(height:108)
                .background(Tile(color:active ? .hex(0x373465):.paper,edge:active ? hue:.tea,size:4,depth:4))
        }.accessibilityLabel(course.title).accessibilityAddTraits(active ? .isSelected:[])
    }
    private func targets(_ score:Int) -> some View {
        HStack(spacing:7) {
            ForEach(c.thresholds,id:\.self) { t in
                let earned = score>=t
                Text("★ \(t)").font(.game(15)).foregroundStyle(earned ? Color.ink:.lilac)
                    .frame(maxWidth:.infinity).frame(height:35)
                    .background(Cut(c:3).fill(earned ? Color.hex(0xffd553):.ink))
            }
        }
    }
    private var playfield:some View {
        let r = driver.round
        return VStack(spacing:9) {
            HStack {
                metric(RushLabels.points,r.score)
                metric(RushLabels.combo,r.chain)
                metric(RushLabels.best,max(driver.oldBest,r.score))
            }
            ProgressView(value:r.chainLife).tint(ink)
            GeometryReader { g in
                let width = min(g.size.width,g.size.height*360/484)
                ZStack {
                    SpriteView(scene:driver.stage,preferredFramesPerSecond:60)
                        .frame(width:width,height:width*484/360).allowsHitTesting(false)
                    if driver.phase == .countdown {
                        VStack(spacing:7) {
                            Text("\(driver.countdown)").font(.game(57,.black)).foregroundStyle(ink)
                            Text(L("握稳手机","Hold steady","構えて待とう","握穩手機")).font(.game(15))
                        }.padding(21).background(Tile(edge:ink))
                    }
                    if driver.phase == .paused { paused }
                }.frame(width:g.size.width,height:g.size.height)
            }
            targets(r.score)
            Text(c.hint).font(.game(14)).multilineTextAlignment(.center).foregroundStyle(ink)
                .lineLimit(2).minimumScaleFactor(0.8).frame(height:40)
        }
    }
    private func metric(_ label:String,_ value:Int) -> some View {
        VStack(spacing:2) {
            Text("\(value)").font(.game(23)).monospacedDigit().accessibilityIdentifier("rush."+label)
            Text(label).font(.game(12)).foregroundStyle(Color.lilac)
        }.frame(maxWidth:.infinity)
    }
    private var paused:some View {
        VStack(spacing:12) {
            Text(L("挑战暂停","Paused","一時停止","挑戰暫停")).font(.game(23))
            GameButton(text:L("校准并继续","Recenter & resume","調整して再開","校準並繼續"),icon:.play,action:driver.resume)
            GameButton(text:L("退出本局","Quit run","挑戦をやめる","退出本局"),primary:false,action:driver.leave)
        }.padding(19).background(Tile(edge:ink,size:6)).padding(.horizontal,20)
    }
    private var finish:some View {
        let r = driver.round
        let stars = c.stars(r.score)
        let mood:BeastMood = stars>0 ? .victory:.recover
        return VStack(spacing:15) {
            HStack {
                BeastReaction(b,mood,size:88)
                VStack(alignment:.leading,spacing:5) {
                    Text(Residents.label(b)).font(.game(17)).foregroundStyle(ink)
                    Text(Personality.line(b,mood)).font(.game(18))
                }
            }.padding(.vertical,8)
            VStack(spacing:12) {
                RushStars(count:stars,size:32)
                Text("\(r.score)").font(.game(52,.black)).foregroundStyle(ink)
                if let prize = driver.prize,prize.best {
                    Text(L("新纪录","New best","自己ベスト！","新紀錄")+"   +\(r.score-driver.oldBest)").font(.game(17)).foregroundStyle(Color.golden)
                } else {
                    Text(RushLabels.best+"   \(best)").font(.game(17)).foregroundStyle(Color.lilac)
                }
                targets(r.score)
                HStack {
                    metric(L("命中","Hits","ヒット","命中"),r.hits)
                    metric(L("最高连击","Top combo","最大コンボ","最高連擊"),r.bestChain)
                    metric(RushLabels.bond,driver.prize?.bond ?? 0)
                }
            }.padding(20).background(Tile(edge:ink,size:6))
            if stars == 0 {
                Text(c.hint).font(.game(15)).foregroundStyle(Color.lilac)
            } else if let prize = driver.prize {
                HStack {
                    if prize.extra>0 { Text("★ +\(prize.extra)").foregroundStyle(Color.golden) }
                    if prize.daily { Text(L("今日首星","First star today","今日の初スター","今日首星")).foregroundStyle(Color.pink) }
                    Text(RushLabels.bond+"  Lv.\(game.rush.level(b))").foregroundStyle(ink)
                }.font(.game(16))
            }
            Button { game.present(.crew) } label: {
                Text(L("查看伙伴档案  ›","See buddy profile  ›","仲間の記録を見る  ›","查看夥伴檔案  ›")).font(.game(16)).foregroundStyle(Color.neon).frame(height:44)
            }
        }.padding(.vertical,4).frame(maxWidth:.infinity)
    }
}
