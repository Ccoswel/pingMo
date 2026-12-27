import SwiftUI

struct NetworkBadge:View {
    @ObservedObject var link:Nearby
    var body:some View {
        Group {
            if link.recovering {
                Label(L("正在重连…","Reconnecting…","再接続中…","正在重新連線…"),systemImage:"arrow.clockwise")
                    .foregroundStyle(Color.golden)
            } else if link.connected,let ms = link.latency {
                Label("\(ms) ms",systemImage:"antenna.radiowaves.left.and.right")
                    .foregroundStyle(ms < 140 ? Color.neon : Color.golden)
                    .accessibilityLabel(L("往返延迟 \(ms) 毫秒","\(ms) milliseconds round trip","往復遅延 \(ms) ミリ秒","來回延遲 \(ms) 毫秒"))
            }
        }.font(.system(size:12,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.75)
    }
}

struct Lobby:View {
    @ObservedObject var game:Game
    @ObservedObject var link:Nearby
    @State private var online = false
    @State private var advanced = false
    @AppStorage("relay.url") private var address = ""
    @State private var code = ""
    @State private var message = ""
    private var inRoom:Bool { link.hosting || link.connected }
    private var me:Seat? { game.roster.first(where:{$0.id == link.localID}) }
    private var selectedServer:URL? {
        let builtIn = Bundle.main.object(forInfoDictionaryKey:"PingMoRelayURL") as? String ?? ""
        return Nearby.server(address.isEmpty ? builtIn : address)
    }

    var body:some View {
        VStack(spacing:13) {
            if !inRoom {
                Picker(L("连接方式","Connection","接続方法","連線方式"),selection:$online) {
                    Text(L("附近联机","Nearby","近くの人","附近連線")).tag(false)
                    Text(L("在线房间","Online","オンライン","線上房間")).tag(true)
                }.pickerStyle(.segmented).onChange(of:online) { _ in game.leaveRoom();message = "" }
            }
            if !link.roomName.isEmpty {
                Text(link.roomName).font(.system(size:21,weight:.black,design:.monospaced))
                    .lineLimit(1).minimumScaleFactor(0.68).foregroundStyle(Color.neon)
            }
            HStack {
                if !link.status.isEmpty || !message.isEmpty {
                    Text(message.isEmpty ? link.status:message).font(.game(14)).foregroundStyle(Color.lilac)
                        .fixedSize(horizontal:false,vertical:true)
                }
                if !link.recovering { NetworkBadge(link:link) }
            }
            if inRoom {
                players
                if !game.autoMatch {
                    if link.hosting {
                        ModePicker(game:game,online:true)
                        if game.mode == .pairs && !game.roster.count.isMultiple(of:2) && !game.roster.isEmpty {
                            Text(L("等待凑齐双人小队","Waiting for even teams","偶数人数で開始できます","等待湊齊雙人小隊")).font(.game(13))
                        }
                        GameButton(text:L("开始对战","Start match","対戦開始","開始對戰"),icon:.play,action:game.startRoom)
                            .disabled(!game.readyToStart).opacity(game.readyToStart ? 1:0.42)
                    } else if let me {
                        Text(game.mode.title+"  /  \(game.mode.duration)s").font(.game(18)).foregroundStyle(Color.neon)
                        ModeGuide(game:game)
                        GameButton(text:me.ready ? L("取消准备","Not ready","準備を解除","取消準備") : L("准备就绪","Ready","準備完了","準備就緒"),
                                   primary:!me.ready) { game.ready(!me.ready) }
                    }
                } else {
                    hint(L("自由混战 · 匹配到玩家后自动开局","Brawl starts automatically after a match.","マッチング後、乱闘が自動で始まります。","自由混戰 · 配對成功後自動開局"))
                }
                GameButton(text:L("离开房间","Leave room","退出","離開房間"),primary:false) { game.leaveRoom() }
            } else if online {
                onlineForm
            } else {
                nearbyForm
            }
        }
    }

    private func hint(_ text:String) -> some View {
        Text(text).font(.game(14,.medium)).foregroundStyle(Color.lilac)
            .lineSpacing(3).fixedSize(horizontal:false,vertical:true)
    }
    private var mascots: some View {
        HStack(spacing:14) {
            ForEach([0,1,5,4],id:\.self) { i in PixelsImage(BeastArt.image(i),51) }
        }
    }
    private var nearbyForm:some View {
        Group {
            mascots
            hint(L("2 至 8 台 iPhone 连接同一 Wi-Fi，允许访问本地网络。加入前请核对房间名。",
                   "Connect 2–8 iPhones to the same Wi-Fi. Allow local network access and check the room name.",
                   "2〜8台で同じ Wi-Fi に接続し、ローカルネットワークを許可してください。参加前にルーム名を確認しましょう。",
                   "2 至 8 台 iPhone 連上相同 Wi-Fi，允許存取區域網路。加入前請核對房間名稱。"))
            ForEach(link.rooms,id:\.self) { name in
                GameButton(text:L("加入 ","Join ","参加 ","加入 ")+name) { link.join(name) }
            }
            GameButton(text:L("创建房间","Create room","ルーム作成","建立房間")) { game.leaveRoom();link.host() }
            GameButton(text:L("搜索附近房间","Find rooms","近くのルームを探す","搜尋附近房間"),primary:false) {
                game.leaveRoom();link.browse()
            }
        }
    }
    private var players:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:4),spacing:7) {
            let seats = game.roster.isEmpty && link.hosting ? [game.seat(0)] : game.roster
            ForEach(Array(seats.enumerated()),id:\.element.id) { i,player in
                let team = game.mode == .pairs ? L("\(i/2+1)队 ","T\(i/2+1) ","\(i/2+1)組 ","\(i/2+1)隊 ") : ""
                let label = player.id == link.localID ? L("你","You","自分","你") :
                    (player.id == 0 ? L("房主","Host","ホスト","房主"):"P\(i+1)")
                VStack(spacing:3) {
                    PixelsImage(BeastArt.image(player.beast),36)
                    Text(team+label).font(.game(12)).foregroundStyle(player.id == link.localID ? Color.golden:.white)
                    Text(player.ready ? L("就绪","Ready","準備OK","就緒"):L("等待","Waiting","待機中","等待"))
                        .font(.game(10)).foregroundStyle(player.ready ? Color.neon:.lilac)
                }.lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.vertical,5).frame(maxWidth:.infinity).background(Cut(c:3).fill(Color.ink))
            }
        }
    }
    private var onlineForm:some View {
        VStack(spacing:11) {
            if selectedServer != nil {
                hint(L("好友房支持四种模式。快速匹配将进入自由混战。",
                       "Try all four modes with friends, or quick match for Brawl.",
                       "フレンド戦は4モード。クイックマッチは乱闘です。","好友房支援四種模式。快速配對將進入自由混戰。"))
                GameButton(text:L("快速匹配","Quick match","クイックマッチ","快速配對")) { connect(quick:true) }
                GameButton(text:L("创建好友房间","Create private room","フレンドルーム作成","建立好友房間"),primary:false) { connect() }
                HStack {
                    TextField(L("6 位房间码","6-digit code","6桁の番号","6 位房間碼"),text:$code)
                        .keyboardType(.numberPad).padding(12).background(Cut(c:3).fill(Color.ink))
                        .onChange(of:code) { v in code = String(v.filter { $0.isASCII && $0.isNumber }.prefix(6)) }
                    GameButton(text:L("加入","Join","参加","加入"),primary:false) { connect(join:true) }.frame(width:102)
                }
            } else {
                mascots
                hint(L("在线服务尚未配置。和好友接入同一 Wi-Fi 就能在附近房间玩。","Online play isn’t set up. Join friends on the same Wi-Fi in Nearby.",
                       "オンラインは未設定です。同じ Wi-Fi なら近くの人と遊べます。","線上服務尚未設定。與好友連上同一 Wi-Fi 即可在附近房間遊玩。"))
                GameButton(text:L("附近联机","Play nearby","近くの人と遊ぶ","附近連線")) { online = false }
            }
            DisclosureGroup(L("高级设置","Advanced","詳細設定","進階設定"),isExpanded:$advanced) {
                VStack(spacing:9) {
                    hint(L("仅使用可信中继，留空使用默认服务。","Only use a trusted relay. Leave blank for the default.",
                           "信頼できる中継先のみ入力してください。空欄で既定に戻ります。","僅使用可信中繼，留空使用預設服務。"))
                    TextField("wss://",text:$address)
                        .keyboardType(.URL).autocorrectionDisabled().textInputAutocapitalization(.never)
                        .padding(12).background(Cut(c:3).fill(Color.ink))
                        .onChange(of:address) { _ in game.leaveRoom();message = "" }
                    if !address.isEmpty && selectedServer == nil {
                        hint(L("请用 wss 地址，局域网可用 ws。","Use wss, or ws on a local network.","wss または LAN 内の ws を使ってください。","請用 wss 位址，區域網路可用 ws。"))
                    }
                    if !address.isEmpty {
                        Button(L("恢复默认","Reset to default","既定に戻す","恢復預設")) { address = "" }
                    }
                }.padding(.vertical,8)
            }.font(.game(13)).foregroundStyle(Color.lilac).tint(Color.neon)
        }
    }
    private func connect(join:Bool = false,quick:Bool = false) {
        guard let url = selectedServer else { return }
        message = "";game.connect(url,code:join ? code:nil,quick:quick)
    }
}
