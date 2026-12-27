import SwiftUI

struct CitySets:View {
    @ObservedObject var game:Game
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            Text(L("点亮同区全部图鉴，领取 10 材料。已转手或回收的收藏也计入。","Complete a district in the album for 10 parts. Traded or recycled gear still counts.","各区の図鑑をそろえると素材10個。手放した装備も対象。","點亮同區全部圖鑑，領取 10 材料。已轉手或回收的收藏也計入。"))
                .font(.game(13,.medium)).foregroundStyle(Color.lilac).fixedSize(horizontal:false,vertical:true)
            ForEach(0..<7,id:\.self) { d in
                let items = CollectionBook.districtSet(d)
                let n = items.filter { game.book.catalog[$0] != nil }.count
                let done = game.book.completedSets.contains(d)
                let active = !done && items.count == n
                HStack {
                    VStack(alignment:.leading,spacing:6) {
                        Text(City.names[d]).font(.game(13)).foregroundStyle(Color.white)
                        HStack(spacing:9) {
                            ForEach(items,id:\.self) { style in
                                PixelsImage(BeastArt.item(style),24).opacity(game.book.catalog[style] != nil ? 1:0.24)
                                    .accessibilityLabel(Treasure.names[style])
                            }
                        }
                    }
                    Spacer(minLength:0)
                    Button {
                        if game.book.claimSet(d) { game.stats.log("set");game.sound.play(.treasure);game.touch() }
                    } label: {
                        Text(done ? "✓" : active ? "◆ +10":"\(n)/\(items.count)")
                            .font(.game(14)).foregroundStyle(active ? Color.ink:done ? Color.neon:Color.lilac)
                            .frame(width:74,height:44).background(Cut(c:4).fill(active ? Color.golden:Color.paper))
                    }.disabled(!active)
                }.padding(.horizontal,12).padding(.vertical,6).background(Cut().fill(Color.ink))
            }
            Text("◆ \(game.book.materials)").font(.game(16)).foregroundStyle(Color.neon)
        }
    }
}
