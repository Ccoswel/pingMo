import SwiftUI

struct JourneyBoard:View {
    @ObservedObject var game:Game
    @State private var index:Int
    @State private var date = Date()
    init(game:Game) {
        self.game = game
        _index = State(initialValue:min(6,game.progress.cleared))
    }
    private var missions:[Mission] { Mission.Kind.allCases.map { Mission($0,at:date) } }
    var body:some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = min(404,geo.size.width-38)
            let m = missions[index]
            let canStart = game.progress.open(m)
            ZStack {
                LinearGradient(colors:[.hex(0x2a1b51),.ink,.hex(0x131536)],startPoint:.topLeading,endPoint:.bottomTrailing)
                VStack(spacing:14) {
                    HStack {
                        VStack(alignment:.leading,spacing:2) {
                            Text("PINGMO   /   0\(game.progress.cleared) • 07").font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(Color.neon)
                            Text(L("七区探险","District tour","7区の冒険","七區探險")).font(.game(26))
                        }
                        Spacer()
                        IconButton(icon:.close,label:L("关闭","Close","閉じる","關閉"),action:game.dismiss)
                    }
                    ScrollView(showsIndicators:false) {
                        VStack(spacing:13) {
                            HStack(spacing:9) {
                                ForEach(missions.suffix(2)) { opt in cell(opt) }
                            }
                            HStack(spacing:0) {
                                ForEach(missions.prefix(7)) { opt in
                                    let tone:Color = opt.id == index ? .golden:game.progress.completed(opt) ? .neon:.lilac
                                    Button {
                                        index = opt.id;game.touch()
                                    } label: {
                                        VStack(spacing:4) {
                                            if opt.giant { PixelsImage(QuarryArt.king(0,pattern:opt.pattern),29) }
                                            else { PixelsImage(BeastArt.item([1,9,3,14,11,24][opt.id]),26).frame(height:29) }
                                            Text(game.progress.completed(opt) ? "✓":"0\(opt.id+1)").font(.game(13)).foregroundStyle(tone)
                                            Rectangle().fill(tone.opacity(opt.id == index ? 1:0.38)).frame(height:4)
                                        }.padding(.horizontal,2).frame(maxWidth:.infinity).padding(.vertical,6)
                                            .background(Cut(c:3).fill(opt.id == index ? Color.tea:.clear))
                                            .opacity(game.progress.open(opt) ? 1:0.47)
                                    }.accessibilityLabel(opt.title)
                                }
                            }
                            VStack(alignment:.leading,spacing:13) {
                                HStack(spacing:10) {
                                    if m.giant { PixelsImage(QuarryArt.king(0,pattern:m.pattern),72) }
                                    else { PixelsImage(BeastArt.image(m.id%6,frame:0),68) }
                                    VStack(alignment:.leading,spacing:6) {
                                        Text(m.title).font(.game(20)).lineLimit(1).minimumScaleFactor(0.78)
                                        Text((m.id>=7 ? City.names[m.district]+"  ·  ":"")+Streets.effects[m.district]).font(.game(12)).foregroundStyle(Color.lilac)
                                    }
                                }
                                Text(m.objective+"  ×\(m.goal)").font(.game(17)).foregroundStyle(Color.golden)
                                Text(m.detail).font(.game(15,.medium)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                                Text(L("完成目标后，在绿框内守住 3 秒撤离。","Finish the goal, then stay in a green exit for 3s.","達成後、緑の出口で3秒キープ。","完成目標後，在綠框內守住 3 秒撤離。")).foregroundStyle(Color.neon).font(.game(14))
                                Divider().background(Color.tea)
                                HStack {
                                    PixelsImage(BeastArt.item(Treasure.materialStyle),24)
                                    Text(game.progress.completed(m) ? L("首通奖励已领取","Reward claimed","初回報酬獲得済み","首通獎勵已領取"):L("首通材料","First clear","初回報酬","首通材料")+"  +\(m.reward)").foregroundStyle(Color.golden)
                                    Spacer()
                                    Text("150s").foregroundStyle(Color.lilac)
                                }.font(.game(14))
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(19).background(Tile(size:6))
                            if index>=7 {
                                Text(index == 7 ? L("每日 00:00 UTC 更新","New map at 00:00 UTC","毎日 00:00 UTC 更新","每日 00:00 UTC 更新"):L("周一 00:00 UTC 更新","Mondays at 00:00 UTC","月曜 00:00 UTC 更新","週一 00:00 UTC 更新")).font(.game(12)).foregroundStyle(Color.lilac)
                            }
                            if game.canBlind && (m.excavation || game.blind) {
                                Toggle(L("盲挖挑战","Blind dig","振動だけで発掘","盲挖挑戰"),isOn:$game.blind).tint(Color.hex(0x13b8bf)).padding(.horizontal,10).font(.game(15))
                            }
                            if game.newPlayer && !game.book.items.contains(where:{$0.style == Treasure.milestoneStyle}) {
                                Button { game.present(.training) } label: {
                                    HStack {
                                        PixelsImage(BeastArt.item(Treasure.milestoneStyle),29)
                                        Text(L("先练习体感，领取勋章","Train for a medal","まずは練習でメダル獲得","先練習體感，領取勳章"))
                                        Spacer();Text("›")
                                    }.font(.game(15)).foregroundStyle(Color.neon)
                                        .padding(.horizontal,12).frame(height:46).background(Cut(c:4).fill(Color.paper))
                                }
                            }
                            Text(game.risk(online:false)).font(.game(13,.medium)).foregroundStyle(Color.lilac).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,10)
                            HStack(spacing:10) {
                                PixelsImage(game.book.equipped.image,28)
                                Text(game.book.equipped.name).font(.game(14))
                                Spacer()
                                Text("◆ \(game.book.materials)").foregroundStyle(Color.neon).font(.game(14))
                            }.padding(.horizontal,10)
                        }.padding(.bottom,6)
                    }
                    GameButton(text:canStart ? L("握稳出发","Start run","出発","握穩出發"):L("先通关上一区","Clear previous district","前の区をクリア","先通關上一區"),icon:canStart ? .play:nil,big:true) {
                        let now = Date()
                        guard m == Mission(m.kind,at:now) else { date = now;return }
                        game.expedition(m)
                    }.disabled(!canStart).opacity(canStart ? 1:0.55)
                }.frame(width:w).padding(.top,h>745 ? 65:32).padding(.bottom,h>745 ? 36:20)
            }.frame(width:geo.size.width,height:h).foregroundStyle(.white)
        }
    }
    private func cell(_ opt:Mission) -> some View {
        let active = opt.id == index
        return Button { index = opt.id;game.touch() } label: {
            HStack(spacing:7) {
                if opt.giant { PixelsImage(QuarryArt.king(1,pattern:opt.pattern),31) }
                else { PixelsImage(BeastArt.item(18),30) }
                VStack(alignment:.leading,spacing:3) {
                    Text(opt.title).font(.game(14))
                    Text(game.progress.completed(opt) ? "✓":"◆ +\(opt.reward)").font(.game(12)).foregroundStyle(Color.golden)
                }
            }.lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth:.infinity).frame(height:62)
                .background(Tile(color:active ? .hex(0x49326c):.paper,edge:active ? .golden:.tea,size:4,depth:3))
        }
    }
}

extension Game {
    func risk(online:Bool) -> String {
        if !mode.loot && sheet != .journey { return mode.risk }
        if !online && newPlayer {
            return L("新手保护 · 前三局单人寻宝装备不会掉落。","Starter shield · gear stays safe for your first 3 solo loot runs.","最初のソロ宝探し3回は装備を保護。","新手保護 · 前三局單人尋寶裝備不會掉落。")+"  \(3-progress.soloRuns)/3"
        }
        if book.isBorrowing {
            return L("没有可出战的饰品，已免费借用双叶芽。借用品和勋章均不会掉落。","Out of gear. Your free loan sprout and badge stay safe.","装備がないのでふたばを無料貸出中。貸出品と勲章は落ちません。","沒有可出戰的飾品，已免費借用雙葉芽。借用品和勳章均不會掉落。")
        }
        let gear = book.equipped.name+String(format:" #%03d",book.equipped.serial)
        return L("「\(gear)」被撞落后要捡回，否则会失去。勋章安全。撤离失败只保留最珍贵的 1 件收获。","\(gear) can drop. Retrieve it or lose it. Badges stay safe. Your best new find is insured.","\(gear) は落とすと回収が必要です。勲章は安全。脱出失敗でも最高レアの戦利品1個は確保。","「\(gear)」被撞落後要撿回，否則會失去。勳章安全。撤離失敗只保留最珍貴的 1 件收穫。")
    }
}
