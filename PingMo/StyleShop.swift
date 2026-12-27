import SwiftUI
import StoreKit

/// A trail is a rendering choice only. It has no inventory serial, hit box or resale operation.
final class StyleShop:ObservableObject {
    static let productID = (Bundle.main.bundleIdentifier ?? "org.example.pingmo") + ".trail.aurora"
    static let enabled = Bundle.main.object(forInfoDictionaryKey:"PingMoAllowPurchases") as? Bool == true
    @Published private(set) var product:Product?
    @Published private(set) var owned = false
    @Published private(set) var selection = UserDefaults.standard.integer(forKey:"style.trail")
    @Published var message = ""
    @Published var busy = false
    private var listener:Task<Void,Never>?
    init() {
        guard Self.enabled else { return }
        listener = Task { @MainActor [weak self] in
            await self?.refresh()
            for await update in StoreKit.Transaction.updates {
                guard let self else { break }
                await self.receive(update)
            }
        }
    }
    deinit { listener?.cancel() }
    func available(_ i:Int,_ progress:JourneyProgress,friend:Int) -> Bool {
        switch i { case 0:return true;case 1:return progress.cleared>=7;case 2:return progress.perfectDigs>=3;case 3:return owned;case 4:return friend>=3;default:return false }
    }
    func apply(_ i:Int,_ progress:JourneyProgress,friend:Int) {
        guard available(i,progress,friend:friend) else { return }
        selection = i;UserDefaults.standard.set(i,forKey:"style.trail")
    }
    static func tint(_ choice:Int,_ t:Double,base:UInt32 = 0x32fff1,beast:Int = 0) -> UInt32 {
        let colors:[UInt32]
        switch choice {
        case 1:colors = [0xffc12e,0xff7260,0xfffada,0xff9f32]
        case 2:colors = [0x7b42fa,0xf788ff,0x8562ff,0xffffff]
        case 4:
            let sigils:[[UInt32]] = [[0xff8a28,0xffec76,0xff6151],[0x18ffaa,0x8dff5a,0x4cdbe2],[0xaaa4ff,0xff9ed4,0xffefff],[0xffea23,0xff985a,0xfffbcb],[0xed87ec,0x90f8ff,0xdb35ad],[0x39cfff,0xff3545,0xabbcff]]
            colors = sigils[beast]
        case 3:colors = [0x21ffbe,0x48dfff,0x8b8bff,0xff59ea,0xffbe2d,0xcdff42]
        default:return base
        }
        return colors[Int(abs(t*18))%colors.count]
    }
    @MainActor func load() async {
        guard Self.enabled,product == nil else { return }
        product = try? await Product.products(for:[Self.productID]).first
    }
    @MainActor private func refresh() async {
        var active = false
        for await receipt in StoreKit.Transaction.currentEntitlements {
            if case let .verified(p) = receipt,p.productID == Self.productID,p.revocationDate == nil { active = true }
        }
        owned = active
    }
    @MainActor private func receive(_ result:VerificationResult<StoreKit.Transaction>) async {
        guard case let .verified(t) = result,t.productID == Self.productID else {
            message = L("无法验证交易","Unable to verify purchase","購入を確認できません","無法驗證交易");return
        }
        owned = t.revocationDate == nil
        await t.finish()
        await refresh()
        message = ""
    }
    @MainActor func transact(restore:Bool) async {
        guard Self.enabled,!busy else { return }
        busy = true;message = ""
        defer { busy = false }
        do {
            if restore {
                try await AppStore.sync();await refresh()
                if !owned { message = L("未找到可恢复的购买","No purchase found","復元できる購入はありません","未找到可回復的購買") }
            } else if let product,!owned {
                switch try await product.purchase() {
                case .success(let result):await receive(result)
                case .pending:message = L("等待批准","Awaiting approval","承認待ち","等待批准")
                case .userCancelled:break
                @unknown default:break
                }
            }
        } catch { message = L("暂时无法连接商店","Store unavailable","ストアに接続できません","暫時無法連線商店") }
    }
}

struct StylePanel:View {
    @ObservedObject var game:Game
    @ObservedObject var shop:StyleShop
    @State private var choice = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let list = [L("原色","Classic","標準","原色"),L("日冕","Solar","太陽","日冕"),L("心跳","Pulse","鼓動","心跳"),L("极光","Aurora","極光","極光"),L("搭档","Bond","きずな","搭檔")]
        return VStack(spacing:16) {
            TimelineView(.animation(minimumInterval:1/24,paused:reduced)) { context in
                let t = reduced ? 0:context.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<20,id:\.self) { i in
                        let y = sin(Double(i)*0.42+t*3)*12
                        Rectangle().fill(Color.hex(StyleShop.tint(choice,t-Double(i)*0.045,beast:game.book.beast)))
                            .frame(width:10,height:9).opacity(1-Double(i)/22)
                            .offset(x:61-Double(i)*9,y:y)
                    }
                    PixelsImage(BeastArt.image(game.book.beast),73).offset(x:89,y:sin(t*3)*12)
                }.frame(maxWidth:.infinity).frame(height:110).background(Cut().fill(Color.ink))
            }
            HStack(spacing:5) {
                ForEach(list.indices,id:\.self) { i in
                    Button { choice = i;game.touch() } label: {
                        Text(list[i]).font(.game(14)).lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundStyle(choice == i ? Color.ink:.white).frame(maxWidth:.infinity).frame(height:42)
                            .background(Cut(c:3).fill(choice == i ? Color.neon:.tea))
                    }
                }
            }
            Text(L("轨迹仅改变外观，永久保留，不会掉落。","Trails are permanent visuals. They never drop or affect movement.","軌跡は見た目だけの永久アイテム。落とすことはありません。","軌跡僅改變外觀，永久保留，不會掉落。")).font(.game(14)).foregroundStyle(Color.lilac)
            if shop.available(choice,game.progress,friend:game.rush.level(game.book.beast)) {
                GameButton(text:choice == shop.selection ? L("使用中","Equipped","使用中","使用中"):L("使用轨迹","Equip","装着","使用軌跡")) {
                    shop.apply(choice,game.progress,friend:game.rush.level(game.book.beast));game.world.changeAccessory();game.dismiss()
                }
            } else if choice == 4 {
                Text(L("当前伙伴亲密度达到 3 级解锁","Reach bond level 3 with this buddy","今の仲間ときずな Lv.3 で解放","目前夥伴親密度達到 3 級解鎖")).font(.game(14)).foregroundStyle(Color.golden)
                Button(L("查看伙伴","View buddies","仲間を見る","查看夥伴")) { game.present(.crew) }.foregroundStyle(Color.neon)
            } else if choice == 3 {
                if let p = shop.product {
                    GameButton(text:L("永久解锁 ","Unlock ","永久解除 ","永久解鎖 ")+p.displayPrice) { Task { await shop.transact(restore:false) } }
                } else { Text(L("仅供预览","Preview only","プレビュー限定","僅供預覽")) }
            } else {
                Text(choice == 1 ? L("通关七区","Clear all 7 districts","全7区をクリア","通關七區")+"  \(game.progress.cleared)/7" : L("成功盲挖","Blind digs","振動だけで発掘","成功盲挖")+"  \(game.progress.perfectDigs)/3").foregroundStyle(Color.golden)
            }
            if reduced && choice>0 {
                Text(L("已减弱动态效果，实战改用静态彩环","Reduce Motion shows a steady halo in play.","視差効果を減らす場合は固定の光輪になります。","已減少動態效果，實戰改用靜態彩環")).font(.game(13)).foregroundStyle(Color.neon)
            }
            if StyleShop.enabled {
                Button(L("恢复购买","Restore purchases","購入を復元","回復購買")) { Task { await shop.transact(restore:true) } }
                if !shop.message.isEmpty { Text(shop.message).font(.game(13)) }
            }
        }.disabled(shop.busy).onAppear { choice = game.previewBond ? 4 : game.equippedTrail }.task { await shop.load() }
    }
}
