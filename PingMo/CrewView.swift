import SwiftUI

enum RushLabels {
    static var title:String { L("30 秒挑战","Rush 30","30秒チャレンジ","30 秒挑戰") }
    static var bond:String { L("亲密度","Bond","きずな","親密度") }
    static var close:String { L("关闭","Close","閉じる","關閉") }
    static var best:String { L("最高分","Best","ベスト","最高分") }
    static var points:String { L("得分","Score","スコア","得分") }
    static var combo:String { L("连击","Combo","コンボ","連擊") }
}

/// Shared selector. A choice is also the active partner when returning to camp.
struct BuddyStrip:View {
    @ObservedObject var game:Game
    var body:some View {
        HStack(spacing:5) {
            ForEach(0..<6,id:\.self) { i in
                let current = game.book.beast == i
                Button { game.chooseBeast(i) } label: {
                    VStack(spacing:1) {
                        PixelsImage(BeastArt.image(i),36)
                        Text("Lv.\(game.rush.level(i))").font(.game(11))
                            .foregroundStyle(current ? Color.neon:.lilac)
                    }.frame(maxWidth:.infinity).frame(height:67)
                        .background(Tile(color:current ? .hex(0x383468):.paper,edge:current ? .neon:.tea,size:3,depth:3))
                }.accessibilityLabel(Species.names[i])
                    .accessibilityAddTraits(current ? .isSelected:[])
            }
        }
    }
}

struct CrewView:View {
    @ObservedObject var game:Game
    @State private var action = 0
    @State private var replay = 0
    private let poses:[BeastMood] = [.idle,.dash,.dig,.victory,.rest]
    private var b:Int { game.book.beast }
    private var level:Int { game.rush.level(b) }
    private var color:Color { .hex(StyleShop.tint(4,0,beast:b)) }
    var body:some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                LinearGradient(colors:[.hex(0x302353),.ink,.hex(0x23173d)],startPoint:.top,endPoint:.bottom)
                VStack(spacing:12) {
                    HStack {
                        VStack(alignment:.leading,spacing:3) {
                            Text("PINGMO   /   0\(b+1)   •   06").font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(color)
                            Text(L("伙伴档案","Buddies","仲間の記録","夥伴檔案")).font(.game(26))
                        }
                        Spacer()
                        IconButton(icon:.close,label:RushLabels.close,action:game.dismiss)
                    }
                    BuddyStrip(game:game)
                    ScrollView(showsIndicators:false) {
                        VStack(spacing:12) {
                            portrait
                            HStack(spacing:5) {
                                ForEach(poses.indices,id:\.self) { i in poseButton(i) }
                            }
                            track
                            records
                        }
                    }
                    HStack {
                        GameButton(text:L("换装","Gear","着替え","換裝"),primary:false) { game.present(.gear) }
                        GameButton(text:RushLabels.title) { game.present(.rush) }
                    }
                }.frame(width:min(408,geo.size.width-32)).padding(.top,h>750 ? 65:32).padding(.bottom,h>750 ? 34:14)
            }.foregroundStyle(.white)
        }.onChange(of:b) { _ in action = 0 }
    }

    private var portrait:some View {
        ZStack {
            Image(uiImage:RushArt.floor(RushCourse.allCases[b%3])).interpolation(.none)
                .resizable().scaledToFill().frame(height:166,alignment:.top).opacity(0.74)
            LinearGradient(colors:[.clear,.ink.opacity(0.78),.ink],startPoint:.top,endPoint:.bottom)
            HStack(spacing:12) {
                BeastReaction(b,poses[action],size:106).id(replay)
                    .shadow(color:color.opacity(0.46),radius:12)
                VStack(alignment:.leading,spacing:8) {
                    Text(Residents.label(b)).font(.game(21)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(Species.traits[b]).font(.game(14,.bold)).foregroundStyle(Color.lilac)
                    Text(Personality.line(b,poses[action])).font(.game(15)).foregroundStyle(color)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,16).padding(.top,22)
        }.frame(height:166).clipShape(Cut(c:6)).overlay(Cut(c:6).stroke(level==5 ? Color.golden:color,lineWidth:2).padding(1))
    }
    private func poseButton(_ i:Int) -> some View {
        let names = [L("待机","Idle","待機","待機"),L("冲刺","Dash","加速","衝刺"),L("挖宝","Dig","発掘","挖寶"),L("庆祝","Win","勝利","慶祝"),L("小憩","Nap","昼寝","小憩")]
        return Button {
            action = i;replay += 1;game.touch()
        } label: {
            Text(names[i]).font(.game(14)).foregroundStyle(action==i ? Color.ink:.white)
                .frame(maxWidth:.infinity).frame(height:44)
                .background(Cut(c:4).fill(action==i ? color:Color.hex(0x3b3164)))
        }
    }
    private var track:some View {
        let points = game.rush.xp(b)
        let next = RushBook.levels[min(4,level)]
        return VStack(alignment:.leading,spacing:10) {
            HStack {
                Glyph.heart.draw(21)
                Text(RushLabels.bond+"   Lv.\(level)").font(.game(18))
                Spacer()
                Text(level<5 ? "\(points) / \(next)":"MAX").font(.game(16)).foregroundStyle(Color.pink)
            }
            HStack(spacing:5) {
                ForEach(1..<5,id:\.self) { n in
                    let lo = RushBook.levels[n-1],hi = RushBook.levels[n]
                    ProgressView(value:Double(min(hi-lo,max(0,points-lo))),total:Double(hi-lo)).tint(.pink)
                }
            }
            Text(L("一起完成对局或挑战摘星，提升亲密度。满级获得金色档案边框。","Finish runs or earn Rush stars together. Max bond unlocks a gold portrait frame.","一緒にプレイして星を集めよう。最大レベルで金の額縁が解放。","一起完成對局或挑戰摘星，提升親密度。滿級獲得金色檔案邊框。")).font(.game(13,.medium)).foregroundStyle(Color.lilac).fixedSize(horizontal:false,vertical:true)
            Button { game.present(.styles) } label: {
                HStack {
                    ForEach(0..<3,id:\.self) { i in
                        Rectangle().fill(Color.hex(StyleShop.tint(4,Double(i)/17,beast:b))).frame(width:7,height:14)
                    }
                    Text(L("Lv.3 搭档轨迹","Lv.3 Bond trail","Lv.3 きずなの軌跡","Lv.3 搭檔軌跡"))
                    Spacer()
                    Text(level>=3 ? "✓   ›":L("预览  ›","Preview  ›","試着  ›","預覽  ›"))
                }.font(.game(14)).foregroundStyle(Color.neon).padding(.horizontal,12).frame(height:42)
                    .background(Cut(c:3).fill(Color.ink))
            }
        }.padding(16).background(Tile(size:5))
    }
    private var records:some View {
        HStack {
            ForEach(RushCourse.allCases,id:\.rawValue) { course in
                let score = game.rush.record(course,b)?.score ?? 0
                VStack(spacing:5) {
                    Text(course.title).font(.game(13)).foregroundStyle(Color.hex(course.color))
                    Text(score>0 ? "\(score)":"—").font(.game(19))
                    RushStars(count:course.stars(score))
                }.frame(maxWidth:.infinity)
            }
        }.padding(.vertical,12).background(Cut(c:4).fill(Color.paper))
    }
}

struct RushStars:View {
    let count:Int
    var size:CGFloat = 14
    var body:some View {
        HStack(spacing:3) {
            ForEach(0..<3,id:\.self) { i in
                Image(systemName:"star.fill").font(.system(size:size,weight:.heavy))
                    .foregroundStyle(i<count ? Color.hex(0xffd54a):Color.hex(0x524872))
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel("\(count) / 3 ★")
    }
}
