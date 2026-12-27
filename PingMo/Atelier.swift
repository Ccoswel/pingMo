import SwiftUI

private struct DisplayPiece: Identifiable {
    let style: Int
    let piece: Treasure?
    var id: String { piece?.id ?? "preview-\(style)" }
    var history = false
    var owned: Bool { piece != nil && !history }
    var name: String { Treasure.names[style] }
    var rarity: Int { Treasure.rarity(style) }
    var grade: String { Treasure.rarityNames[rarity] }
    var color: Color { Atelier.colors[rarity] }
    var image: UIImage { piece?.image ?? BeastArt.item(style) }
    var isBadge: Bool { Treasure.commemorative(style) }
    var origin: String {
        if style == Treasure.milestoneStyle { return L("训练纪念 · 永久保留","Training · Permanent","訓練記念・永久保護","訓練紀念 · 永久保留") }
        if style == Treasure.seasonStyle { return L("赛季纪念 · 永久保留","Season · Permanent","シーズン記念・永久保護","賽季紀念 · 永久保留") }
        if style == Treasure.sakuraStyle { return L("樱花庭院限定","Sakura Garden exclusive","桜庭園限定","櫻花庭院限定") }
        return City.names[Treasure.districts[style]] + L("掉率提升"," · Boosted","・出現率アップ","掉率提升")
    }
}

/// The same full-screen workshop handles the owned inventory and unowned previews.
struct Atelier: View {
    @ObservedObject var game: Game
    @State private var selection: DisplayPiece?
    @State private var ownedOnly = false
    @State private var medals = false
    private enum Filter:Hashable {
        case grade(Int), duplicates
        var title:String {
            switch self {
            case .grade(let index): return Treasure.rarityNames[index]
            case .duplicates: return L("可回收","Extras","分解可","可回收")
            }
        }
    }
    @State private var filter: Filter?
    @State private var order = 0
    @State private var recyclePrompt = false
    private var sortNames:[String] {
        [L("最新","Recent","新着","最新"),L("稀有度","Rarity","レア度","稀有度"),
         L("磨损低","Wear","摩耗度","磨損低"),L("碰撞多","Hits","衝突数","碰撞多")]
    }
    fileprivate static let colors: [Color] = [
        .hex(0xe3e8f8),.hex(0x65baff),.hex(0xc495ff),.hex(0xff76c6),.hex(0xffce54),.hex(0x4cffef)
    ]
    private var styles: Set<Int> { Set(game.book.items.map(\.style)) }
    private var entries: [DisplayPiece] {
        let inventory = filter == .duplicates ? game.book.recyclable:game.book.items
        var all = inventory.map { DisplayPiece(style:$0.style,piece:$0) }
        if !ownedOnly && filter != .duplicates {
            let known = styles
            all += Treasure.collectible.filter { !known.contains($0) }.map { style in
                let old = game.book.catalog[style]
                return DisplayPiece(style:style,piece:old,history:old != nil)
            }
        }
        all.removeAll { $0.isBadge != medals }
        if case .grade(let rank) = filter { all.removeAll { $0.rarity != rank } }
        if order == 0 { return all }
        return all.sorted { a,b in
            switch order {
            case 1: return a.rarity > b.rarity
            case 2: return (a.piece?.wear ?? 2) < (b.piece?.wear ?? 2)
            default: return (a.piece?.hits ?? -1) > (b.piece?.hits ?? -1)
            }
        }
    }
    private var equipped: DisplayPiece {
        DisplayPiece(style:game.book.equipped.style,piece:game.book.equipped)
    }
    private var badge: DisplayPiece? {
        if let selection, selection.isBadge { return selection }
        return game.book.badge.map { DisplayPiece(style:$0.style,piece:$0) }
    }
    private var gear: DisplayPiece {
        if let selection, !selection.isBadge { return selection }
        return equipped
    }
    private func back() {
        if selection == nil { game.dismiss() }
        else { game.touch();selection = nil }
    }

    var body: some View {
        GeometryReader { proxy in
            let h = proxy.size.height
            let compact = h < 725
            ZStack {
                LinearGradient(colors:[Color.hex(0x201747),.hex(0x100e2b),.hex(0x080920)],
                               startPoint:.top,endPoint:.bottom).ignoresSafeArea()
                VStack(spacing:compact ? 7 : 11) {
                    header
                    FittingStage(species:game.book.beast, relic:gear, badge:badge)
                        .frame(height:min(204,h*(compact ? 0.189 : 0.206),proxy.size.width*0.5))
                    if let selection {
                        dossier(selection)
                    } else {
                        lineup
                        loadout
                        controls
                        gallery
                    }
                }
                .padding(.top,h > 760 ? max(50,h*0.066) : 20)
                .padding(.bottom,h > 760 ? 28 : 12)
                .padding(.horizontal,compact ? 12 : 16)
                .frame(maxWidth:520).foregroundStyle(.white)
            }
        }
    }

    private func openSlot(_ badge:Bool) {
        game.touch()
        medals = badge
        filter = nil
        if badge { ownedOnly = false }
    }
    private var loadout: some View {
        let names = [L("原色","Classic","標準","原色"),L("日冕","Solar","太陽","日冕"),
                     L("心跳","Pulse","鼓動","心跳"),L("极光","Aurora","極光","極光"),
                     L("搭档","Bond","きずな","搭檔")]
        let trail = names.indices.contains(game.equippedTrail) ? game.equippedTrail : 0
        return HStack(spacing:6) {
            slot(L("出战","Gear","出撃","出戰"),
                 game.book.isBorrowing ? game.book.equipped.number : equipped.name,
                 active:!medals, action:{ openSlot(false) }) {
                PixelsImage(equipped.image,25)
            }
            slot(L("勋章","Badge","勲章","勳章"),
                 badge?.name ?? L("未佩戴","None","なし","未佩戴"),
                 active:medals, action:{ openSlot(true) }) {
                if let badge { PixelsImage(badge.image,25) }
                else { PixelsImage(BeastArt.item(Treasure.milestoneStyle),25).saturation(0).opacity(0.52) }
            }
            slot(L("轨迹","Trail","軌跡","軌跡")+" ›",names[trail],
                 active:false, action:{ game.present(.styles) }) {
                ZStack {
                    ForEach(0..<6,id:\.self) { i in
                        Rectangle().fill(Color.hex(StyleShop.tint(trail,Double(i)*0.062,beast:game.book.beast)))
                            .frame(width:CGFloat(i+3),height:CGFloat(i+3)).opacity(0.4+Double(i)*0.12)
                            .offset(x:CGFloat(i*3-8),y:CGFloat(8-i*3))
                    }
                }.frame(width:25,height:25)
            }
        }
    }
    private func slot<Icon:View>(_ title:String,_ name:String,active:Bool,
                                 action:@escaping ()->Void,@ViewBuilder icon:()->Icon) -> some View {
        Button(action:action) {
            HStack(spacing:6) {
                icon()
                VStack(alignment:.leading,spacing:3) {
                    Text(title).font(.game(14)).foregroundStyle(active ? Color.neon : .white)
                    Text(name).font(.game(11,.bold)).foregroundStyle(Color.lilac)
                }.lineLimit(1).minimumScaleFactor(0.68).frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.horizontal,7).frame(maxWidth:.infinity).frame(height:49)
                .background(Cut(c:3).fill(active ? Color.hex(0x19405a):.paper))
                .overlay(Cut(c:3).stroke(active ? Color.neon : .tea,lineWidth:active ? 2:1))
        }.accessibilityLabel(title).accessibilityValue(name).accessibilityAddTraits(active ? .isSelected:[])
    }

    private var header: some View {
        let owned = Set(game.book.catalog.keys)
        return HStack(spacing:7) {
            VStack(alignment:.leading,spacing:5) {
                Text(selection == nil ? L("换装工坊","Atelier","工房","換裝工坊") : L("饰品档案","Item file","アイテム詳細","飾品檔案")).font(.game(23,.black))
                    .lineLimit(1).minimumScaleFactor(0.72)
                HStack(spacing:1) {
                    ForEach(Treasure.collectible,id:\.self) { style in
                        Rectangle().fill(owned.contains(style) ? Color.neon : .hex(0x544778))
                            .frame(width:3,height:3)
                    }
                }
            }
            Spacer(minLength:2)
            VStack(alignment:.trailing,spacing:4) {
                HStack(spacing:3) {
                    PixelsImage(BeastArt.item(Treasure.materialStyle),18)
                    Text("\(game.book.materials)").font(.game(14)).foregroundStyle(Color.neon)
                }
                Text("\(owned.count) / \(Treasure.collectible.count)")
                    .font(.game(12,.bold)).foregroundStyle(Color.lilac)
            }
            Button { game.present(.habitat) } label: {
                Text(L("公寓","Home","部屋","公寓")).font(.game(14)).foregroundStyle(Color.neon)
                    .padding(.horizontal,12).frame(height:44).background(Tile(size:3))
            }.accessibilityLabel(L("我的公寓","My apartment","マイルーム","我的公寓"))
            IconButton(icon:.close,label:selection == nil ? L("关闭换装工坊","Close atelier","工房を閉じる","關閉換裝工坊") : L("返回工坊","Back to atelier","工房へ戻る","返回工坊"),action:back)
        }
    }

    private var lineup: some View {
        HStack(spacing:4) {
            ForEach(Species.names.indices,id:\.self) { idx in
                let picked = game.book.beast == idx
                Button { game.chooseBeast(idx) } label: {
                    VStack(spacing:2) {
                        PixelsImage(BeastArt.image(idx),32)
                        Text(Species.names[idx]).font(.game(12)).lineLimit(1).minimumScaleFactor(0.76)
                            .foregroundStyle(picked ? Color.neon : .lilac)
                    }.frame(maxWidth:.infinity).frame(height:64)
                        .background(Cut(c:3).fill(picked ? Color.hex(0x114660) : .paper))
                        .overlay(Cut(c:3).stroke(picked ? Color.neon : .hex(0x48416d),lineWidth:picked ? 2 : 1))
                }.accessibilityAddTraits(picked ? .isSelected : [])
            }
        }.padding(.horizontal,1)
    }

    private var controls: some View {
        let count = game.book.items.filter { $0.isBadge == medals }.count
        return HStack(spacing:5) {
            ForEach([false,true],id:\.self) { mine in
                let active = mine == ownedOnly
                Button {
                    ownedOnly = mine
                    if !mine && filter == .duplicates { filter = nil }
                    game.touch()
                } label: {
                    VStack(spacing:5) {
                        Text(mine ? L("背包","Bag","バッグ","背包") + " \(count)" : L("图鉴","Album","図鑑","圖鑑"))
                            .font(.game(15)).foregroundStyle(active ? Color.neon : .lilac)
                        Rectangle().fill(active ? Color.neon : .clear).frame(height:3)
                    }.fixedSize(horizontal:true,vertical:false).padding(.horizontal,5).frame(height:44)
                }
            }
            Spacer(minLength:1)
            if medals {
                Text(L("永久保留 · 可卸下","Permanent · Optional","永久保護・着脱可","永久保留 · 可卸下"))
                    .font(.game(13)).foregroundStyle(Color.golden)
            } else {
                Menu {
                    Button(L("全部品级","All grades","全ランク","全部品級")) { filter = nil }
                    ForEach(Treasure.rarityNames.indices,id:\.self) { i in
                        Button(Treasure.rarityNames[i]) { filter = .grade(i) }
                    }
                    Divider()
                    Button(L("仅可回收的重复款","Recyclable duplicates","分解可能な重複品","僅可回收的重複款")) {
                        ownedOnly = true
                        filter = .duplicates
                    }
                } label: { picker(filter?.title ?? L("筛选","Filter","絞込","篩選")) }
                Menu {
                    ForEach(sortNames.indices,id:\.self) { i in
                        Button(sortNames[i]) { order = i }
                    }
                } label: { picker(sortNames[order]) }
            }
        }.lineLimit(1).minimumScaleFactor(0.78)
    }

    private func picker(_ name: String) -> some View {
        HStack(spacing:5) {
            Text(name).font(.game(13,.bold))
            Text("▼").font(.game(8)).foregroundStyle(Color.neon)
        }.padding(.horizontal,9).frame(height:31)
            .background(Cut(c:2).fill(Color.hex(0x30295d))).frame(height:44)
    }

    private var gallery: some View {
        let pieces = entries
        return ScrollView {
            if pieces.isEmpty {
                VStack(spacing:13) {
                    PixelsImage(BeastArt.item(1),44)
                    Text(filter == .duplicates ? L("暂无可回收的重复款。正在出战的饰品和每款最后一件都会保留。","No duplicates to recycle. Keep your equipped item and one of each design.","分解できる重複品はありません。装備中と各デザインの最後の1個は残ります。","暫無可回收的重複款。正在出戰的飾品和每款最後一件都會保留。") :
                         medals ? L("完成训练，赢取第一枚勋章","Train to earn your first badge.","訓練を終えて勲章を獲得しよう","完成訓練，贏取第一枚勳章") :
                         game.book.isBorrowing ? L("暂无出战饰品，自动借用双叶芽","No gear left. A sprout is on loan.","装備がないので、ふたばを貸し出し中","暫無出戰飾品，自動借用雙葉芽") : L("还没有这个品级的饰品","No items in this grade yet.","このランクのアイテムは未入手です","還沒有這個品級的飾品"))
                        .foregroundStyle(Color.lilac).font(.game(14)).multilineTextAlignment(.center)
                    Button(L("查看全部款式","See all items","すべて見る","查看全部款式")) { ownedOnly = false; filter = nil }
                        .foregroundStyle(Color.neon).font(.game(16))
                }.padding(.top,15).frame(maxWidth:.infinity)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:9) {
                ForEach(pieces) { item in
                    Button {
                        game.touch()
                        selection = item
                    } label: {
                        PieceTile(item:item, worn:item.id == game.book.equipped.id || item.id == game.book.badge?.id)
                    }.accessibilityLabel(item.name + " · " + item.grade + " · " + (item.owned ? L("查看档案","Details","詳細","查看檔案") : L("试戴","Preview","試着","試戴")))
                }
            }.padding(.horizontal,1).padding(.vertical,2)
        }
        .id("\(medals)-\(ownedOnly)-\(filter?.title ?? "")-\(order)")
    }

    private func dossier(_ item: DisplayPiece) -> some View {
        VStack(spacing:12) {
            ScrollView {
                VStack(spacing:15) {
                    HStack(spacing:14) {
                        RelicIcon(item:item,width:61)
                            .frame(width:81,height:81)
                            .background(Cut(c:5).fill(item.color.opacity(0.15)))
                        VStack(alignment:.leading,spacing:5) {
                            HStack {
                                Text(item.grade).font(.game(14)).foregroundStyle(item.color)
                                Text(item.piece?.number ?? L("未拥有","Not owned","未所持","未擁有")).font(.system(size:13,weight:.bold,design:.monospaced))
                            }
                            Text(item.name).font(.game(22,.black))
                            Text(item.origin).font(.game(13,.bold)).foregroundStyle(Color.lilac)
                        }
                        Spacer(minLength:0)
                    }
                    Text(item.isBadge ?
                         L("荣誉勋章不会掉落，可随时卸下。出战饰品仍有掉落风险。","Badges stay safe and can be removed. Your battle gear can still drop.","勲章は紛失せず、いつでも外せます。出撃装備は落とすことがあります。","榮譽勳章不會掉落，可隨時卸下。出戰飾品仍有掉落風險。") :
                         L("出战时碰撞可能掉落这件饰品。勋章与轨迹永久保留。","Collisions can knock this gear loose. Badges and trails stay safe.","衝突でこの装備を落とすことがあります。勲章と軌跡は失いません。","出戰時碰撞可能掉落這件飾品。勳章與軌跡永久保留。"))
                        .font(.game(13,.bold)).foregroundStyle(item.isBadge ? Color.golden : Color.lilac)
                        .fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
                    if let piece = item.piece {
                        if item.history {
                            Text(L("曾获得 · 当前未持有","Album record · No longer owned","入手履歴あり・現在未所持","曾獲得 · 目前未持有"))
                                .foregroundStyle(Color.golden)
                        }
                        HStack {
                            metric(L("对局","Rounds","対戦","對局"),"\(piece.battles)")
                            metric(L("碰撞","Hits","衝突","碰撞"),"\(piece.hits)")
                            metric(L("涂装","Pattern","模様","塗裝"),String(format:"%05d",piece.pattern))
                        }.padding(.vertical,10).background(Cut(c:3).fill(Color.paper))
                        VStack(spacing:8) {
                            HStack {
                                Text(L("磨损度","Wear","摩耗度","磨損度")).foregroundStyle(Color.lilac)
                                Text(String(format:"%.4f",piece.wear)).font(.system(size:14,weight:.bold,design:.monospaced))
                                Spacer()
                                Text(piece.condition).foregroundStyle(item.color)
                            }
                            GeometryReader { box in
                                ZStack(alignment:.leading) {
                                    Rectangle().fill(Color.hex(0x3b3864))
                                    Rectangle().fill(item.color).frame(width:box.size.width*piece.wear)
                                }
                            }.frame(height:6)
                        }
                        stat(L("首次获得","Acquired","初回入手","首次獲得"),piece.acquired?.formatted(.dateTime.year().month().day().locale(Locale(identifier:L("zh_CN","en_US","ja_JP","zh_TW")))) ?? L("旧版藏品，日期未记录","Legacy item · No date","旧版のため記録なし","舊版藏品，日期未記錄"))
                        stat(L("历任持有者","Past owners","歴代所有者","歷任持有者"),piece.previousOwners.isEmpty ? L("未转手","Original owner","譲渡なし","未轉手") : piece.previousOwners.map { "#" + $0 }.joined(separator:" → "))
                        VStack(alignment:.leading,spacing:5) {
                            Text(L("藏品 ID","Item ID","アイテム ID","藏品 ID")).foregroundStyle(Color.lilac)
                            Text(piece.id).font(.system(size:12,weight:.medium,design:.monospaced))
                                .lineLimit(1).minimumScaleFactor(0.70).textSelection(.enabled)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    } else {
                        stat(L("本机限量","Local limit","端末の上限","本機限量"),"\(Treasure.limits[item.style])")
                        stat(L("剩余编号","Available","残り番号","剩餘編號"),"\(game.book.remaining(item.style))")
                        stat(L("获取方式","How to get","入手方法","取得方式"),source(for:item))
                        if !Treasure.commemorative(item.style) {
                            stat(L("初始品级概率","Base grade odds","基本ランク確率","初始品級機率"),["55%","28%","12%","4%","0.9%","0.1%"][item.rarity])
                            Text(L("对应街区内，同品级的特色款抽取权重为 3 倍。品级概率会随挖掘表现和剩余名额变化。","Local designs have triple weight within their grade. Digging bonuses and remaining stock can change the odds.","地域限定の品は同ランク内で抽選比率が3倍。発掘ボーナスや残り数で確率が変動します。","對應街區內，同品級的特色款抽取權重為 3 倍。品級機率會隨挖掘表現和剩餘名額變化。"))
                                .font(.game(13,.medium)).foregroundStyle(Color.lilac)
                                .frame(maxWidth:.infinity,alignment:.leading)
                        }
                    }
                }.padding(.horizontal,5).padding(.vertical,6).font(.game(14,.bold))
            }
            if item.owned,let piece = item.piece, piece != game.book.equipped {
                HStack(spacing:8) {
                    if game.book.canRecycle(piece) {
                        Button { recyclePrompt = true } label: {
                            HStack(spacing:4) {
                                PixelsImage(BeastArt.item(Treasure.materialStyle),20)
                                Text(L("回收","Recycle","分解","回收") + " +\(piece.recycleValue)")
                                    .lineLimit(1).minimumScaleFactor(0.75).font(.game(15))
                            }.frame(maxWidth:.infinity).frame(height:54)
                                .foregroundStyle(Color.neon).background(Tile(size:4))
                        }.alert(L("回收这件重复饰品？","Recycle this duplicate?","この重複品を分解しますか？","回收這件重複飾品？"),isPresented:$recyclePrompt) {
                            Button(L("取消","Cancel","キャンセル","取消"),role:.cancel) {}
                            Button(L("确认回收","Recycle","分解する","確認回收"),role:.destructive) {
                                if game.book.recycle(piece) {
                                    game.stats.log("atelier.recycle")
                                    game.stats.log("atelier.parts",by:piece.recycleValue)
                                    game.stats.save()
                                    game.touch()
                                    selection = nil
                                }
                            }
                        } message: {
                            let warning = game.book.shelf.contains(piece.uuid) ?
                                L("这件饰品正在展台上。","This piece is on display. ","展示中の品です。","這件飾品正在展台上。") : ""
                            Text(piece.name + " " + piece.number + "\n" + warning +
                                 L("编号永久销毁，获得 \(piece.recycleValue) 材料，可用于家具、染色和扩建。","Retire this serial permanently for \(piece.recycleValue) parts. Spend them on furniture, dyes or shelves.","番号は永久に廃止されます。素材を \(piece.recycleValue) 個入手し、家具・染色・棚に使えます。","編號永久銷毀，獲得 \(piece.recycleValue) 材料，可用於家具、染色和擴建。"))
                        }
                    }
                    GameButton(text:piece.isBadge ?
                               (game.book.badge?.uuid == piece.uuid ? L("卸下勋章","Remove badge","勲章を外す","卸下勳章") :
                                L("佩戴勋章","Pin badge","勲章を付ける","佩戴勳章")) :
                               L("出战佩戴","Equip","装備","出戰佩戴"),icon:.exchange) { game.select(piece) }
                }
            } else {
                GameButton(text:item.owned ? L("已佩戴 · 返回工坊","Wearing · Back","装着中・戻る","已佩戴 · 返回工坊") : L("结束试戴","End preview","試着を終える","結束試戴"),primary:false,action:back)
            }
        }
    }
    private func source(for item:DisplayPiece) -> String {
        switch item.style {
        case Treasure.milestoneStyle: return L("完成训练后获得","Complete training","訓練を完了","完成訓練後獲得")
        case Treasure.seasonStyle: return L("赛季达到 100 分时自动获得","Earn 100 season points","シーズンで100ポイント獲得","賽季達到 100 分時自動獲得")
        case Treasure.sakuraStyle: return L("在樱花庭院挖掘并带出","Dig in Sakura Garden and extract","桜庭園で発掘し脱出","在櫻花庭院挖掘並帶出")
        default: return L("挖掘或碰撞夺宝，成功带出","Dig or collect a drop, then extract","発掘か衝突で拾い脱出","挖掘或碰撞奪寶，成功帶出")
        }
    }
    private func metric(_ name:String,_ value:String) -> some View {
        VStack(spacing:4) {
            Text(value).font(.system(size:18,weight:.heavy,design:.monospaced)).foregroundStyle(Color.neon)
            Text(name).font(.game(12,.bold)).foregroundStyle(Color.lilac)
        }.frame(maxWidth:.infinity)
    }
    private func stat(_ name:String,_ value:String) -> some View {
        HStack(alignment:.top,spacing:10) {
            Text(name).foregroundStyle(Color.lilac).fixedSize()
            Spacer(minLength:1)
            Text(value).multilineTextAlignment(.trailing).fixedSize(horizontal:false,vertical:true)
        }
    }
}

private struct PieceTile: View {
    let item: DisplayPiece
    let worn: Bool
    var body: some View {
        VStack(spacing:4) {
            HStack {
                Text(item.grade).foregroundStyle(item.color)
                Spacer(minLength:1)
                if worn { Text(L("佩戴中","On","装着","佩戴中")).foregroundStyle(Color.neon) }
                else if item.history { Text(L("历史","Past","履歴","歷史")).foregroundStyle(Color.golden) }
                else if !item.owned { Text(L("试戴","Try","試着","試戴")).foregroundStyle(Color.lilac) }
            }.font(.game(11,.bold))
            RelicIcon(item:item,width:47).saturation(item.owned ? 1 : 0.73)
            Text(item.name).font(.game(14)).lineLimit(1).minimumScaleFactor(0.8)
            Text(item.piece?.number ?? L("限量 ","Limit ","上限 ","限量 ") + "\(Treasure.limits[item.style])")
                .font(.system(size:11,weight:.bold,design:.monospaced)).foregroundStyle(Color.lilac)
        }
        .padding(.horizontal,8).padding(.vertical,9).frame(maxWidth:.infinity)
        .background(Cut(c:4).fill(LinearGradient(colors:[item.color.opacity(0.18),.hex(0x191633)],startPoint:.top,endPoint:.bottom)))
        .overlay(Cut(c:4).stroke(worn ? Color.neon : item.color.opacity(0.42),lineWidth:worn ? 2 : 1))
        .lineLimit(1).minimumScaleFactor(0.8)
    }
}

private struct RelicIcon: View {
    let item: DisplayPiece
    let width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        if item.rarity >= 4 && !reduceMotion {
            TimelineView(.periodic(from:.now,by:0.16)) { context in
                let frame = Int(context.date.timeIntervalSinceReferenceDate / 0.16) % 6
                let image = item.piece.map { BeastArt.item($0,frame:frame) } ?? BeastArt.preview(item.style,frame:frame)
                PixelsImage(image,width)
                    .shadow(color:item.color.opacity(0.7),radius:frame < 3 ? 7 : 3)
            }
        } else {
            PixelsImage(item.image,width)
        }
    }
}

private struct FittingStage: View {
    let species: Int
    let relic: DisplayPiece
    let badge: DisplayPiece?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = Date.distantPast

    var body: some View {
        GeometryReader { box in
            let w = box.size.width, h = box.size.height
            let bodyWidth = min(h*0.65,w*0.33)
            ZStack {
                Image(uiImage:Self.hangar).interpolation(.none).resizable()
                HStack {
                    VStack(alignment:.leading,spacing:7) {
                        Text(Species.names[species]).font(.game(w < 320 ? 20 : 24,.black)).lineLimit(1).minimumScaleFactor(0.72)
                        if Species.names[species] != Residents.aliases[species] {
                            Text(Residents.aliases[species]).font(.system(size:13,weight:.black,design:.monospaced))
                                .foregroundStyle(Color.neon)
                        }
                        Text(Species.traits[species].replacingOccurrences(of:"，",with:"\n"))
                            .font(.game(13,.bold)).foregroundStyle(Color.lilac)
                            .lineLimit(3).minimumScaleFactor(0.77).lineSpacing(3)
                    }.frame(width:w*0.255,alignment:.leading)
                    Spacer()
                    VStack(alignment:.leading,spacing:6) {
                        power(L("推力","Thrust","加速","推力"),Species.thrust[species]/1100,.neon)
                        power(L("重量","Mass","重さ","重量"),Species.mass[species]/1.6,.golden)
                        power(L("抓地","Grip","グリップ","抓地"),Species.grip[species]/2.34,.pink)
                    }.frame(width:w*0.215)
                }.padding(.horizontal,w*0.05)
                TimelineView(.animation(minimumInterval:0.09,paused:reduceMotion)) { clock in
                    let t = clock.date.timeIntervalSinceReferenceDate
                    let elapsed = clock.date.timeIntervalSince(pressed)
                    let active = !reduceMotion && elapsed >= 0 && elapsed < 0.95
                    let mood:BeastMood = active ? (elapsed < 0.22 ? .surprise : .victory) : .idle
                    let pose = mood.frame(at:active ? elapsed:t,species:species,reduced:reduceMotion)
                    let bob = reduceMotion ? 0.0 : -max(0,sin(t*Species.rhythm[species]))*bodyWidth*0.047
                    ZStack {
                        PixelsImage(BeastArt.expression(species,mood,frame:pose),bodyWidth)
                        RelicIcon(item:relic,width:bodyWidth*0.52)
                            .offset(y:-bodyWidth*(relic.style == 1 ? 0.52 : 0.47))
                        if let badge {
                            RelicIcon(item:badge,width:bodyWidth*0.28)
                                .offset(x:bodyWidth*0.20,y:bodyWidth*0.28)
                        }
                    }
                    .position(x:w*0.5,y:h*0.526+bob)
                }
                .onTapGesture { pressed = .now }
                .onChange(of:relic.id) { _ in pressed = .now }
                .onChange(of:badge?.id) { _ in pressed = .now }
                .onChange(of:species) { _ in pressed = .now }
            }.clipShape(Cut(c:5)).overlay(Cut(c:5).stroke(Color.neon.opacity(0.4),lineWidth:1))
        }
    }
    private func power(_ label:String,_ value:CGFloat,_ tint:Color) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(label).font(.game(11,.bold)).foregroundStyle(Color.lilac)
            HStack(spacing:2) {
                ForEach(0..<7,id:\.self) { i in
                    Rectangle().fill(CGFloat(i)<value*7 ? tint : Color.hex(0x403662)).frame(height:5)
                }
            }
        }
    }

    private static let hangar: UIImage = {
        var p = Pixels(180,90)
        for y in 0..<90 {
            p.box(0,y,180,1,Art.mix(0x0d0e2c,0x28225c,Double(y)/90))
            for x in 40..<140 {
                let strength = max(0,1-hypot(Double(x-90),Double(y-54)*0.82)/48)
                p[x,y] = Art.mix(p[x,y],0x4c42cc,strength*0.89)
            }
        }
        for y in 63..<90 {
            let d = y-63
            p.box(0,y,180,1,0x141339)
            for i in -10...10 {
                p[90+i*(d+17)/3,y] = 0x302565
            }
            if [2,8,16,25].contains(d) { p.box(0,y,180,1,0x3b2c6f) }
        }
        for x in [0,138] {
            p.box(x,0,42,8,0x332859)
            p.box(x,81,42,9,0x25204a)
            for j in 0..<5 {
                p.stamp(x+7+6*j,3,[".###","###."],["#":j%2==0 ? 0xc74aab : 0x6153b0])
            }
            p.box(x+4,84,34,1,0x1a9bca)
        }
        for x in [47,126] {
            p.box(x,8,7,52,0x151539)
            p.box(x+1,11,5,46,0x20356f)
            p.box(x+3,13,1,41,0x5091e9)
            for i in 0..<4 { p.box(x+1,16+i*12,5,2,0x17143b) }
        }
        for x in stride(from:60,to:124,by:7) {
            p.box(x,8,2,44,0x363076)
        }
        p.box(50,0,80,4,0x403971)
        p.box(60,3,60,2,0x53faff)
        p.box(64,5,52,1,0x2997cc)
        for (x,y) in [(59,24),(119,12),(123,45),(61,52),(111,35)] {
            p.stamp(x,y,["..#..","..#..","#####","..#..","..#.."],["#":0xb2faff])
        }
        for (y,r,shade) in [(79,39,UInt32(0x0c0b25)),(77,38,0x2864d9),(75,38,0x13102a),
                           (74,37,0x49fff5),(74,34,0x362b61),(74,28,0x7755c8),(74,24,0x221b4b)] {
            p.oval(90,y,r,8,shade)
        }
        p.oval(90,74,22,4,0x0c0d2e)
        return p.image()
    }()
}
