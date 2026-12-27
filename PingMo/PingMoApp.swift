import SpriteKit
import SwiftUI

@main struct PingMoApp:App {
    @StateObject private var game = Game()
    @Environment(\.scenePhase) private var phase
    var body:some Scene {
        WindowGroup {
            GeometryReader { geometry in
                let size = geometry.size
                let fullPage = game.sheet.map { [.gear,.crew,.rush,.training,.journey,.habitat].contains($0) } ?? false
                ZStack {
                    GameCanvas(world:game.world,size:size,suspended:fullPage).allowsHitTesting(false).accessibilityHidden(true)
                    if game.page == .home && !fullPage { TitleView(game:game,size:size).accessibilityElement(children:.contain).accessibilityHidden(game.sheet != nil).allowsHitTesting(game.sheet == nil) }
                    if game.page == .game { PlayHUD(game:game,size:size).accessibilityElement(children:.contain).accessibilityHidden(game.sheet != nil).allowsHitTesting(game.sheet == nil) }
                    if game.sheet == .rush { RushScreen(game:game) }
                    else if game.sheet == .crew { CrewView(game:game) }
                    else if game.sheet == .gear { Atelier(game:game) }
                    else if game.sheet == .habitat { Habitat(game:game) }
                    else if game.sheet == .training { Training(game:game) }
                    else if game.sheet == .journey { JourneyBoard(game:game) }
                    else if game.sheet != nil || game.page == .result { Dialog(game:game,size:size) }
                }.buttonStyle(Push())
                    .frame(width:size.width,height:size.height)
            }.ignoresSafeArea()
                .environment(\.locale,Locale(identifier:Language.current.locale))
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
                .onAppear { game.appActive(true) }
                .onChange(of:phase) { value in game.appActive(value == .active) }
                #if DEBUG && targetEnvironment(simulator)
                .onAppear {
                    let args = ProcessInfo.processInfo.arguments
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.45) {
                        func flag(_ key:String) -> String? {
                            args.first(where: { $0.hasPrefix("-"+key+"=") }).map { String($0.dropFirst(key.count+2)) }
                        }
                        if let m = flag("mode"),let id = Int(m),let mode = Mode(rawValue:id) { game.mode = mode }
                        if args.contains("-qaBadge") {
                            var book = game.book
                            _ = book.awardMilestone()
                            if book.badge == nil,let medal = book.items.first(where:{ $0.isBadge }) { book.equip(medal) }
                            game.book = book;game.world.changeAccessory()
                        }
                        if args.contains("-crew") { game.present(.crew) }
                        if args.contains("-rush") || flag("rushTrack") != nil { game.present(.rush) }
                        if args.contains("-deploy") { game.present(.deploy) }
                        if args.contains("-journey") { game.present(.journey) }
                        if args.contains("-habitat") { game.present(.habitat) }
                        if args.contains("-training") { game.present(.training) }
                        if args.contains("-sets") { game.present(.sets) }
                        if args.contains("-styles") { game.present(.styles) }
                        if args.contains("-stats") { game.present(.stats) }
                        if let code = flag("chapter"),let value = Int(code),let kind = Mission.Kind(rawValue:value) {
                            game.mode = .raid;game.mission = Mission(kind);game.enter()
                        }
                        if args.contains("-rank") { game.present(.career) }
                        if let path = flag("relay"),let url = URL(string:path) {
                            game.present(.room);game.connect(url,code:flag("code"),quick:args.contains("-quick"))
                        }
                        if args.contains("-room") { game.present(.room) }
                        if args.contains("-host") { game.present(.room);game.link.host() }
                        if args.contains("-guest") { game.present(.room);game.link.browse() }
                        if args.contains("-autoStart") || flag("join") != nil || flag("code") != nil {
                            let name = args.first(where: { $0.hasPrefix("-join=") }).map { String($0.dropFirst(6)) }
                            var remaining = 180
                            Timer.scheduledTimer(withTimeInterval:0.5,repeats:true) { timer in
                                remaining -= 1
                                if remaining == 0 || game.page != .home { timer.invalidate();return }
                                if let name,!game.link.connected,game.link.rooms.contains(name) { game.link.join(name) }
                                if !game.link.hosting,game.roster.count>=2,game.consent == nil { game.ready(true) }
                                if game.readyToStart,game.roster.count >= (Int(flag("players") ?? "") ?? 2) { game.startRoom() }
                            }
                        }
                        if args.contains("-play") { game.enter() }
                        if args.contains("-gear") { game.present(.gear) }
                        if args.contains("-help") { game.present(.help) }
                        if args.contains("-option") { game.present(.options) }
                        if args.contains("-pause") { game.present(.pause) }
                        if args.contains("-report") { game.claim(18);game.claim(7);game.finish(.extracted) }
                        if args.contains("-dig") { game.world.requestDig() }
                        if args.contains("-questFixture") { game.world.prepareMissionFixture() }
                        if args.contains("-fixture") { game.world.prepareFixture() }
                    }
                }
                #endif
        }
    }
}

struct ModePicker:View {
    @ObservedObject var game:Game
    var online = false
    var body:some View {
        VStack(spacing:10) {
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:7) {
                ForEach(Mode.allCases.filter { online || $0 != .pairs },id:\.rawValue) { mode in
                    let chosen = mode == game.mode
                    Button { game.setMode(mode) } label: {
                        HStack(spacing:4) {
                            Text(mode.title).font(.game(15))
                            Text("\(mode.duration)s").font(.game(11))
                        }.lineLimit(1).minimumScaleFactor(0.76).frame(maxWidth:.infinity).frame(height:46)
                            .foregroundStyle(chosen ? Color.ink:.white)
                            .background(Cut(c:4).fill(chosen ? Color.neon:Color.hex(0x39365e)))
                    }
                }
                if !online {
                    Button { game.mode = .pairs;game.present(.room) } label: {
                        Text(L("双人组队  ↗","Duos  ↗","ペア戦  ↗","雙人組隊  ↗")).font(.game(15)).frame(maxWidth:.infinity).frame(height:46)
                            .background(Cut(c:4).fill(Color.hex(0x39365e)))
                    }
                }
            }
            ModeGuide(game:game)
        }
    }
}

struct ModeGuide:View {
    @ObservedObject var game:Game
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Text(game.mode.detail)
            Text(game.risk(online:game.sheet == .room)).foregroundStyle(game.mode.loot ? Color.golden:.neon)
            if game.mode.loot && game.canBlind {
                Toggle(isOn:$game.blind) {
                    VStack(alignment:.leading,spacing:3) {
                        Text(L("盲挖挑战","Blind dig","振動だけで発掘","盲挖挑戰")).font(.game(15))
                        Text(L("隐藏进度条，提升高品质掉率","Hide the meter for better odds.","ゲージなしでレア率アップ","隱藏進度條，提升高品質掉率")).font(.game(12)).foregroundStyle(Color.lilac)
                    }
                }.tint(.hex(0x19ada5))
            }
        }.font(.game(14,.bold)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
            .frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct Dialog:View {
    @ObservedObject var game:Game
    let size:CGSize
    var title:String {
        switch game.sheet {
        case .sets:return L("街区套装","City sets","エリアセット","街區套裝")
        case .stats:return L("试玩统计","Play stats","プレイ統計","試玩統計")
        case .styles:return L("冲刺轨迹","Dash trails","ダッシュの軌跡","衝刺軌跡")
        case .habitat,.training,.journey,.rush,.crew:return ""
        case .help: return L("玩法说明","How to play","遊び方","玩法說明")
        case .gear: return L("换装工坊","Atelier","着替え","換裝工坊")
        case .pause: return game.spectating ? L("观战中","Watching","観戦中","觀戰中") : L("暂停一下","Paused","一時停止","暫停一下")
        case .options: return L("游戏设置","Settings","設定","遊戲設定")
        case .room: return L("联机大厅","Play nearby","近くで対戦","連線大廳")
        case .deploy: return L("出发准备","Free play","フリープレイ","出發準備")
        case .career: return L("赛季战绩","Season","シーズン記録","賽季戰績")
        case nil:return game.ending?.title ?? L("结算","Results","リザルト","結算")
        }
    }
    var body:some View {
        ZStack {
            Color.ink.opacity(0.71).ignoresSafeArea().contentShape(Rectangle()).onTapGesture {
                if game.page == .home { game.dismiss() }
            }
            VStack(spacing:14) {
                ZStack {
                    Text(title).font(.game(24,.black))
                    if game.sheet != nil && !game.remotePaused {
                        HStack { Spacer(); IconButton(icon:.close,label:L("关闭","Close","閉じる","關閉"),action:game.dismiss) }
                    }
                }.frame(height:46)
                ViewThatFits(in:.vertical) {
                    content.fixedSize(horizontal:false,vertical:true)
                    ScrollView { content }
                }
            }.padding(.horizontal,21).padding(.top,17).padding(.bottom,24)
                .frame(width:min(376,size.width-24)).background(Tile(size:8,depth:7))
                .foregroundStyle(Color.white)
                .frame(maxHeight:size.height-max(114,size.height*0.14))
        }
    }
    private var content:some View {
        VStack(spacing:15) {
            switch game.sheet {
            case .help: help
            case .gear,.training,.journey,.habitat,.rush,.crew: EmptyView()
            case .styles: StylePanel(game:game,shop:game.effects)
            case .sets: CitySets(game:game)
            case .stats: StatsPanel(stats:game.stats)
            case .deploy: deploy
            case .career: season
            case .pause,.options: options
            case .room: Lobby(game:game,link:game.link)
            case nil: result
            }
        }
    }
    private func row(_ style:Int,_ name:String,_ copy:String) -> some View {
        HStack(alignment:.top,spacing:13) {
            PixelsImage(BeastArt.item(style),32)
            VStack(alignment:.leading,spacing:4) {
                Text(name).font(.game(16)).foregroundStyle(Color.neon)
                Text(copy).font(.game(13.5,.medium)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    var help:some View {
        Group {
            row(1,L("只靠体感移动","Tilt to steer","傾けて移動","只靠體感移動"),L("握稳手机入场，倾斜移动，反向倾斜急刹。轻摇跳跃，快摇冲刺，接连三次短促快摇触发超频。暂停后继续可校准。","Hold steady, then tilt. Tilt back to brake. A gentle shake hops, a quick one dashes. Three quick flicks trigger overdrive. Pause to recalibrate.","握りを安定させ、傾けて移動。逆に傾けてブレーキ。軽く振ってジャンプ、素早く振ってダッシュ。3連続で加速。一時停止で再調整。","握穩手機入場，傾斜移動，反向急煞。輕搖跳躍，快搖衝刺，三次短促快搖觸發超頻。暫停後繼續可校準。"))
            row(0,L("撞击夺宝","Bump for loot","ぶつかって宝を入手","撞擊奪寶"),L("撞落的饰品靠近即可拾取，撞碎街边补给箱也有收获。避开外缘，反弹出界会坠落。","Get close to collect dropped gear. Dash through crates. A hard rebound can send you over the edge.","落ちた装備は近づいて拾えます。箱も壊そう。端では跳ね返りに注意。","撞落的飾品靠近即可拾取，撞碎路邊補給箱也有收穫。避開外緣，反彈出界會墜落。"))
            row(3,L("双震就停手","Stop at two taps","振動2回で止める","雙震就停手"),L("减速后点「原地挖宝」，连续轻摇。感到两下清晰短震或进入黄色区时停手。稀有藏品怕猛烈摇动。","Slow down, tap Dig here and shake gently. Stop at two taps or the yellow band. Hard shaking breaks rare finds.","減速して「発掘」をタップし、軽く振ろう。振動2回か黄色の帯で停止。強く振るとレアな宝が壊れます。","減速後點「原地挖寶」，連續輕搖。感到兩下短震或進入黃色區時停手。稀有藏品怕猛烈搖動。"))
            row(7,L("沿绿箭头撤离","Follow the green arrow","緑の矢印で脱出","沿綠箭頭撤離"),L("绿框是出口。带上战利品在圈里守住 3 秒，被撞会中断。未撤离只保留最高品质的 1 件，随身饰品掉了要单独捡回。","Hold your loot in a green exit for 3s without a hit. Fail and keep only your best find. Pick up your own dropped gear separately.","宝を持ち緑の出口で3秒間衝突を避けよう。失敗時は最上位の宝1個だけを確保。落とした装備は自分で回収。","帶著戰利品在綠框守住 3 秒。被撞會中斷。未撤離只留最高品質 1 件，隨身飾品掉了要單獨撿回。"))
            row(15,L("探索七区","Explore the city","7区を探索","探索七區"),L("紫星附近挖宝更容易出好货。黑市掉落风险高，樱花庭院有专属花灯。小心传送带、电磁干扰和核心冲击波。","Watch for violet stars, risky markets and a lantern in Sakura Park. Dodge shockwaves and conveyor belts.","紫の星と桜庭園限定の提灯が狙い目。闇市の紛失、ベルトコンベアや衝撃波に注意。","紫星附近挖寶更容易出好貨。黑市掉落風險高，櫻花庭院有專屬花燈。小心輸送帶、電磁干擾和核心衝擊波。"))
            GameButton(text:L("体感训练","Motion school","体感トレーニング","體感訓練"),icon:.shock) { game.present(.training) }
            GameButton(text:L("知道了","Got it","わかった","知道了"),primary:false,action:game.dismiss)
        }
    }
    var deploy:some View {
        Group {
            Button { game.present(.gear) } label: {
                HStack(spacing:11) {
                    PixelsImage(BeastArt.image(game.book.beast),53)
                    VStack(alignment:.leading,spacing:5) {
                        Text(Species.names[game.book.beast]+"  /  "+game.book.equipped.name).font(.game(16))
                        Text(Species.traits[game.book.beast]).font(.game(12)).foregroundStyle(Color.lilac)
                    }
                    Spacer(minLength:1)
                    if let badge = game.book.badge { PixelsImage(badge.image,22) }
                    PixelsImage(game.book.equipped.image,33)
                    Glyph.exchange.draw(14,light:true)
                }.lineLimit(1).minimumScaleFactor(0.7).padding(12).background(Cut(c:4).fill(Color.ink))
            }.accessibilityLabel(L("更换角色和饰品","Change buddy and gear","仲間と装備を変更","更換角色和飾品"))
            ModePicker(game:game)
            GameButton(text:L("握稳出发","Start run","出発","握穩出發"),icon:.play,big:true,action:game.enter)
        }
    }
    var season:some View {
        let career = game.career
        return Group {
            HStack {
                PixelsImage(BeastArt.image(game.book.beast),70)
                VStack(alignment:.leading,spacing:6) {
                    Text(L("\(String(career.month))  /  本机赛季","\(String(career.month))  /  Local","\(String(career.month))  /  端末内","\(String(career.month))  /  本機賽季")).font(.game(13)).foregroundStyle(Color.lilac)
                    Text(career.title+L("  \(career.points) 分","  \(career.points) pts","  \(career.points) 点","  \(career.points) 分")).font(.game(19)).foregroundStyle(Color.golden)
                }
            }
            HStack {
                stat(L("对局","Games","試合","對局"),"\(career.games)")
                stat(L("获胜","Wins","勝利","獲勝"),"\(career.wins)")
                stat(L("带回","Saved","回収","帶回"),"\(career.saves)")
            }
            HStack {
                stat(L("通关","Tour","クリア","通關"),"\(game.progress.cleared)/7")
                stat(L("每日地图","Daily","日替わり","每日地圖"),String(game.progress.days))
                stat(L("每周巨兽","Titans","巨獣","每週巨獸"),String(game.progress.titans))
            }
            Button { game.present(.sets) } label: {
                HStack {
                    PixelsImage(BeastArt.item(14),26)
                    Text(L("街区套装","City sets","エリアセット","街區套裝"))
                    Spacer()
                    Text("\(game.book.completedSets.count)/7   ›")
                }.font(.game(16)).foregroundStyle(Color.neon).padding(12).background(Cut(c:4).fill(Color.ink))
            }
            ProgressView(value:Double(min(100,career.points)),total:100).tint(Color.neon)
            row(Treasure.seasonStyle,L("极光星冠  /  100 分","Aurora Crown · 100 pts","極光の王冠・100点","極光星冠  /  100 分"),L("每月重置战绩。成功撤离或获胜可得 12 至 20 分，提前退出不计分。星冠在本机仅发行 1 件。","Local stats reset monthly. Win or extract for 12–20 points. Quitting earns none. One crown per save.","毎月リセット。脱出や勝利で12〜20点、途中退出は0点。王冠はセーブごとに1個。","每月重置戰績。成功撤離或獲勝可得 12 至 20 分，提前退出不計分。星冠在本機僅發行 1 件。"))
            GameButton(text:L("返回营地","Back to camp","キャンプに戻る","返回營地"),action:game.dismiss)
        }
    }
    var options:some View {
        Group {
            if game.sheet == .options {
                HStack {
                    Text(L("语言","Language","言語","語言")).font(.game(15))
                    Spacer()
                    Menu {
                        ForEach(Language.allCases,id:\.rawValue) { lang in
                            Button(lang.label) { game.language = lang }
                        }
                    } label: { Text(game.language.label+"  ▾").foregroundStyle(Color.neon) }
                }
            }
            Toggle(isOn:$game.book.haptics) { HStack(spacing:12) { Glyph.shock.draw(22,light:true); Text(L("触感反馈","Haptics","触覚フィードバック","觸感回饋")) } }
                .disabled(game.dig?.blind == true)
            Toggle(isOn:$game.music) { HStack(spacing:12) { Text("♫").frame(width:22); Text(L("背景音乐","Music","音楽","背景音樂")) } }
            Toggle(isOn:$game.book.sounds) { HStack(spacing:12) { Glyph.sound.draw(22,light:true); Text(L("游戏音效","Sound effects","効果音","遊戲音效")) } }
            HStack {
                Text(L("动作灵敏度","Tilt sensitivity","傾きの感度","傾斜靈敏度"))
                Spacer()
                Text(String(format:"%.0f%%",game.book.sensitivity*100))
            }
            Slider(value:$game.book.sensitivity,in:0.5...1.5,step:0.1)
            if game.sheet == .pause {
                DisclosureGroup(L("体感与触感设置","Motion & haptics","体感と振動の設定","體感與觸感設定")) {
                    MotionOptions(game:game).padding(.top,10)
                }
            } else { MotionOptions(game:game) }
            if game.sheet == .pause {
                if game.duo { NetworkBadge(link:game.link);Standings(game:game) }
                Text(game.duo && !game.guest ? L("房主结束会终止全场对局。","Leaving ends the match for everyone.","ホストが終了すると全員終了します。","房主結束會終止全場對局。"):L("继续时会重新校准握姿。","Resume to recalibrate your grip.","再開時に姿勢を調整します。","繼續時會重新校準握姿。"))
                    .font(.game(14,.medium)).frame(maxWidth:.infinity,alignment:.leading)
                if game.mode.loot && !game.spectating {
                    Text(L("提前结束只保留安全格中的收获。","Leave early and keep only the insured find.","途中帰還は保証枠のみ確保。","提前結束只保留保險格中的收穫。")).foregroundStyle(Color.golden).font(.game(14))
                }
                if game.link.recovering || game.remotePaused && !game.localPaused {
                    Text(L("等待其他玩家继续…","Waiting for others…","ほかのプレイヤーを待っています…","等待其他玩家繼續…")).foregroundStyle(Color.neon)
                } else { GameButton(text:L("校准并继续","Recenter & resume","調整して再開","校準並繼續"),icon:.play,action:game.dismiss) }
                GameButton(text:L("结束本局","Leave run","終了する","結束本局"),primary:false) { game.finish(.leave) }
            } else {
                Text(L("音乐和音效跟随 iPhone 静音模式。","Silent mode mutes music and effects.","消音モードでは音楽と効果音が消えます。","音樂和音效跟隨 iPhone 靜音模式。")).font(.game(13,.bold)).foregroundStyle(Color.lilac)
                HStack {
                    Button(L("试玩统计","Play stats","プレイ統計","試玩統計")) { game.present(.stats) }
                    Spacer()
                    Button(L("冲刺轨迹","Dash trails","ダッシュの軌跡","衝刺軌跡")) { game.present(.styles) }
                }.foregroundStyle(Color.neon).font(.game(15)).frame(height:40)
                GameButton(text:L("完成","Done","完了","完成"),action:game.dismiss)
            }
        }.tint(Color.hex(0x13b8bf)).font(.game(17))
    }
    var result:some View {
        Group {
            if let winner = game.seasonPrize ?? game.banked.max(by:{ $0.rarity<$1.rarity }) {
                Reveal(piece:winner)
            }
            let mood:BeastMood = game.ending?.won == true ? .victory : .recover
            HStack(spacing:12) {
                BeastReaction(game.book.beast,mood,size:56)
                VStack(alignment:.leading,spacing:3) {
                    Text(Personality.line(game.book.beast,mood)).font(.game(16))
                    if game.bondGain > 0 {
                        Text(RushLabels.bond+" +\(game.bondGain)  ·  Lv.\(game.rush.level(game.book.beast))").font(.game(14)).foregroundStyle(Color.pink)
                    }
                }
            }
            HStack {
                stat(L("坚持","Time","時間","堅持"),String(game.mode.duration-game.seconds)+L(" 秒","s"," 秒"," 秒"))
                stat(L("碰撞","Hits","衝突","碰撞"),String(game.hits)+L(" 次",""," 回"," 次"))
                if game.mode.loot { stat(L("入库","Saved","確保","入庫"),L("\(game.banked.count) 件","\(game.banked.count)","\(game.banked.count) 個","\(game.banked.count) 件")) }
                else { stat(L("名次","Rank","順位","名次"),"#\(game.position)") }
            }
            Text(game.career.title+L("  ·  赛季积分 +\(game.gain)","  ·  Season +\(game.gain)"," ・シーズン +\(game.gain)","  ·  賽季積分 +\(game.gain)")).font(.game(15)).foregroundStyle(Color.neon)
            if let mission = game.mission {
                Text(mission.title+"  \(game.objectiveCount)/\(mission.goal)"+(game.missionBonus>0 ? "   ◆ +\(game.missionBonus)":"")).font(.game(15)).foregroundStyle(Color.golden)
            }
            if !game.finds.isEmpty {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:9) {
                        ForEach(game.finds) { piece in
                            let saved = game.banked.contains(piece)
                            VStack(spacing:3) {
                                PixelsImage(piece.image,30)
                                Text(piece.name).font(.game(13))
                                Text(saved ? piece.number : L("遗失","Lost","紛失","遺失")).font(.game(11)).foregroundStyle(saved ? Color.neon:Color.pink)
                            }.frame(width:94,height:88).background(Cut(c:4).fill(Color.hex(0x373059))).opacity(saved ? 1:0.65)
                        }
                    }
                }.frame(height:92)
            }
            if let d = game.dropped {
                Text(L("未捡回","Lost ","未回収 ","未撿回")+d.name+L("，已从背包移除"," · removed"," ・装備から削除","，已從背包移除")).font(.game(14)).foregroundStyle(Color.pink)
            }
            if game.duo {
                Standings(game:game)
                GameButton(text:L("返回联机大厅","Back to lobby","ロビーに戻る","返回連線大廳")) { game.home();game.present(.room) }
            } else {
                if game.mission != nil {
                    GameButton(text:L("七区探险","District tour","7区の冒険","七區探險")) { game.home();game.present(.journey) }
                } else {
                GameButton(text:L("再来一局","Play again","もう一度","再來一局"),icon:.play) {
                    game.stats.log("replay")
                    if game.dropped != nil { game.home();game.present(.deploy) }
                    else { game.enter() }
                }
                }
            }
            GameButton(text:L("返回营地","Back to camp","キャンプに戻る","返回營地"),primary:false,action:game.home)
        }
    }
    private func stat(_ label:String,_ value:String) -> some View {
        VStack(spacing:4) {
            Text(value).font(.game(21))
            Text(label).font(.game(13,.bold)).foregroundStyle(Color.lilac)
        }.frame(maxWidth:.infinity)
    }
}

struct Reveal:View {
    let piece:Treasure
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        VStack(spacing:6) {
            ZStack {
                ForEach(0..<16,id:\.self) { i in
                    Rectangle().fill(i%3 == 0 ? Color.neon:.golden).frame(width:4,height:7)
                        .offset(y:open ? -47:-8).rotationEffect(.degrees(Double(i)*22.5)).opacity(open ? 0.52:0)
                }
                PixelsImage(piece.image,64).scaleEffect(open ? 1:0.12)
                    .shadow(color:Color.pink.opacity(0.8),radius:12)
            }.frame(height:105)
            Text(piece.rarityName+"  /  "+piece.name).font(.game(17)).foregroundStyle(Color.golden)
        }.onAppear { withAnimation(reduce ? nil:.spring(response:0.5,dampingFraction:0.58)) { open = true } }
    }
}

struct Standings:View {
    @ObservedObject var game:Game
    var body:some View {
        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:6) {
            ForEach(game.standings) { entry in
                let isMe = entry.id == game.local
                let t = game.mode == .pairs ? L("\(entry.id/2+1)队 ","T\(entry.id/2+1) ","組\(entry.id/2+1) ","\(entry.id/2+1)隊 ") : ""
                let name = t + (isMe ? L("你","You","自分","你"):"P\(entry.id+1)")
                let detail = game.mode.loot ? L("\(entry.cargo) 件","\(entry.cargo) loot","\(entry.cargo) 個","\(entry.cargo) 件"):L("\(entry.points) 分","\(entry.points) pts","\(entry.points) 点","\(entry.points) 分")
                HStack(spacing:6) {
                    if game.roster.indices.contains(entry.id) { PixelsImage(BeastArt.image(game.roster[entry.id].beast),27) }
                    VStack(alignment:.leading,spacing:1) {
                        Text(name+"  "+detail).font(.game(13)).foregroundStyle(isMe ? Color.golden:.white)
                        Text(entry.end?.title ?? (game.page == .result ? L("已结束","Done","終了","已結束"):L("对战中","Playing","対戦中","對戰中"))).font(.game(11,.bold)).foregroundStyle(Color.lilac)
                    }
                    Spacer(minLength:1)
                }.lineLimit(1).minimumScaleFactor(0.7).padding(7)
                    .background(Cut(c:3).fill(Color.ink))
            }
        }
    }
}
