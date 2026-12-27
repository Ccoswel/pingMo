import SwiftUI

enum Residents {
    static let aliases = ["Momo","Poko","Zip","Pip","Lulu","Bolt"]
    static func label(_ i:Int) -> String {
        let name = Species.names[i]
        return name == aliases[i] ? name : "\(name) · \(aliases[i])"
    }
    static func line(_ i:Int, alternate:Bool) -> String {
        let first = [
            L("夜宵到了吗？我留了半份给你。","Is supper here? I saved you half.","夜食まだ？半分残してあるよ。","宵夜到了嗎？我留了半份給你。"),
            L("看好啦！这一跳能摸到月亮！","Watch! I can bounce to the moon!","見て！月まで跳べるよ！","看好啦！這一跳能摸到月亮！"),
            L("从沙发冲到门口，我只要一秒！","Sofa to the door in one second!","ソファから玄関まで1秒！","從沙發衝到門口，我只要一秒！"),
            L("转三圈，再来个急停！","Three spins, then a perfect stop!","くるくる回って、ピタッ！","轉三圈，再來個急停！"),
            L("慢慢来，窗外的灯会游泳。","Slow down. The lights are swimming.","ゆっくりね。明かりが泳いでるよ。","慢慢來，窗外的燈會游泳。"),
            L("扫描完毕。需要一个拥抱。","Scan complete. Hug required.","スキャン完了。ハグが必要です。","掃描完畢。需要一個擁抱。")
        ]
        let second = [
            L("嘘，别吵醒打盹的队友。","Shh. Let the others nap.","しーっ。みんなお昼寝中だよ。","噓，別吵醒打盹的隊友。"),
            L("地毯也能当蹦床！","This rug is a trampoline!","このラグ、跳ねるよ！","地毯也能當彈床！"),
            L("开始倒数吧，我已经回来了。","Start the countdown. I’m back already.","カウントして。もう戻ったよ。","開始倒數吧，我已經回來了。"),
            L("刚才那支舞叫什么好呢？","What should we call that dance?","今のダンス、名前は何にする？","剛才那支舞叫什麼好呢？"),
            L("把今天的宝物摆上架子吧。","Show off today’s finds on the shelf.","今日の宝物を飾ろうよ。","把今天的寶物擺上架子吧。"),
            L("沙发承重测试，合格。","Sofa load test passed.","ソファの耐荷重テスト、合格。","沙發承重測試，合格。")
        ]
        return alternate ? second[i] : first[i]
    }
}

private enum RoomPurchase {
    case furniture(Int)
    case decor(RoomDecor.Change)
    func cost(in book:CollectionBook) -> Int? {
        switch self {
        case .furniture(let id): return book.furnishingPrice(id)
        case .decor(let change): return book.decor.price(change)
        }
    }
    func apply(to book:inout CollectionBook) -> Bool {
        switch self {
        case .furniture(let id): return book.furnish(id)
        case .decor(let change): return book.customize(change)
        }
    }
}
private struct RoomQuote {
    let purchase:RoomPurchase
    let name:String
    let cost:Int
}

struct Habitat:View {
    @ObservedObject var game:Game
    @State private var category = 0
    @State private var slot = 0
    @State private var resident:Int?
    @State private var interaction = Date.distantPast
    @State private var alternate = false
    @State private var requested:RoomQuote?
    @State private var zone = RoomDecor.Zone.lights
    @State private var sample = 0
    private var finish:Int { max(0,sample-1)/RoomDecor.hues.count }
    private var dye:RoomDecor.Change { .dye(zone,sample) }
    private var preview:RoomDecor {
        let saved = game.book.decor
        return category == 6 ? saved.preview(dye) ?? saved : saved
    }
    private func choose(_ zone:RoomDecor.Zone) {
        self.zone = zone
        sample = game.book.decor.swatch(zone)
    }
    private func showCategory(_ id:Int) {
        if id == 6 && category != id {
            choose([0:.sky,1:.sofa,2:.rug][category] ?? .lights)
        }
        category = id
        resident = nil
        game.touch()
    }
    private func exchange(_ purchase:RoomPurchase,_ label:String) {
        guard let cost = purchase.cost(in:game.book),cost <= game.book.materials else { return }
        let quote = RoomQuote(purchase:purchase,name:label,cost:cost)
        if cost == 0 { apply(quote) }
        else { requested = quote }
    }
    private func apply(_ quote:RoomQuote) {
        // Validate again when the player accepts the alert. Previewing never writes.
        var book = game.book
        guard quote.purchase.cost(in:book) == quote.cost, quote.purchase.apply(to:&book) else { return }
        game.book = book
        if case .decor(.expand) = quote.purchase { slot = book.shelf.count - 1 }
        if quote.cost > 0 {
            game.sound.play(.treasure)
            game.stats.log("apartment.parts",by:quote.cost)
            game.stats.save()
        }
        resident = nil
        game.touch()
    }
    private var categories:[String] {
        [L("窗景","Sky","窓","窗景"),L("沙发","Sofa","ソファ","沙發"),L("地毯","Rug","ラグ","地毯"),
         L("娱乐","Play","遊び","娛樂"),L("绿植","Plants","植物","綠植"),L("陈列","Shelf","展示","陳列"),L("染色","Dye","染色","染色")]
    }
    private var designs:[String] {
        [L("月光城","Moon City","月の街","月光城"),L("落日飞车","Sunset","夕暮れ","落日飛車"),L("极光湾","Aurora","オーロラ","極光灣"),
         L("覆盆子","Berry","ベリー","覆盆子"),L("冰薄荷","Ice Mint","ミント","冰薄荷"),L("橘子汽水","Orange Pop","オレンジ","橘子汽水"),
         L("猫爪软垫","Cat Nap","お昼寝","貓爪軟墊"),L("星际轨道","Orbit","軌道","星際軌道"),L("海盐棋盘","Sea Tiles","潮風","海鹽棋盤"),
         L("节拍音响","Beat Box","スピーカー","節拍音響"),L("街机厅","Arcade","ゲーム機","街機廳"),L("金鱼缸","Fish Tank","金魚鉢","金魚缸"),
         L("薄荷盆栽","Mint Bush","ミントの鉢","薄荷盆栽"),L("夜樱","Sakura","夜桜","夜櫻"),L("蓝仙人掌","Cactus","サボテン","藍仙人掌")]
    }
    private func chat(_ i:Int) {
        game.touch()
        alternate = resident == i && !alternate
        resident = i
        interaction = .now
    }
    private func display(_ i:Int) {
        game.touch()
        resident = nil
        category = 5
        slot = i
    }
    var body: some View {
        GeometryReader { outer in
            let h = outer.size.height
            let small = h < 720
            let sceneWidth = min(outer.size.width-24,452,h*(small ? 0.46 : 0.49))
            ZStack {
                LinearGradient(colors:[Color.hex(0x231b4f),.hex(0x100c2d),.hex(0x080820)],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
                VStack(spacing:small ? 6:10) {
                    header
                    ApartmentScene(room:game.book.room, decor:preview, exhibits:exhibits, slot:category == 5 ? slot : nil,
                                   selected:resident, interaction:interaction, chat:chat, display:display)
                        .frame(width:sceneWidth,height:sceneWidth*0.88)
                        .clipShape(Cut(c:5)).overlay(Cut(c:5).stroke(Color.hex(0x8366d1),lineWidth:2))
                    message.frame(height:small ? 44 : 52)
                    HStack(spacing:3) {
                        ForEach(categories.indices,id:\.self) { i in
                            Button { showCategory(i) } label: {
                                Text(categories[i]).font(.game(14)).lineLimit(1).minimumScaleFactor(0.65)
                                    .foregroundStyle(category == i ? Color.ink : Color.lilac)
                                    .frame(maxWidth:.infinity).frame(height:44)
                                    .background(Cut(c:3).fill(category == i ? Color.neon : .hex(0x29214f)))
                            }.accessibilityAddTraits(category == i ? .isSelected : [])
                        }
                    }
                    ScrollView {
                        if category == 5 { caseContents }
                        else if category == 6 { dyePicker }
                        else { designPicker }
                    }.id(category)
                }
                .padding(.horizontal,12)
                .padding(.top,h > 760 ? max(54,h*0.066) : 21)
                .padding(.bottom,h > 760 ? 26 : 10)
                .frame(maxWidth:490).foregroundStyle(.white)
            }
        }
        .alert(L("确认兑换？","Unlock for your room?","素材を交換しますか？","確認兌換？"),isPresented:Binding(
            get:{ requested != nil },set:{ if !$0 { requested = nil } }
        ),presenting:requested) { quote in
            Button(L("取消","Cancel","キャンセル","取消"),role:.cancel) {}
            Button(L("兑换","Unlock","交換","兌換")) { apply(quote) }
        } message: { quote in
            let balance = game.book.materials - quote.cost
            Text(quote.name + "\n" + L("消耗 \(quote.cost) 材料，剩余 \(balance)。永久解锁。","Spend \(quote.cost) parts to keep this upgrade. You’ll have \(balance) left.","素材を \(quote.cost) 個使って永久に解放。残り \(balance) 個。","消耗 \(quote.cost) 材料，剩餘 \(balance)。永久解鎖。"))
        }
    }
    private var exhibits:[Treasure?] {
        game.book.shelf.map { id in game.book.items.first { $0.uuid == id } }
    }
    private var header:some View {
        HStack(spacing:10) {
            Text(L("我的公寓","My apartment","マイルーム","我的公寓")).font(.game(24,.black)).lineLimit(1).minimumScaleFactor(0.72)
            Spacer(minLength:1)
            HStack(spacing:5) {
                PixelsImage(BeastArt.item(Treasure.materialStyle),23)
                Text(String(game.book.materials)).font(.system(size:17,weight:.bold,design:.monospaced)).foregroundStyle(Color.neon)
            }.accessibilityLabel(L("材料","Parts","素材","材料") + " \(game.book.materials)")
            IconButton(icon:.close,label:L("关闭公寓","Close apartment","閉じる","關閉公寓"),action:game.dismiss)
        }
    }
    private var message:some View {
        HStack(spacing:10) {
            if let resident {
                BeastReaction(resident,.victory,size:34)
                VStack(alignment:.leading,spacing:3) {
                    Text(Residents.label(resident)).font(.game(13)).foregroundStyle(Color.neon)
                    Text(Residents.line(resident,alternate:alternate)).font(.game(14,.bold)).lineLimit(2).minimumScaleFactor(0.73)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Button { self.resident = nil;game.touch() } label: {
                    Glyph.close.draw(14,light:true).frame(width:40,height:40).contentShape(Rectangle())
                }.accessibilityLabel(L("收起对话","Close chat","会話を閉じる","收起對話"))

            } else if category == 5 {
                Text(L("展台","Shelf","展示台","展台")).font(.game(14)).foregroundStyle(Color.neon)
                HStack(spacing:4) {
                    ForEach(game.book.shelf.indices,id:\.self) { i in
                        Button { display(i) } label: {
                            Text("0\(i+1)").font(.game(14)).foregroundStyle(slot == i ? Color.ink : .lilac)
                                .frame(maxWidth:52).frame(height:40).background(Cut(c:3).fill(i == slot ? Color.golden : .tea))
                        }.accessibilityAddTraits(i == slot ? .isSelected : [])
                    }
                }
            } else if category == 6 {
                zones
            } else {
                Glyph.heart.draw(21)
                Text(L("点碰碰兽打招呼，点窗前展台摆放藏品。","Tap a beast to say hi or a shelf to display a find.","仲間をタップして挨拶。窓辺の棚には宝物を飾れます。","點碰碰獸打招呼，點窗前展台擺放藏品。"))
                    .font(.game(14,.bold)).foregroundStyle(Color.lilac).minimumScaleFactor(0.72).lineLimit(2)
            }
            Spacer(minLength:0)
        }.padding(.horizontal,10).frame(maxWidth:.infinity,maxHeight:.infinity).background(Cut(c:4).fill(Color.paper))
    }
    private var designPicker:some View {
        let group = min(4,category)
        return VStack(spacing:9) {
            HStack(spacing:7) {
                ForEach(0..<3,id:\.self) { offset in
                    let id = group*3+offset
                    let active = game.book.room[group] == id
                    let cost = game.book.furnishingPrice(id)
                    let enough = game.book.materials >= cost
                    Button {
                        exchange(.furniture(id),designs[id])
                    } label: {
                        VStack(spacing:5) {
                            Image(uiImage:HabitatArt.thumbnail(id)).interpolation(.none).resizable().scaledToFit().frame(height:56)
                            Text(designs[id]).font(.game(14)).lineLimit(1).minimumScaleFactor(0.76)
                            HStack(spacing:4) {
                                if cost > 0 {
                                    PixelsImage(BeastArt.item(Treasure.materialStyle),15)
                                    Text("\(cost)")
                                } else {
                                    Text(active ? L("已摆放","Placed","配置中","已擺放") : L("摆放","Place","配置","擺放"))
                                }
                            }.font(.game(13)).foregroundStyle(enough ? Color.neon : .pink)
                        }.padding(7).frame(maxWidth:.infinity).frame(height:128)
                            .background(Cut(c:4).fill(active ? Color.hex(0x213557) : Color.paper))
                            .overlay(Cut(c:4).stroke(active ? Color.neon : Color.tea,lineWidth:active ? 2 : 1))
                    }.disabled(active || !enough)
                }
            }.padding(2)
            Text(L("在工坊回收重复饰品，即可获得材料。","Recycle duplicate accessories in the Atelier to get parts.","工房で重複した品を分解して素材を獲得。","在工坊回收重複飾品，即可獲得材料。"))
                .font(.game(12,.medium)).foregroundStyle(Color.lilac).multilineTextAlignment(.center)
        }
    }
    @ViewBuilder private var caseContents:some View {
        let change = RoomDecor.Change.expand(game.book.decor.expansions+1)
        if let cost = game.book.decor.price(change) {
            let target = game.book.shelf.count+1
            let enough = game.book.materials >= cost
            let label = L("扩建展台 0\(target)","Add shelf 0\(target)","展示台 0\(target) を追加","擴建展台 0\(target)")
            Button { exchange(.decor(change),label) } label: {
                HStack(spacing:6) {
                    Text("+  " + label).foregroundStyle(Color.neon)
                    Spacer()
                    PixelsImage(BeastArt.item(Treasure.materialStyle),18)
                    Text("\(cost)").foregroundStyle(enough ? Color.golden:.pink)
                }.font(.game(15)).padding(.horizontal,14).frame(height:44).background(Cut(c:4).fill(Color.paper))
            }.disabled(!enough).accessibilityLabel(label).accessibilityValue("\(cost)")
        }
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:7),count:4),spacing:7) {
            Button { game.book.exhibit(nil,at:slot); game.touch() } label: {
                VStack(spacing:7) {
                    Glyph.close.draw(15,light:true)
                    Text(L("取下","Clear","外す","取下")).font(.game(13))
                }.frame(maxWidth:.infinity).frame(height:92).background(Cut(c:3).fill(Color.paper))
            }
            ForEach(game.book.items) { item in
                let selected = game.book.shelf[slot] == item.uuid
                Button {
                    game.book.exhibit(item,at:slot)
                    game.touch()
                    resident = nil
                } label: {
                    VStack(spacing:4) {
                        PixelsImage(item.image,40)
                        Text(item.name).font(.game(12)).lineLimit(1).minimumScaleFactor(0.65)
                        Text(String(format:"#%03d",item.serial)).font(.game(11)).foregroundStyle(Color.lilac)
                    }.frame(maxWidth:.infinity).frame(height:92)
                        .background(Cut(c:3).fill(Color.paper))
                        .overlay(Cut(c:3).stroke(selected ? Color.neon : .tea,lineWidth:selected ? 2 : 1))
                }
            }
        }.padding(2)
    }
}

private extension Habitat {
    func title(_ target:RoomDecor.Zone) -> String {
        switch target {
        case .lights: return L("灯光","Lights","照明","燈光")
        case .sky: return categories[0]
        case .sofa: return categories[1]
        case .rug: return categories[2]
        }
    }
    var surface:[String] {
        [L("霓虹","Neon","ネオン","霓虹"),L("雾面","Frost","すりガラス","霧面"),
         L("暗纹","Weave","織り","暗紋"),L("星闪","Glitter","星屑","星閃")]
    }
    func hue(_ n:Int) -> String {
        guard n>0 else { return L("原色","Original","初期色","原色") }
        let palette = [
            L("樱桃","Cherry","チェリー","櫻桃"),L("蜜橙","Orange","オレンジ","蜜橙"),
            L("琥珀","Amber","琥珀","琥珀"),L("青柠","Lime","ライム","青檸"),
            L("翡翠","Jade","翡翠","翡翠"),L("薄荷","Mint","ミント","薄荷"),
            L("冰川","Ice","アイス","冰川"),L("钴蓝","Cobalt","コバルト","鈷藍"),
            L("鸢尾","Iris","アイリス","鳶尾"),L("葡萄","Grape","ぶどう","葡萄"),
            L("兰花","Orchid","蘭","蘭花"),L("桃粉","Peach","ピーチ","桃粉")
        ]
        return palette[(n-1)%palette.count]
    }
    var zones:some View {
        ForEach(RoomDecor.Zone.allCases,id:\.rawValue) { target in
            let active = target == zone
            let color = preview.color(target)
            Button { choose(target);game.touch() } label: {
                HStack(spacing:4) {
                    if let color {
                        Rectangle().fill(Color.hex(color)).frame(width:8,height:8)
                    }
                    Text(title(target)).font(.game(14)).foregroundStyle(active ? Color.neon:.lilac)
                        .lineLimit(1).minimumScaleFactor(0.72)
                }.frame(maxWidth:.infinity).frame(height:40)
                    .background(Cut(c:3).fill(active ? Color.hex(0x214160):Color.paper))
            }.accessibilityLabel(title(target)).accessibilityAddTraits(active ? .isSelected : [])
        }
    }
    var dyePicker:some View {
        VStack(spacing:6) {
            HStack(spacing:4) {
                ForEach(surface.indices,id:\.self) { i in
                    let active = sample > 0 && finish == i
                    Button {
                        let color = max(0,sample-1)%RoomDecor.hues.count
                        sample = 1 + i*RoomDecor.hues.count + color
                        game.touch()
                    } label: {
                        Text(surface[i]).font(.game(14)).foregroundStyle(active ? Color.ink:.white)
                            .lineLimit(1).minimumScaleFactor(0.72)
                            .frame(maxWidth:.infinity).frame(height:40)
                            .background(Cut(c:3).fill(active ? Color.neon:Color.hex(0x382c66)))
                    }.accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:6),spacing:3) {
                ForEach(RoomDecor.hues.indices,id:\.self) { i in
                    colorButton(1+finish*RoomDecor.hues.count+i)
                }
            }
            dyeOrder
            Text(L("点颜色预览。解锁后可在同一区域免费切换。","Tap a color to preview. Unlocked colors are reusable in this area.","タップで試着。この場所で解放済みの色は何度でも使えます。","點顏色預覽。解鎖後可在同一區域免費切換。"))
                .foregroundStyle(Color.lilac).font(.game(12,.medium)).multilineTextAlignment(.center)
        }.padding(.horizontal,2)
    }
    func colorButton(_ n:Int) -> some View {
        let selected = sample == n
        let owned = game.book.decor.owns(zone,n)
        let color = Color.hex(RoomDecor.color(n) ?? Art.ink)
        return Button { sample = n; game.touch() } label: {
            ZStack {
                Cut(c:3).fill(color).padding(4)
                if owned {
                    Text("✓").font(.game(18)).foregroundStyle(.white).shadow(color:Color.ink,radius:1)
                }
            }
            .frame(maxWidth:.infinity).frame(height:42).contentShape(Rectangle())
            .overlay(Cut(c:3).stroke(selected ? Color.white:Color.clear,lineWidth:2))
        }
        .accessibilityLabel(hue(n))
        .accessibilityValue(owned ? L("已解锁","Owned","解放済み","已解鎖") : "\(RoomDecor.finishes[finish])")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    var dyeOrder:some View {
        let cost = game.book.decor.price(dye) ?? 0
        let active = game.book.decor.swatch(zone) == sample
        let enough = game.book.materials >= cost
        let action = active ? L("已使用","Applied","使用中","已使用") : cost == 0 ?
            L("使用","Apply","使う","使用") : L("兑换","Unlock","交換","兌換")
        return HStack(spacing:8) {
            Button { sample = 0;game.touch() } label: {
                Text(hue(0)).foregroundStyle(Color.lilac).padding(.horizontal,11)
                    .frame(height:44).background(Cut(c:3).fill(Color.paper))
            }
            VStack(alignment:.leading,spacing:2) {
                Text(title(zone)+" · "+hue(sample)).foregroundStyle(Color.white)
                if !active {
                    Text(L("预览中","Preview","プレビュー","預覽中")).font(.game(11)).foregroundStyle(Color.lilac)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
            Button { exchange(.decor(dye),title(zone)+" · "+surface[finish]+" · "+hue(sample)) } label: {
                HStack(spacing:4) {
                    if cost > 0 {
                        PixelsImage(BeastArt.item(Treasure.materialStyle),16)
                        Text("\(cost)")
                    }
                    Text(action)
                }.foregroundStyle(!enough ? Color.pink : active ? .lilac:.ink)
                    .padding(.horizontal,13).frame(height:44)
                    .background(Cut(c:4).fill(active || !enough ? Color.paper:.golden))
            }.disabled(active || !enough).accessibilityLabel(action).accessibilityValue("\(cost)")
        }.font(.game(14)).lineLimit(1).minimumScaleFactor(0.72)
    }
}

private struct ApartmentScene:View {
    let room:[Int]
    let decor:RoomDecor
    let exhibits:[Treasure?]
    let slot:Int?
    let selected:Int?
    let interaction:Date
    let chat:(Int) -> Void
    let display:(Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    private let positions:[CGPoint] = [
        CGPoint(x:80,y:103), CGPoint(x:125,y:107), CGPoint(x:36,y:126),
        CGPoint(x:162,y:129), CGPoint(x:73,y:148), CGPoint(x:123,y:147)
    ]
    var body:some View {
        GeometryReader { proxy in
            let unit = proxy.size.width/200
            let backdrop = HabitatArt.room(room,decor:decor)
            let glints = RoomDecor.Zone.allCases.filter(decor.sparkles).flatMap(HabitatArt.glints)
            ZStack {
                Image(uiImage:backdrop).interpolation(.none).resizable()
                if !glints.isEmpty && !reduce {
                    glitter(glints,unit:unit)
                }
                ForEach(exhibits.indices,id:\.self) { i in
                    let point = HabitatArt.displays[i]
                    Button { display(i) } label: {
                        ZStack {
                            if let exhibit = exhibits[i] {
                                PixelsImage(exhibit.image,21*unit)
                            } else {
                                Text("+").font(.game(13*unit)).foregroundStyle(Color.neon)
                            }
                        }.frame(width:27*unit,height:24*unit).contentShape(Rectangle())
                            .overlay(Cut(c:2).stroke(slot==i ? Color.golden : .clear,lineWidth:2))
                    }
                    .position(x:CGFloat(point.0)*unit,y:CGFloat(point.1)*unit)
                    .accessibilityLabel(L("展台","Shelf","展示台","展台") + " \(i+1) " + (exhibits[i]?.name ?? ""))
                }
                TimelineView(.animation(minimumInterval:1.0/18,paused:reduce)) { clock in
                    ZStack {
                        ForEach(positions.indices,id:\.self) { i in
                            resident(i,at:clock.date,unit:unit)
                        }
                    }
                }
            }
        }
    }
    private func glitter(_ points:[(Int,Int)], unit:CGFloat) -> some View {
        TimelineView(.animation(minimumInterval:0.14)) { tick in
            let frame = Int(tick.date.timeIntervalSinceReferenceDate*7)
            Canvas { context,_ in
                for (n,point) in points.enumerated() {
                    let phase = (n*11+frame)%17
                    if phase >= 5 { continue }
                    let r = CGFloat(5-abs(2-phase))
                    let x = CGFloat(point.0),y = CGFloat(point.1)
                    let line = CGRect(x:(x-r)*unit,y:y*unit,width:(2*r+1)*unit,height:unit)
                    let rise = CGRect(x:x*unit,y:(y-r)*unit,width:unit,height:(2*r+1)*unit)
                    context.fill(Path(line),with:.color(.white.opacity(0.75)))
                    context.fill(Path(rise),with:.color(.white.opacity(0.75)))
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }

    private func resident(_ i:Int,at date:Date,unit:CGFloat) -> some View {
        let p = positions[i]
        let t = reduce ? 0 : date.timeIntervalSinceReferenceDate
        let elapsed = date.timeIntervalSince(interaction)
        let active = selected == i && elapsed >= 0 && elapsed < 1.1
        let phase = active && !reduce ? elapsed/1.1 : 0
        let wave = sin(t*Species.rhythm[i]+Double(i))
        let bob = reduce ? 0 : max(0,wave)*(i==1 ? 3.0 : 1.4)
        let speed = i == 2 ? 5.2 : 1.8
        let reaction = abs(sin(phase * .pi * (i==1 ? 3 : 1)))
        let dx = i == 2 ? reaction*21 : (i==4 ? 6*sin(t*speed) : 0)
        let dy = [4.0,14.0,4.0,10.0,8.0,6.0][i]*reaction
        let rot = (i == 3 ? phase*1080 : [16.0,0,-12,0,13,-7][i]*sin(phase*2 * .pi))
        let mood:BeastMood = active ? (phase < 0.20 ? .surprise : .victory) : .idle
        let pose = mood.frame(at:active ? elapsed:t+Double(i)*0.75,species:i,reduced:reduce)
        let side = unit * [30.0,29,30,27,30,32][i]
        return Button { chat(i) } label: {
            ZStack {
                Ellipse().fill(Color.ink.opacity(0.49)).frame(width:side*0.86,height:side*0.22).offset(y:side*0.41)
                PixelsImage(BeastArt.expression(i,mood,frame:pose),side)
                    .rotationEffect(.degrees(rot))
                    .offset(x:dx*unit,y:-(dy+bob)*unit)
                if active {
                    Glyph.heart.draw(unit*10).offset(x:(dx+10)*unit,y:-(18+dy+phase*5)*unit)
                }
            }.frame(width:side+6,height:side+6).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x:p.x*unit,y:p.y*unit)
        .accessibilityLabel(Residents.label(i))
    }
}
