import Combine
import Foundation
import Network

#if !os(iOS)
private func L(_ zh:String,_ en:String,_ ja:String,_ tw:String) -> String { zh }
#endif

/// Seat IDs and receipts survive a short transport outage. Reliable packets are
/// replayed in order. Outdated snapshots and steering are deliberately discarded.
final class Nearby: ObservableObject {
    @Published private(set) var rooms: [String] = []
    @Published private(set) var status = ""
    @Published private(set) var connected = false
    @Published private(set) var roomName = ""
    @Published private(set) var peers: [Int] = []
    @Published private(set) var localID = -1
    @Published private(set) var recovering = false
    @Published private(set) var latency: Int?
    private(set) var hosting = false
    var onConnect: ((Int) -> Void)?
    var onData: ((Int, Data) -> Void)?
    var onDisconnect: ((Int) -> Void)?
    var onRecovery: ((Int, Bool) -> Void)?

    private static let service = "_pingmo._tcp"
    private static let version = 4
    private static let limit = 256 * 1024
    private static let backlog = 2 * 1024 * 1024
    private static let grace: Double = 12
    private var locked = false
    private var listener: NWListener?
    private var browser: NWBrowser?
    private var endpoints: [String: NWEndpoint] = [:]
    private var endpoint: NWEndpoint?
    private var streams: [Int: NWConnection] = [:]
    private var pending: [ObjectIdentifier:NWConnection] = [:]
    private var sendingBytes: [Int: Int] = [:]
    private var session: URLSession?
    private var relay: URLSessionWebSocketTask?
    private var relayURL: URL?
    private var relayBytes = 0
    private var relayToken: String?
    private var joined = false
    private var matching = false
    private var channels = [Int: Channel]()
    private var timer: Timer?
    private var opened = 0.0
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    private final class Channel {
        var token = ""
        var sent: UInt32 = 0, received: UInt32 = 0
        var unacked = [UInt32:Data]()
        var bytes = 0
        var last = ProcessInfo.processInfo.systemUptime
        var pause: Double?
        var probe = 0.0
        var latency: Int?
        var requests = 0, receivedBytes = 0
        var since = 0.0
    }

    private var waiting: String { matching
        ? L("正在匹配…","Finding players…","マッチング中…","正在配對…")
        : L("等待好友加入…","Waiting for friends…","参加待ち…","等待好友加入…") }
    private var full: String { L("房间已满或无法连接","Room full or unavailable","満室または接続失敗","房間已滿或無法連線") }
    private var mismatch: String { L("游戏版本不匹配","Version mismatch","バージョンが異なります","遊戲版本不符") }
    private var disconnected: String { L("连接已断开","Connection lost","接続が切れました","連線已中斷") }
    private var timedOut: String { L("连接超时，请重试","Connection timed out. Retry.","接続がタイムアウトしました","連線逾時，請重試") }
    private var invalid: String { L("网络数据无效","Invalid network message","通信データが無効です","網路資料無效") }

    private func roomStatus() {
        if recovering {
            status = L("网络波动，正在重连…","Reconnecting…","再接続中…","網路不穩，正在重新連線…")
        } else if hosting {
            let n = peers.count + 1
            status = !peers.isEmpty ? L("房间内 \(n) / 8 人","\(n) / 8 players","\(n) / 8 人","房間內 \(n) / 8 人") :
                locked ? L("其他玩家已离开","Others left","他のプレイヤーが退出しました","其他玩家已離開") : waiting
        } else if connected {
            status = L("已加入房间","Joined","入室しました","已加入房間")
        }
    }

    private func arrive(_ id: Int, token: String = "") {
        guard !locked, !peers.contains(id) else { return }
        let channel = Channel()
        channel.token = token
        channels[id] = channel
        peers = (peers + [id]).sorted()
        connected = true
        roomStatus()
        startClock()
        onConnect?(id)
    }

    private func leave(_ id: Int, reason: String? = nil) {
        guard peers.contains(id) else { return }
        channels[id] = nil
        peers.removeAll { $0 == id }
        connected = !peers.isEmpty
        recovering = channels.values.contains { $0.pause != nil }
        if hosting { roomStatus() }
        else { status = reason ?? L("房主已离开","Host left","ホストが退出しました","房主已離開") }
        onDisconnect?(id)
    }

    private func markAway(_ id: Int) {
        guard let c = channels[id], c.pause == nil else { return }
        c.pause = now
        recovering = true
        roomStatus()
        onRecovery?(id,true)
    }

    private func restore(_ id: Int) {
        guard let c = channels[id] else { return }
        let wasAway = c.pause != nil
        c.pause = nil
        c.last = now
        c.probe = 0
        for key in c.unacked.keys.sorted() {
            if let data = c.unacked[key] { raw(data, id) }
        }
        recovering = channels.values.contains { $0.pause != nil }
        roomStatus()
        if wasAway { onRecovery?(id,false) }
    }

    private func startClock() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in self?.tick() }
    }

    private func tick() {
        if let task = relay, !joined, now - opened > (recovering ? 3 : 12) {
            task.cancel()
            socketLost()
        }
        for id in peers {
            guard let c = channels[id] else { continue }
            if let start = c.pause {
                if now - start > Self.grace {
                    if hosting && (relayURL == nil || joined) {
                        removeStream(id)
                        leave(id, reason: timedOut)
                    } else { terminal(timedOut); return }
                }
                continue
            }
            if now - c.last > 4.5 {
                if relayURL != nil {
                    // The relay tracks the absent seat. A dead local socket needs a fresh connection.
                    if now - relayLast > 4.5 { socketLost() }
                } else { closeStream(id) }
                continue
            }
            if c.probe == 0 || now - c.probe > 2 {
                c.probe = now
                raw(Data([3]), id)
            }
        }
        if recovering {
            if let url = relayURL, relay == nil { openSocket(url) }
            else if !hosting, relayURL == nil, streams[0] == nil, let endpoint {
                connect(NWConnection(to: endpoint, using: Self.parameters()), id: 0)
            }
        }
        let next = channels.values.compactMap(\.latency).max()
        if latency != next { latency = next }
    }

    private func raw(_ data: Data, _ id: Int) {
        guard channels[id]?.pause == nil else { return }
        if relayURL != nil {
            guard joined else { return }
            var frame = Data([UInt8(id)])
            frame.append(data)
            sendRelay(.data(frame), size: frame.count)
        } else if let stream = streams[id] { write(data, to: stream, id: id) }
    }

    func send(_ data: Data, to peer: Int? = nil, reliable: Bool = true) {
        guard connected, data.count <= Self.limit else { return }
        for id in peer.map({ [$0] }) ?? peers {
            guard let c = channels[id] else { continue }
            if !reliable {
                var packet = Data([0])
                packet.append(data)
                raw(packet, id)
                continue
            }
            guard c.bytes + data.count <= Self.backlog, c.unacked.count < 512 else {
                removeStream(id)
                leave(id,reason: disconnected)
                continue
            }
            c.sent += 1
            var sequence = c.sent.bigEndian
            var packet = Data([1])
            withUnsafeBytes(of: &sequence) { packet.append(contentsOf: $0) }
            packet.append(data)
            c.unacked[c.sent] = packet
            c.bytes += packet.count
            raw(packet, id)
        }
    }

    private func accept(_ data: Data, from id: Int) {
        guard let c = channels[id], let kind = data.first else { return }
        if now - c.since > 1 { c.since = now; c.requests = 0; c.receivedBytes = 0 }
        c.requests += 1
        c.receivedBytes += data.count
        guard c.requests <= 400 && c.receivedBytes <= 4 * 1024 * 1024 else { return }
        c.last = now
        switch kind {
        case 0: onData?(id, Data(data.dropFirst()))
        case 1, 2:
            guard data.count >= 5 else { return }
            let number = data.dropFirst().prefix(4).reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
            if kind == 2 {
                if let pending = c.unacked.removeValue(forKey: number) { c.bytes -= pending.count }
                return
            }
            guard number > 0 && number <= c.received + 1 else { return }
            var ack = Data(data.prefix(5))
            ack[0] = 2
            raw(ack,id)
            guard number > c.received else { return }
            c.received = number
            onData?(id,Data(data.dropFirst(5)))
        case 3: raw(Data([4]),id)
        case 4 where c.probe > 0:
            let ms = max(1, Int((now-c.probe)*1000))
            c.latency = ((c.latency ?? ms)*2 + ms)/3
            c.probe = 0
        case 5:
            removeStream(id)
            leave(id)
        case 6 where !hosting: locked = true
        default: break
        }
    }

    func lock() {
        guard !locked else { return }
        locked = true
        guard hosting else { return }
        // Retain the existing port for known peers, but remove the room from Bonjour.
        if let listener { listener.service = nil }
        if relay != nil { control(["op": "lock", "ids": peers]) }
        for id in peers { raw(Data([6]), id) }
    }

    func stop() {
        for (id,stream) in streams where peers.contains(id) {
            stream.send(content: Data([0,0,0,1,5]), contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { _ in stream.cancel() })
            DispatchQueue.main.asyncAfter(deadline: .now()+0.5) { stream.cancel() }
            streams.removeValue(forKey: id)
        }
        cancelAll()
        endpoints.removeAll()
        endpoint = nil
        locked = false
        matching = false
        hosting = false
        rooms = []
        peers = []
        localID = -1
        roomName = ""
        connected = false
        recovering = false
        latency = nil
        status = ""
    }

    private func cancelAll() {
        timer?.invalidate()
        timer = nil
        listener?.cancel()
        listener = nil
        browser?.cancel()
        browser = nil
        for stream in streams.values { stream.cancel() }
        for stream in pending.values { stream.cancel() }
        streams.removeAll()
        pending.removeAll()
        channels.removeAll()
        sendingBytes.removeAll()
        closeRelay()
        relayURL = nil
        relayToken = nil
    }

    deinit { cancelAll() }

    #if os(macOS)
    // CLI integration tests cut the actual socket without an orderly "leave".
    func interruptTransport() {
        if relay != nil { relay?.cancel(with: .goingAway, reason: nil) }
        else if streams[0] != nil { closeStream(0) }
    }
    #endif

    // MARK: - Bonjour discovery and TCP

    private static func parameters() -> NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 5
        tcp.keepaliveInterval = 2
        tcp.keepaliveCount = 3
        tcp.connectionTimeout = 10
        tcp.connectionDropTime = 10
        let params = NWParameters(tls: nil, tcp: tcp)
        params.includePeerToPeer = true
        return params
    }

    private func report(_ error: NWError) {
        switch error {
        case .dns(-65570), .posix(.EACCES), .posix(.EPERM):
            status = L("请在设置中允许访问本地网络","Allow local network access in Settings.","設定でローカルネットワークを許可してください","請在設定中允許存取區域網路")
        default:
            status = L("请检查 Wi-Fi 后重试","Check Wi-Fi and retry.","Wi-Fi を確認して再試行してください","請檢查 Wi-Fi 後重試")
        }
    }

    func host() {
        stop()
        hosting = true
        localID = 0
        roomName = "pingMo-\(Int.random(in: 1000...9999))"
        status = L("正在创建房间…","Creating room…","ルーム作成中…","正在建立房間…")
        do {
            let task = try NWListener(using: Self.parameters())
            listener = task
            task.service = NWListener.Service(name: roomName, type: Self.service)
            task.serviceRegistrationUpdateHandler = { [weak self, weak task] change in
                guard let self, let task, self.listener === task else { return }
                if case let .add(.service(name, _, _, _)) = change {
                    self.roomName = name
                    if !self.connected { self.status = self.waiting }
                }
            }
            task.stateUpdateHandler = { [weak self, weak task] state in
                guard let self, let task, self.listener === task else { return }
                switch state {
                case .ready: if !self.connected { self.status = self.waiting }
                case .waiting(let error): self.report(error)
                case .failed(let error):
                    self.listener = nil
                    self.report(error)
                default: break
                }
            }
            task.newConnectionHandler = { [weak self, weak task] connection in
                guard let self, let task, self.listener === task, self.pending.count < 16 else {
                    connection.cancel()
                    return
                }
                self.admit(connection)
            }
            task.start(queue: .main)
        } catch {
            status = L("房间创建失败","Could not create room","ルームを作成できません","無法建立房間")
        }
    }

    func browse() {
        stop()
        status = L("正在寻找附近的房间…","Searching nearby…","近くのルームを検索中…","正在搜尋附近的房間…")
        let task = NWBrowser(for: .bonjour(type: Self.service, domain: nil), using: Self.parameters())
        browser = task
        task.stateUpdateHandler = { [weak self, weak task] state in
            guard let self, let task, self.browser === task else { return }
            switch state {
            case .ready: self.updateRooms(task.browseResults)
            case .waiting(let error):
                self.updateRooms([])
                self.report(error)
            case .failed(let error):
                self.browser = nil
                self.updateRooms([])
                self.report(error)
            default: break
            }
        }
        task.browseResultsChangedHandler = { [weak self, weak task] results, _ in
            guard let self, let task, self.browser === task else { return }
            self.updateRooms(results)
        }
        task.start(queue: .main)
    }

    private func updateRooms(_ results: Set<NWBrowser.Result>) {
        endpoints.removeAll()
        for result in results {
            if case let .service(name, _, _, _) = result.endpoint, name.hasPrefix("pingMo-") {
                endpoints[name] = result.endpoint
            }
        }
        rooms = endpoints.keys.sorted()
        status = rooms.isEmpty ? L("正在寻找附近的房间…","Searching nearby…","近くのルームを検索中…","正在搜尋附近的房間…") : L("选择好友的房间","Choose a room","ルームを選択","選擇好友的房間")
    }

    func join(_ name: String) {
        guard browser != nil, let endpoint = endpoints[name] else { return }
        stop()
        roomName = name
        status = L("正在连接…","Connecting…","接続中…","正在連線…")
        self.endpoint = endpoint
        connect(NWConnection(to: endpoint, using: Self.parameters()), id: 0)
    }

    /// Read a bounded hello before allocating a seat. A reconnect must present
    /// the random, in-memory ticket assigned to that seat during the handshake.
    private func admit(_ connection: NWConnection) {
        let key = ObjectIdentifier(connection)
        pending[key] = connection
        connection.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now()+4) { [weak self] in
            self?.pending.removeValue(forKey:key)?.cancel()
        }
        connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self, weak connection] head,_,_,_ in
            guard let self, let connection, self.pending[key] === connection else { return }
            let length = head?.reduce(0) { ($0<<8) | Int($1) } ?? 0
            guard head?.count == 4, length == 2 || length == 38 else {
                self.pending.removeValue(forKey: key)?.cancel()
                return
            }
            connection.receive(minimumIncompleteLength: length, maximumLength: length) {
                [weak self, weak connection] body,_,_,_ in
                guard let self, let connection, self.pending.removeValue(forKey:key) === connection else { return }
                guard let body, body.count == length, body[0] == Self.version else { connection.cancel(); return }
                let requested = Int(body[1])
                let id: Int
                let ticket: String
                if requested == 0, length == 2, !self.locked,
                   let available = (1...7).first(where: { self.channels[$0] == nil }) {
                    id = available
                    ticket = UUID().uuidString
                } else if self.locked, let saved = self.channels[requested],
                          String(data:body.dropFirst(2),encoding:.utf8) == saved.token {
                    id = requested
                    ticket = saved.token
                    self.removeStream(id)
                } else { connection.cancel(); return }
                self.streams[id] = connection
                var reply = Data([UInt8(Self.version),UInt8(id)])
                reply.append(contentsOf: ticket.utf8)
                self.write(reply, to:connection, id:id)
                self.read(connection,id:id)
                if self.channels[id] == nil { self.arrive(id,token:ticket) }
                else { self.restore(id) }
            }
        }
    }

    private func connect(_ connection: NWConnection, id: Int) {
        streams[id] = connection
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection, self.streams[id] === connection else { return }
            switch state {
            case .ready:
                var hello = Data([UInt8(Self.version),UInt8(max(0,self.localID))])
                if let c = self.channels[0] { hello.append(contentsOf:c.token.utf8) }
                self.write(hello,to:connection,id:0)
                self.read(connection,id:0,handshake:true)
            case .waiting(let error): if !self.recovering { self.report(error) }
            case .failed, .cancelled: self.closeStream(id)
            default: break
            }
        }
        connection.start(queue:.main)
        DispatchQueue.main.asyncAfter(deadline:.now() + (recovering ? 2.5:12)) { [weak self, weak connection] in
            guard let self, let connection, self.streams[id] === connection,
                  !self.connected || self.recovering else { return }
            self.closeStream(id,self.timedOut)
        }
    }

    private func write(_ data: Data, to connection: NWConnection, id: Int) {
        guard sendingBytes[id, default: 0] < Self.backlog else { closeStream(id); return }
        var length = UInt32(data.count).bigEndian
        var frame = withUnsafeBytes(of: &length) { Data($0) }
        frame.append(data)
        let size = frame.count
        sendingBytes[id, default: 0] += size
        connection.send(content: frame, completion: .contentProcessed { [weak self, weak connection] error in
            guard let self, let connection, self.streams[id] === connection else { return }
            self.sendingBytes[id, default: 0] -= size
            if error != nil { self.closeStream(id) }
        })
    }

    private func read(_ connection: NWConnection, id: Int, payload: Int? = nil, handshake: Bool = false) {
        let size = payload ?? 4
        connection.receive(minimumIncompleteLength: size, maximumLength: size) {
            [weak self, weak connection] data, _, complete, error in
            guard let self, let connection, self.streams[id] === connection else { return }
            guard let data, data.count == size else { self.closeStream(id); return }
            if payload == nil {
                let count = data.reduce(0) { ($0 << 8) | Int($1) }
                guard count > 0 && count <= Self.limit + 5 else { self.closeStream(id,self.invalid); return }
                self.read(connection,id:id,payload:count,handshake:handshake)
                return
            }
            if handshake {
                guard data.count == 38, data[0] == Self.version, (1...7).contains(data[1]),
                      let token = String(data:data.dropFirst(2),encoding:.utf8), UUID(uuidString:token) != nil else {
                    self.closeStream(id,self.mismatch)
                    return
                }
                let assigned = Int(data[1])
                if let known = self.channels[0] {
                    guard known.token == token, self.localID == assigned else { self.closeStream(id);return }
                    self.restore(0)
                } else {
                    self.endpoint = connection.currentPath?.remoteEndpoint ?? self.endpoint
                    self.localID = assigned
                    self.arrive(0,token:token)
                }
            } else { self.accept(data,from:id) }
            guard self.streams[id] === connection else { return }
            if complete || error != nil { self.closeStream(id) }
            else { self.read(connection,id:id) }
        }
    }

    private func removeStream(_ id: Int) {
        streams.removeValue(forKey:id)?.cancel()
        sendingBytes.removeValue(forKey:id)
    }

    private func closeStream(_ id: Int, _ reason: String? = nil) {
        removeStream(id)
        if locked, channels[id] != nil { markAway(id);return }
        if !hosting && !connected { status = reason ?? full }
        leave(id,reason:reason)
    }

    // MARK: - WebSocket relay
    private var relayLast = 0.0
    private var requestCode = ""

    static func server(_ text:String) -> URL? {
        guard let url = URL(string:text.trimmingCharacters(in:.whitespacesAndNewlines)),
              let name = url.host?.lowercased(), !name.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil else { return nil }
        if url.scheme?.lowercased() == "wss" { return url }
        guard url.scheme?.lowercased() == "ws" else { return nil }
        if ["localhost","::1","[::1]"].contains(name) || name.hasSuffix(".local") { return url }
        let fields = name.components(separatedBy:".")
        let ip = fields.compactMap { UInt8($0) }
        guard fields.count == 4, ip.count == 4, ip.map(String.init) == fields else { return nil }
        return ip[0] == 127 || ip[0] == 10 || (ip[0] == 192 && ip[1] == 168)
            || (ip[0] == 172 && (16...31).contains(ip[1])) ? url:nil
    }

    func online(_ url: URL, code: String?, match: Bool) {
        stop()
        guard Self.server(url.absoluteString) != nil else {
            status = L("请输入有效的服务器地址","Check server address","サーバーアドレスを確認してください","請輸入有效的伺服器位址")
            return
        }
        matching = match
        requestCode = code?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard match || code == nil || validCode(requestCode) else {
            status = L("请输入 6 位数字房间码","Enter the 6-digit room code","6桁のルーム番号を入力してください","請輸入 6 位數字房間碼")
            return
        }
        status = L("正在连接服务器…","Connecting…","サーバーに接続中…","正在連線至伺服器…")
        relayURL = url
        openSocket(url)
        startClock()
    }

    private func openSocket(_ url:URL) {
        opened = now
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config, delegate: nil, delegateQueue: .main)
        self.session = session
        let task = session.webSocketTask(with: url)
        relay = task
        task.maximumMessageSize = Self.limit + 6
        task.resume()
        receiveRelay(task)
        if let token = relayToken {
            control(["op":"resume","version":Self.version,"code":roomName,"id":localID,"token":token])
        } else {
            control(["op":"open","version":Self.version,"mode":matching ? "match":(requestCode.isEmpty ? "host":"join"),"code":requestCode])
        }
    }

    private func validCode(_ code: String) -> Bool {
        code.utf8.count == 6 && code.utf8.allSatisfy { (48...57).contains($0) }
    }

    private func control(_ fields: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: fields),
              let text = String(data: data, encoding: .utf8) else { return }
        sendRelay(.string(text), size: data.count)
    }

    private func sendRelay(_ message: URLSessionWebSocketTask.Message, size: Int) {
        guard let task = relay else { return }
        guard relayBytes < Self.backlog else { socketLost();return }
        relayBytes += size
        task.send(message) { [weak self, weak task] error in
            guard let self, let task, self.relay === task else { return }
            self.relayBytes -= size
            if error != nil { self.socketLost() }
        }
    }

    private func receiveRelay(_ task: URLSessionWebSocketTask) {
        task.receive { [weak self, weak task] result in
            guard let self, let task, self.relay === task else { return }
            self.relayLast = self.now
            switch result {
            case .success(.data(let frame)):
                guard let source = frame.first, self.peers.contains(Int(source)) else { break }
                self.accept(Data(frame.dropFirst()),from:Int(source))
            case .success(.string(let text)): self.handleControl(text)
            default: self.socketLost()
            }
            if self.relay === task { self.receiveRelay(task) }
        }
    }

    private struct Event: Decodable {
        let op: String
        let code: String?
        let id: Int?
        let reason: String?
        let version: Int?
        let token: String?
        let ids: [Int]?
        let away: [Int]?
    }

    private func handleControl(_ text: String) {
        guard text.utf8.count <= 1024,
              let event = try? JSONDecoder().decode(Event.self, from: Data(text.utf8)) else {
            terminal(invalid)
            return
        }
        let id = event.id ?? -1
        switch event.op {
        case "room":
            guard localID == -1, event.version == Self.version, (0...7).contains(id),
                  let token = event.token, token.count == 36, let code = event.code, validCode(code) else {
                terminal(mismatch)
                return
            }
            joined = true
            hosting = id == 0
            relayToken = token
            localID = id
            roomName = code
            if hosting { status = waiting }
            else { arrive(0) }
        case "resumed" where id == localID && !joined:
            guard event.version == Self.version, let ids = event.ids, let away = event.away else { terminal(mismatch);return }
            joined = true
            for peer in peers {
                if !ids.contains(peer) { leave(peer) }
                else if !away.contains(peer) { restore(peer) }
            }
        case "away" where locked: markAway(id)
        case "back" where locked: restore(id)
        case "join" where hosting && (1...7).contains(id): arrive(id)
        case "left" where hosting && (1...7).contains(id): leave(id)
        case "closed": terminal(L("房主已离开","Host left","ホストが退出しました","房主已離開"))
        case "error":
            let messages = [
                "version": mismatch, "full": full,
                "locked": L("本局已开始","Match in progress","対戦は開始済みです","本局已開始"),
                "missing": L("找不到该房间","Room not found","ルームが見つかりません","找不到該房間"),
                "expired": L("重连已过期","Reconnect window closed","再接続の期限が切れました","重新連線已逾時"),
                "busy": L("服务器繁忙，请稍后重试","Server busy. Try again.","サーバー混雑中です","伺服器忙碌，請稍後重試")
            ]
            terminal(messages[event.reason ?? ""] ?? invalid)
        default: terminal(invalid)
        }
    }

    private func closeRelay(retry:Bool = false) {
        relay?.cancel(with: retry ? .goingAway : .normalClosure, reason: nil)
        relay = nil
        session?.finishTasksAndInvalidate()
        session = nil
        relayBytes = 0
        joined = false
    }

    private func socketLost() {
        guard locked, relayToken != nil, connected else { terminal(disconnected);return }
        closeRelay(retry:true)
        for id in peers { markAway(id) }
    }

    private func terminal(_ message:String) {
        let previous = peers
        cancelAll()
        peers = []
        connected = false
        recovering = false
        hosting = false
        status = message
        for id in previous {
            if relay != nil || localID == -1 { break }
            onDisconnect?(id)
        }
        if !connected && listener == nil && relay == nil { hosting = false; roomName = "";localID = -1 }
    }
}
