import SwiftUI
import SpriteKit

extension UIColor {
    convenience init(rgb:UInt32) {
        self.init(red:CGFloat((rgb>>16)&255)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
    }
}
extension Color {
    static func hex(_ n:UInt32) -> Color { Color(UIColor(rgb:n)) }
    static let ink = Color.hex(Art.ink)
    static let paper = Color.hex(0x191735)
    static let neon = Color.hex(0x43fff4)
    static let pink = Color.hex(0xff61c8)
    static let lilac = Color.hex(0xabaed9)
    static let golden = Color.hex(0xd4ff45)
    static let tea = Color.hex(0x6258b4)
}
extension Font {
    static func game(_ size:CGFloat, _ weight:Weight = .heavy) -> Font { .system(size:size,weight:weight,design:.rounded) }
}
struct PixelsImage:View {
    var image:UIImage
    var width:CGFloat
    init(_ image:UIImage,_ width:CGFloat) { self.image=image;self.width=width }
    var body:some View { Image(uiImage:image).interpolation(.none).resizable().aspectRatio(contentMode:.fit).frame(width:width) }
}

struct Cut:Shape {
    var c:CGFloat = 5
    func path(in r:CGRect) -> Path {
        let x = r.minX,y = r.minY,l = r.maxX,b = r.maxY
        let points = [(x+2*c,y),(l-2*c,y),(l-2*c,y+c),(l-c,y+c),(l-c,y+2*c),(l,y+2*c),
                      (l,b-2*c),(l-c,b-2*c),(l-c,b-c),(l-2*c,b-c),(l-2*c,b),(x+2*c,b),
                      (x+2*c,b-c),(x+c,b-c),(x+c,b-2*c),(x,b-2*c),(x,y+2*c),(x+c,y+2*c),
                      (x+c,y+c),(x+2*c,y+c)]
        var path = Path()
        path.addLines(points.map { CGPoint(x:$0.0,y:$0.1) })
        path.closeSubpath()
        return path
    }
}

struct Tile:View {
    var color:Color = .paper
    var edge:Color = .tea
    var size:CGFloat = 5
    var depth:CGFloat = 5
    var body:some View {
        ZStack {
            Cut(c:size).fill(Color.hex(0x090921))
            Cut(c:size).fill(edge).padding(2)
            Cut(c:size).fill(color).padding(4).padding(.bottom,depth*0.58)
            Cut(c:size).stroke(edge.opacity(0.8),lineWidth:1).padding(3)
        }
    }
}

struct Push:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.95 : 1)
            .offset(y:configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration:0.09),value:configuration.isPressed)
    }
}

enum Glyph {
    case help, options, play, pause, close, exchange, bag, heart, timer, sound, shock
    var pattern:[String] {
        switch self {
        case .help: return ["..####...",".######..","##....##.","##....##.",".....###.","....###..","...###...","...##....",".........","...##....","...##...."]
        case .options: return ["....###....",".##.###.##.",".#########.","..#######..","####...####","####...####","####...####","..#######..",".#########.",".##.###.##.","....###...."]
        case .play: return ["##.......","####.....","#####....","#######..","########.","#########","########.","#######..","#####....","####.....","##......."]
        case .pause: return ["###..###","###..###","###..###","###..###","###..###","###..###","###..###","###..###","###..###","###..###"]
        case .close: return ["##.....##","###...###",".###.###.","..#####..","...###...","..#####..",".###.###.","###...###","##.....##"]
        case .exchange: return [".......#...",".......##..","##########.","###########",".......##..","...#...#...","..##.......",".##########","###########","..##.......","...#......."]
        case .bag: return ["...#####...","..##...##..","..#######..",".#yyyyyyy#.","#yyyyyyyyy#","#yy#####yy#","#yyyyyyyyy#","##rrrrrrr##","#r#######r#","#ryyyyyyyr#",".#########."]
        case .heart: return [".###..###.","#rrr##rrr#","#rwwrrrrr#","#rwrrrrrr#","#rrrrrrrr#",".#rrrrrr#.","..#rrrr#..","...#rr#...","....##...."]
        case .timer: return ["..######..","....##....","..######..",".#wwwwww#.","#wwww#www#","#wwww#www#","#wwww##ww#","#wwwwwwww#",".#wwwwww#.","..######.."]
        case .sound: return ["....#...#..","...##....#.","..###..#..#","#####...#.#","#####...#.#","#####...#.#","..###..#..#","...##....#.","....#...#.."]
        case .shock: return ["....###..","...###...","..###....",".#######.","....###..","...###...","..###....",".##......",".#......."]
        }
    }
    func draw(_ width:CGFloat, light:Bool = false) -> PixelsImage {
        let rows = pattern
        var p = Pixels(rows.map(\.count).max() ?? 11,rows.count)
        p.stamp(0,0,rows,["#":light ? 0xfff7dd : Art.ink, "w":0xfff9e6,"y":0xffbe40,"r":0xef654f])
        return PixelsImage(p.image(),width)
    }
}

struct IconButton:View {
    let icon:Glyph
    let label:String
    let action:()->Void
    var body:some View {
        Button(action:action) {
            icon.draw(icon == .help ? 17 : 20,light:true).padding(.bottom,4)
                .frame(width:46,height:46).background(Tile(size:4,depth:4))
        }.accessibilityLabel(label)
    }
}

struct GameButton:View {
    var text:String
    var icon:Glyph? = nil
    var primary:Bool = true
    var big:Bool = false
    var action:()->Void
    var body:some View {
        Button(action:action) {
            HStack(spacing:13) {
                if let icon { icon.draw(big ? 20 : 16,light:!primary) }
                Text(text).font(.game(big ? 21 : 18,.black)).tracking(big ? 1 : 0.4).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(primary ? Color.ink : Color.neon).padding(.bottom,4)
            .frame(maxWidth:.infinity).frame(height:big ? 62 : 54)
            .background(Tile(color:primary ? .golden : .paper,edge:primary ? .hex(0x68d994) : .hex(0x499da9),size:big ? 7 : 5,depth:big ? 8 : 5))
        }
    }
}

struct GameCanvas:UIViewRepresentable {
    let world:Island
    let size:CGSize
    var suspended = false
    func makeUIView(context:Context) -> SKView {
        let view = SKView(frame:CGRect(origin:.zero,size:size))
        view.preferredFramesPerSecond = 60
        view.isUserInteractionEnabled = false
        view.ignoresSiblingOrder = false
        world.size = size
        view.presentScene(world)
        return view
    }
    func updateUIView(_ view:SKView,context:Context) {
        if world.size != size { world.size = size }
        if view.isPaused != suspended { view.isPaused = suspended }
    }
}

struct TitleView:View {
    @ObservedObject var game:Game
    let size:CGSize
    var body:some View {
        let w = size.width,h = size.height
        let width = min(366,w*0.89)
        let item = game.book.equipped
        ZStack {
            HStack {
                IconButton(icon:.help,label:L("玩法说明","How to play","遊び方","玩法說明")) { game.present(.help) }
                Spacer()
                Button { game.present(.career) } label: {
                    HStack(spacing:6) {
                        PixelsImage(BeastArt.item(Treasure.seasonStyle),21)
                        Text(L("赛季  \(game.career.points)","Season  \(game.career.points)","シーズン  \(game.career.points)","賽季  \(game.career.points)")).font(.game(13)).foregroundStyle(Color.golden)
                    }.padding(.horizontal,13).frame(height:37).background(Tile(size:3,depth:2))
                }.accessibilityLabel(L("赛季战绩","Season","シーズン記録","賽季戰績"))
                Spacer()
                IconButton(icon:.options,label:L("设置","Settings","設定","設定")) { game.present(.options) }
            }.padding(.horizontal,21).frame(width:w).position(x:w/2,y:max(h*0.092,56))
            VStack(spacing:3) {
                PixelsImage(Language.current == .zh ? Art.logo:Art.international,min(w*0.835,h*0.38))
                if Language.current != .zh {
                    Text(L("碰碰兽","TILT   •   BUMP   •   DIG","ピンモ！","碰碰獸")).font(.game(Language.current == .en ? 16:29,.black)).tracking(3.5)
                        .foregroundStyle(Color.hex(0xffa2ec)).shadow(color:Color.ink,radius:1,y:3)
                }
            }
                .accessibilityLabel(L("pingMo！ 碰碰兽","pingMo!","ピンモ！","pingMo！ 碰碰獸")).shadow(color:Color.pink.opacity(0.43),radius:14)
                .position(x:w/2,y:h*0.222).allowsHitTesting(false)
            VStack(spacing:max(6,min(10,h*0.011))) {
                HStack(spacing:7) {
                    shortcut(.training,L("训练","Train","練習","訓練"),25)
                    shortcut(.crew,L("伙伴","Buddies","仲間","夥伴"),4)
                    shortcut(.habitat,L("公寓","Home","部屋","公寓"),7)
                    shortcut(.styles,L("轨迹","Trails","軌跡","軌跡"),16)
                }.frame(width:width)
                Button { game.present(.gear) } label: {
                    HStack(spacing:9) {
                        PixelsImage(item.image,32)
                        if let badge = game.book.badge { PixelsImage(badge.image,25) }
                        VStack(alignment:.leading,spacing:2) {
                            Text(item.name).font(.game(16)).lineLimit(1).minimumScaleFactor(0.72)
                            Text(item.number).font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(Color.neon)
                        }
                        Spacer()
                        HStack(spacing:7) {
                            Glyph.exchange.draw(15,light:true)
                            Text(L("换装","Gear","着替え","換裝")).font(.game(14))
                        }.padding(.horizontal,13).frame(height:33)
                            .background(Cut(c:3).fill(Color.hex(0x614293)))
                    }.foregroundStyle(.white).padding(.horizontal,17).padding(.bottom,2)
                        .frame(width:width,height:60).background(Tile(edge:.hex(0x7e63de),size:5,depth:3))
                }.accessibilityLabel(L("换装","Gear","着替え","換裝"))
                HStack(spacing:7) {
                    Button { game.present(.journey) } label: {
                        HStack(spacing:9) {
                            Glyph.play.draw(16)
                            Text(L("七区探险","District tour","7区の冒険","七區探險"))
                        }.frame(maxWidth:.infinity).frame(height:62)
                            .background(Tile(color:.golden,edge:.hex(0x68d994),size:6,depth:7))
                    }
                    Button { game.present(.rush) } label: {
                        HStack(spacing:8) {
                            Glyph.shock.draw(16)
                            Text(RushLabels.title)
                        }.frame(maxWidth:.infinity).frame(height:62)
                            .background(Tile(color:.neon,edge:.hex(0x269fb3),size:6,depth:7))
                    }.accessibilityLabel(RushLabels.title)
                }.font(.game(19,.black)).foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.72)
                    .frame(width:width).shadow(color:Color.neon.opacity(0.19),radius:9)
                HStack(spacing:7) {
                    GameButton(text:L("自由模式","Free play","フリー","自由模式"),primary:false) { game.present(.deploy) }.accessibilityLabel(L("自由模式","Free play","フリー","自由模式"))
                    GameButton(text:L("联机大厅","Play nearby","近くで対戦","連線大廳"),primary:false) { game.present(.room) }
                }.frame(width:width)
            }.scaleEffect(min(1,h/824)).position(x:w/2,y:h*0.776)
        }
    }
    private func shortcut(_ target:Sheet,_ label:String,_ style:Int) -> some View {
        Button { game.present(target) } label: {
            HStack(spacing:5) {
                PixelsImage(BeastArt.item(style),20)
                Text(label).font(.game(13)).foregroundStyle(.white)
            }.lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth:.infinity).frame(height:45)
                .background(Tile(color:.hex(0x261e45),edge:.hex(0x6a50ad),size:4,depth:3))

        }
    }
}

struct SpeedHUD:View {
    @ObservedObject var radar:Radar
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(alignment:.firstTextBaseline,spacing:6) {
                Text(radar.district).font(.game(14)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(.white)
                Spacer(minLength:1)
                Text(String(format:"%03d",radar.speed)).font(.system(size:17,weight:.black,design:.monospaced)).foregroundStyle(Color.neon)
            }
            HStack(spacing:3) {
                ForEach(0..<15,id:\.self) { i in
                    Rectangle().fill(i*41<radar.speed ? (i>9 ? Color.pink : .neon) : Color.hex(0x444469)).frame(height:5)
                }
            }
        }.padding(.horizontal,4)
    }
}

struct PlayHUD:View {
    @ObservedObject var game:Game
    @State private var expanded = false
    let size:CGSize
    var body:some View {
        let w = size.width,h = size.height
        ZStack {
            HStack(alignment:.top,spacing:6) {
                Button {
                    expanded.toggle();game.touch()
                } label: {
                    MiniMap(radar:game.radar).frame(width:min(100,w*0.255),height:min(100,w*0.255)).contentShape(Rectangle())
                }.accessibilityLabel(L("街区地图","District map","エリアマップ","街區地圖"))
                VStack(spacing:6) {
                    HStack(spacing:5) {
                        Text(String(format:"%02d:%02d",game.seconds/60,game.seconds%60))
                            .font(.system(size:19,weight:.black,design:.monospaced))
                            .foregroundStyle(game.seconds<=10 ? Color.pink : Color.white)
                        Spacer(minLength:0)
                        if game.mode.loot { Glyph.bag.draw(18) }
                        Text(counter).font(.game(16)).foregroundStyle(Color.golden)
                    }.padding(.horizontal,5)
                    SpeedHUD(radar:game.radar)
                }.padding(.horizontal,9).padding(.bottom,3).frame(maxWidth:.infinity).frame(height:86).background(Tile(size:4,depth:3))
                IconButton(icon:.pause,label:L("暂停","Pause","一時停止","暫停")) { game.present(.pause) }
            }.padding(.horizontal,12).frame(width:w).position(x:w/2,y:max(109,h*0.135))
            if game.duo {
                NetworkBadge(link:game.link).padding(4).background(Cut(c:2).fill(.black.opacity(0.75)))
                    .position(x:w-47,y:max(162,h*0.19))
            }
            if let mission = game.mission {
                let text = game.goalReached ? L("沿绿箭头撤离","Follow the green arrow","緑の矢印で脱出","沿綠箭頭撤離"):mission.objective+"   \(game.objectiveCount)/\(mission.goal)"
                Text(text).font(.game(14)).lineLimit(1).minimumScaleFactor(0.72)
                    .foregroundStyle(game.goalReached ? Color.neon:Color.golden)
                    .padding(.horizontal,15).padding(.vertical,9).background(Cut(c:3).fill(.black.opacity(0.82)))
                    .position(x:w/2,y:max(179,h*0.222))
            } else if !game.event.isEmpty && !game.spectating {
                Text(game.event).font(.game(13)).foregroundStyle(Color.neon)
                    .padding(.horizontal,16).padding(.vertical,7).background(Cut(c:3).fill(.black.opacity(0.77)))
                    .position(x:w/2,y:max(176,h*0.216))
            }
            if game.extraction>0 || game.stormTime>0 && !game.spectating {
                let gate = game.extraction>0
                VStack(spacing:7) {
                    Text(gate ? L("撤离中 · 保持在圈内","Extracting · stay inside","脱出中・円の中に留まろう","撤離中 · 保持在圈內") : L("风暴逼近 · 回到红圈内","Storm! Return to red","嵐接近・赤い円へ戻ろう","風暴逼近 · 回到紅圈內")).font(.game(15))
                    ProgressView(value:min(1,gate ? game.extraction:game.stormTime/3))
                        .tint(gate ? Color.neon : Color.pink)
                }.padding(14).frame(width:212).background(Tile(edge:gate ? .neon:.pink))
                    .position(x:w/2,y:h*0.70)
            }
            if expanded && game.dig == nil {
                VStack(spacing:8) {
                    HStack {
                        Text(L("街区地图","District map","エリアマップ","街區地圖")).font(.game(19))
                        Text(L("对局继续中","Live","進行中","對局進行中")).font(.game(12)).foregroundStyle(Color.pink)
                        Spacer()
                        IconButton(icon:.close,label:L("收起地图","Close map","地図を閉じる","收起地圖")) { expanded = false;game.touch() }
                    }.padding(.horizontal,12)
                    MiniMap(radar:game.radar,details:true)
                        .frame(width:min(w*0.80,h*0.38),height:min(w*0.80,h*0.38))
                    Text(game.mode.loot ? L("绿框撤离  ·  紫星宝藏  ·  金色掉落","Green exit · violet target · gold loot","緑は出口・紫は目標・金は宝","綠框撤離  ·  紫星目標  ·  金色掉落"):L("金色是你  ·  亮红色为真人玩家","Gold is you · red marks players","金は自分・赤は対戦相手","金色是你  ·  亮紅色為真人玩家"))
                        .font(.game(13)).foregroundStyle(Color.neon)
                }.padding(.vertical,14).frame(width:min(w*0.90,378))
                    .background(Tile(edge:.neon)).position(x:w/2,y:h*0.51)
            }
            if let dig = game.dig {
                DigMeter(game:game,dig:dig).frame(width:w-28).position(x:w/2,y:h-max(81,h*0.107))
            } else {
                HStack(spacing:8) {
                    VStack(alignment:.leading,spacing:6) {
                        HStack(spacing:7) {
                            if game.notice.hasPrefix(L("获得","Got","入手","獲得")),let piece = game.finds.last { PixelsImage(piece.image,24) }
                            else if let worn = game.worn { PixelsImage(worn.image,21) }
                            Text(status).font(.game(15)).minimumScaleFactor(0.67).lineLimit(1)
                        }
                        Text(hint).font(.game(12,.bold)).foregroundStyle(Color.lilac).lineLimit(1).minimumScaleFactor(0.7)
                    }.foregroundStyle(game.warning ? Color.pink : .white)
                        .padding(.horizontal,14).padding(.bottom,3).frame(maxWidth:.infinity,alignment:.leading).frame(height:73)
                        .background(Tile(edge:game.warning ? .pink:.tea,size:5,depth:4))
                    if game.mode.loot && !game.spectating {
                        Button(action:game.world.requestDig) {
                            VStack(spacing:4) {
                                PixelsImage(BeastArt.item(3),26)
                                Text(game.cooldown>0 ? L("\(game.cooldown) 秒","\(game.cooldown)s","\(game.cooldown) 秒","\(game.cooldown) 秒"):game.blind ? L("盲挖","Blind dig","振動掘り","盲挖"):L("原地挖宝","Dig here","発掘","原地挖寶")).font(.game(13))
                            }.foregroundStyle(Color.ink).padding(.bottom,3)
                                .frame(width:78,height:73).background(Tile(color:.neon,edge:.hex(0x217bae),size:5,depth:5))
                        }.disabled(game.cooldown>0).opacity(game.cooldown>0 ? 0.58:1)
                    }
                }.frame(width:w-28).position(x:w/2,y:h-max(70,h*0.088))
            }
        }
    }
    var counter:String {
        if game.mode.loot { return "\(game.finds.count)" }
        return game.mode == .survival ? L("\(game.alive) 存活","\(game.alive) left","残り\(game.alive)","\(game.alive) 存活") : L("\(game.score) 分","\(game.score) pts","\(game.score) 点","\(game.score) 分")
    }
    var status:String {
        if let ending = game.ending { return ending.title+L(" · 观战中"," · watching"," ・観戦中"," · 觀戰中") }
        if game.warning { return L("平台边缘，注意坠落！","Edge! Watch your step!","端に注意！","平台邊緣，注意墜落！") }
        if !game.notice.isEmpty { return game.notice }
        if game.seconds>game.mode.duration-5 { return Species.names[game.book.beast]+L(" · 黄色箭头是你"," · yellow arrow is you"," ・黄色い矢印が自分"," · 黃色箭頭是你") }
        if game.mode == .rumble { return L("第 \(game.position) 名  ·  主动撞击得分","#\(game.position)  ·  Ram to score","\(game.position) 位・体当たりで得点","第 \(game.position) 名  ·  主動撞擊得分") }
        if game.mode == .survival { return L("守住红圈，留到最后","Stay inside the red ring","赤い円に残ろう","守住紅圈，留到最後") }
        if let saved = game.insured { return L("安全格  ","Safe  ","保証  ","保險格  ")+saved.name+L("  ·  待撤 \(max(0,game.finds.count-1))","  ·  \(max(0,game.finds.count-1)) at risk"," ・未確保 \(max(0,game.finds.count-1))","  ·  待撤 \(max(0,game.finds.count-1))") }
        return L("碰撞 \(game.hits) 次  ·  ","Hits \(game.hits)  ·  ","衝突 \(game.hits) 回 ・","碰撞 \(game.hits) 次  ·  ")+(game.worn?.name ?? L("饰品已掉落","Gear dropped","装備落下","飾品已掉落"))
    }
    var hint:String {
        if game.spectating { return game.guest ? L("可从暂停菜单结算离场","Pause to leave","一時停止で退出可能","可從暫停選單結算離場") : L("你是房主，等待其他玩家结算","Host · waiting for others","ホスト・終了を待とう","你是房主，等待其他玩家結算") }
        if let m = game.mission,!game.goalReached {
            if m.excavation { return L("紫色圆环内挖宝 · 每层双震停手","Dig in violet · stop at two taps","紫の輪で発掘・振動2回で止めよう","紫色圓環內挖寶 · 每層雙震停手") }
            if m.giant {
                switch m.pattern {
                case .twin:return L("双冲 · 闪两次，或引它撞墙","Dodge twice or bait a wall hit","二連突進・2回よけよう","雙衝 · 閃兩次，或引牠撞牆")
                case .intercept:return L("预判 · 红线出现后急刹","Brake when the red line appears","赤い線で急停止","預判 · 紅線出現後急煞")
                case .orbit:return L("绕行 · 注意两侧，沿墙闪避","Watch both sides. Dodge near walls.","左右に注意・壁際で回避","繞行 · 注意兩側，沿牆閃避")
                case .straight:return m.pattern.instruction
                }
            }
        }
        if !game.finds.isEmpty { return game.mode == .pairs ? L("跟随绿箭头 · 同队一起撤离只需 1.5 秒","Green arrow · leave together in 1.5s","緑の矢印へ・ペアなら1.5秒","跟隨綠箭頭 · 同隊一起撤離只需 1.5 秒"):L("跟随绿箭头，到出口停留 3 秒","Follow green · hold inside for 3s","緑の矢印へ・出口で3秒","跟隨綠箭頭，到出口停留 3 秒") }
        if game.mode == .pairs { return L("青色为队友 · 一起撤离速度翻倍","Cyan teammate · leave faster together","水色は味方・ペアで早く脱出","青色為隊友 · 一起撤離速度翻倍") }
        if game.duo { return L("\(game.roster.count) 人联机   ·   ","\(game.roster.count) players  ·  ","\(game.roster.count) 人 ・","\(game.roster.count) 人連線   ·   ")+game.mode.title }
        return L("倾斜移动  ·  反向急刹  ·  连摇超频","Tilt to move · shake to dash","傾けて移動・振ってダッシュ","傾斜移動  ·  反向急煞  ·  連搖超頻")
    }
}

struct DigMeter:View {
    @ObservedObject var game:Game
    let dig:Excavation
    var body:some View {
        let show = dig.ready && !dig.blind
        HStack(spacing:14) {
            VStack(spacing:10) {
                Text(dig.blind ? L("盲挖  /  靠触觉找宝藏","Blind dig · feel the taps","振動で宝を探そう","盲挖  /  靠觸覺找寶藏") : show ? L("双震！现在停下","Two taps! Stop now","振動2回！止めよう","雙震！現在停下") : dig.stratum+L("  /  轻摇挖宝","  /  Shake gently","  /  軽く振ろう","  /  輕搖挖寶"))
                    .font(.game(17)).foregroundStyle(show ? Color.golden : .white)
                if !dig.blind {
                    GeometryReader { box in
                        ZStack(alignment:.leading) {
                            Rectangle().fill(Color.hex(0x393657))
                            Rectangle().fill(Color.neon).frame(width:box.size.width*dig.progress)
                            Rectangle().fill(Color.golden).frame(width:box.size.width*dig.width).offset(x:box.size.width*dig.target)
                            Rectangle().fill(.white).frame(width:6,height:22).overlay(Rectangle().stroke(Color.ink,lineWidth:2)).offset(x:box.size.width*dig.progress-3)
                        }.frame(height:14)
                    }.frame(height:14)
                }
                Text(dig.heat>0.25 ? L("力度太大，放轻一点","Too strong! Go gently","少し弱めよう","力度太大，放輕一點") : dig.blind ? L("连续轻摇，感到两下清晰短震就停","Shake gently. Stop at two taps.","軽く振り、振動2回で止めよう","連續輕搖，感到兩下清晰短震就停") : L("双震或进入亮黄色区域时停手","Stop on yellow or two taps.","黄色か振動2回で止めよう","雙震或進入亮黃色區域時停手"))
                    .font(.game(12,.bold)).foregroundStyle(dig.heat>0.25 ? Color.pink:Color.lilac)
            }.frame(maxWidth:.infinity)
            IconButton(icon:.close,label:L("取消挖掘","Cancel dig","発掘を中止","取消挖掘")) { game.world.cancelDig() }
        }.padding(.horizontal,18).padding(.bottom,4).frame(height:106)
            .background(Tile(edge:show ? .golden : .neon))
    }
}
