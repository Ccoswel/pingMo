import Foundation
import CoreGraphics

struct Seat:Codable,Identifiable {
    let id:Int
    let beast:Int
    let item:Treasure
    var ready = true
    // Display IDs alone travel with permanent cosmetics. Only item can be lost.
    var badge:Int? = nil
    var trail:Int = 0
    var valid:Bool {
        (0...7).contains(id) && (0..<6).contains(beast) && item.isValid &&
        !item.isMaterial && !item.isBadge && (0...4).contains(trail) &&
        (badge.map(Treasure.commemorative) ?? true)
    }
}

struct ActorState:Codable {
    let x,y,dx,dy:CGFloat
    let hat:Int?
    let hidden,pinned:Bool
    let score:Int
    let gate,storm:Double
    let surge:Bool
    var valid:Bool {
        x >= -50 && y >= -50 && x < City.span+50 && y < City.span+50 &&
        abs(dx) < 2000 && abs(dy) < 2000 && hat.map({ Treasure.names.indices.contains($0) && !Treasure.commemorative($0) }) != false &&
        (0...100000).contains(score) && (0...1).contains(gate) && (0...4).contains(storm)
    }
}
struct StreetDrop:Codable,Equatable {
    let id:Int
    let style:Int
    let owner:Int
    let point:CGPoint
    var valid:Bool {
        (1...10000).contains(id) && Treasure.names.indices.contains(style) && !Treasure.commemorative(style) &&
        City.bounds.contains(point) && (-1..<Island.count).contains(owner)
    }
}
struct Standing:Codable,Equatable,Identifiable {
    let id,points,cargo:Int
    let end:Ending?
    var valid:Bool { (0...7).contains(id) && (0...100000).contains(points) && (0...256).contains(cargo) }
}

enum Wire:Codable {
    case standings([Standing])
    case hello(Seat), ready(Mode,Bool), lobby([Seat],Mode), start(Int)
    case control(tilt:CGVector,impulse:CGVector)
    case dig(Bool), pin(Bool), requestDig(Bool), challenge(DigTicket)
    case proof(ticket:UUID, samples:[ShakeStep]), ore(UUID,Bool), acceptedOre(UUID,Bool)
    case pause(Bool), waiting([Int])
    case settled(Ending,Int,Int), end(Ending)
    case frame(time:Double,actors:[ActorState],drops:[StreetDrop],broken:[Int])
    case hit(strength:CGFloat,wall:Bool,glass:Bool,at:CGPoint)
    case lost, acquired(StreetDrop,Int), receipt(Int,Bool), brake
}

struct ShakeStep:Codable {
    let strength:Double
    let dt:Double
}

struct DigTicket:Codable {
    let id:UUID
    let target:Double
    let style:Int
    let blind:Bool
    let ground:Int

    var valid:Bool {
        (0.52...0.71).contains(target) && Treasure.names.indices.contains(style) &&
        !Treasure.commemorative(style) && (1...3).contains(ground)
    }
    var excavation:Excavation {
        Excavation(target:target,grade:Treasure.rarity(style),style:style,blind:blind,ground:ground)
    }
    func verifies(_ samples:[ShakeStep],elapsed:Double) -> Bool {
        guard valid, (1...1800).contains(samples.count),elapsed>=1.5,elapsed<16 else { return false }
        var dig = excavation
        for (i,step) in samples.enumerated() {
            guard (0...1).contains(step.strength),step.dt>0,step.dt<=0.051 else { return false }
            let result = dig.update(strength:step.strength,dt:step.dt)
            if result != .digging {
                return result == .found && i == samples.count-1 && dig.duration <= elapsed+0.30 && elapsed-dig.duration < 2.8
            }
        }
        return false
    }
}

/// All ledgers are per match. Only the host offers pickups, grants dig tickets
/// and counts accepted, non-recovery rewards. No guest can set its cargo count.
final class MatchRules {
    var holds = Set<Int>()
    var lastInput = [Int:Double]()
    var lastToggle = [Int:Double]()
    var lastFrame = -1.0
    var lastHit = -1.0
    var known = [Int:StreetDrop]()
    var lastPoint:CGPoint?
    var blind = [Int:Bool]()
    var active = [Int:(ticket:DigTicket,started:Double)]()
    var nextDig = [Int:Double]()
    var current:DigTicket?
    var samples:[ShakeStep] = []
    var submitted:DigTicket?
    var challenge:Excavation? { current?.excavation }
    private var offers = [Int:(slot:Int,drop:StreetDrop)]()
    private var prizes = [UUID:Int]()
    private var counts = [Int:Int]()

    func reset() {
        holds = [];lastInput = [:];lastToggle = [:];lastFrame = -1;lastHit = -1
        known = [:];lastPoint = nil;blind = [:];active = [:];nextDig = [:]
        current = nil;samples = [];submitted = nil;offers = [:];prizes = [:];counts = [:]
    }
    func offer(_ drop:StreetDrop,to slot:Int) { offers[drop.id] = (slot,drop) }
    func receipt(_ id:Int,slot:Int) -> StreetDrop? {
        guard let pending = offers[id],pending.slot == slot else { return nil }
        offers[id] = nil
        return pending.drop
    }
    func abandon(_ slot:Int) -> [Int] {
        let keys = offers.keys.filter { offers[$0]?.slot == slot }
        for key in keys { offers[key] = nil }
        active[slot] = nil
        prizes = prizes.filter { $0.value != slot }
        return keys
    }
    func verify(_ id:UUID,samples:[ShakeStep],slot:Int,now:Double) -> Bool {
        guard let job = active[slot],job.ticket.id == id else { return false }
        active[slot] = nil
        guard job.ticket.verifies(samples,elapsed:now-job.started) else { return false }
        prizes[id] = slot
        nextDig[slot] = now + 3.85
        return true
    }
    func redeem(_ id:UUID,slot:Int) -> Bool {
        guard prizes[id] == slot else { return false }
        prizes[id] = nil
        return true
    }
    func increment(_ slot:Int) -> Int {
        counts[slot,default:0] += 1
        return counts[slot]!
    }
    func permits(_ d:StreetDrop,at p:CGPoint,players:[Seat]) -> Bool {
        guard d.valid,known[d.id] == d,p.distance(d.point) <= 170 else { return false }
        if players.indices.contains(d.owner) {
            let origin = players[d.owner].item
            return origin.style == d.style && !origin.isProtected
        }
        return true
    }
}

#if os(iOS)
extension Game {
    var readyToStart:Bool {
        link.hosting && !link.recovering && roster.count>=2 && link.peers.count+1 == roster.count &&
        roster.allSatisfy(\.ready) && (mode != .pairs || roster.count.isMultiple(of:2))
    }
    func configureLink() {
        link.onConnect = { [weak self] _ in
            guard let self,self.page == .home,self.sheet == .room else { return }
            if !self.link.hosting {
                self.send(.hello(self.seat(self.link.localID,ready:false)))
            }
        }
        link.onRecovery = { [weak self] id,away in
            guard let self,self.page == .game,self.duo,let slot = self.roster.firstIndex(where:{$0.id == id}) else { return }
            if away {
                if self.waiting.insert(slot).inserted { self.matchRules.holds.insert(slot) }
            } else if self.matchRules.holds.remove(slot) != nil {
                self.waiting.remove(slot)
            }
            if !self.guest { self.changePause(false) }
            self.applyPauses()
        }
        link.onDisconnect = { [weak self] id in
            guard let self else { return }
            if self.page == .home {
                if self.link.hosting {
                    self.roster.removeAll { $0.id == id }
                    self.send(.lobby(self.roster,self.mode))
                } else { self.roster = [] }
            } else if self.duo && self.page == .game {
                if self.guest || (!self.link.connected && !self.link.hosting) { self.finish(.offline,notify:false) }
                else if let i = self.roster.firstIndex(where:{$0.id == id}) { self.forfeit(i) }
            }
        }
        link.onData = { [weak self] id,data in
            guard let self, self.link.peers.contains(id), data.count <= (self.link.hosting ? 112 * 1024 : 256 * 1024),
                  let msg = try? JSONDecoder().decode(Wire.self,from:data) else { return }
            self.receive(msg,id)
        }
    }
    func send(_ message:Wire,to slot:Int? = nil) {
        guard link.connected else { return }
        var outgoing = message
        var reliable = true
        switch message {
        case .control: reliable = false
        case .frame:
            reliable = false
            for (slot,job) in matchRules.active where world.elapsed-job.started>15 {
                matchRules.active[slot] = nil
                world.remoteDig(slot,false)
            }
        case .dig(true) where guest:
            outgoing = .requestDig(blind && book.haptics)
        case .dig(false) where guest:
            matchRules.current = nil;matchRules.samples = []
        case .pin(true) where !guest:
            guard let slot else { return }
            let p = world.peerPoint(slot), district = City.district(p)
            let dark = matchRules.blind[slot] ?? false
            let bonus = Streets.Event(time:world.elapsed,seed:seed).bonus(p) + (dark ? 0.18:0)
            guard let style = book.draw(district:district,bonus:bonus) else {
                world.remoteDig(slot,false); send(.pin(false),to:slot); return
            }
            let ticket = DigTicket(id:UUID(),target:.random(in:0.52...0.71),style:style,blind:dark,
                                   ground:[1,3,2,3,2,3,2][district])
            matchRules.active[slot] = (ticket,world.elapsed)
            outgoing = .challenge(ticket)
        case let .acquired(drop,_) where !guest:
            if let slot { matchRules.offer(drop,to:slot) }
        default:break
        }
        guard let packet = try? JSONEncoder().encode(outgoing) else { return }
        if let slot {
            if roster.indices.contains(slot) { link.send(packet,to:roster[slot].id,reliable:reliable) }
        } else { link.send(packet,reliable:reliable) }
    }
    func logStroke(_ strength:Double,_ dt:Double) {
        guard guest,matchRules.current != nil,dt > 0,matchRules.samples.count < 1800 else { return }
        matchRules.samples.append(.init(strength:strength,dt:dt))
    }
    func submitDig() {
        guard guest,let ticket = matchRules.current else { return }
        matchRules.submitted = ticket
        send(.proof(ticket:ticket.id,samples:matchRules.samples))
    }

    func setMode(_ value:Mode) {
        guard mode != value else { return }
        mode = value;touch()
        if sheet == .room && link.hosting {
            for i in roster.indices where i>0 { roster[i].ready = false }
            send(.lobby(roster,value))
        }
    }
    func startRoom() {
        guard readyToStart,sheet == .room else { return }
        matchRules.reset();link.lock()
        let s = Int.random(in:0..<240)
        send(.lobby(roster,mode));send(.start(s));begin(peer:0,seed:s)
    }
    func leaveRoom() {
        readyTimer?.invalidate();readyTimer = nil;consent = nil
        matchRules.reset();link.stop();roster = [];duo = false;guest = false;autoMatch = false
    }
    func connect(_ url:URL,code:String?,quick:Bool) {
        leaveRoom();autoMatch = quick
        if quick { mode = .rumble }
        link.online(url,code:code,match:quick)
    }
    private func receiveLobby(_ message:Wire,_ id:Int) {
        switch message {
        case var .hello(seat) where link.hosting && seat.id == id && seat.valid && link.peers.contains(id):
            guard !roster.contains(where:{$0.id == id}) else { return }
            if roster.isEmpty { roster = [self.seat(0)] }
            guard seat.item == .loan || !roster.contains(where:{$0.item.uuid == seat.item.uuid}) else { return }
            seat.ready = autoMatch;roster.append(seat);roster.sort { $0.id<$1.id }
            send(.lobby(roster,mode))
            if autoMatch,readyTimer == nil {
                readyTimer = Timer.scheduledTimer(withTimeInterval:4,repeats:true) { [weak self] timer in
                    guard let self,self.autoMatch,self.sheet == .room else { timer.invalidate();return }
                    if self.readyToStart { timer.invalidate();self.startRoom() }
                }
            }
        case let .ready(selected,ready) where link.hosting && selected == mode:
            if let i = roster.firstIndex(where:{$0.id == id}) {
                roster[i].ready = ready;send(.lobby(roster,mode))
            }
        case let .lobby(players,selected) where !link.hosting && id == 0:
            guard (1...8).contains(players.count),players.first?.id == 0,players.allSatisfy(\.valid),
                  Set(players.map(\.id)).count == players.count,
                  let me = players.first(where:{$0.id == link.localID}),
                  me.item.uuid == book.equipped.uuid,me.beast == book.beast,me.badge == book.badge?.style,me.trail == equippedTrail,
                  !autoMatch || selected == .rumble else { return }
            if mode != selected { consent = nil }
            mode = selected;roster = players
        case let .start(value) where !link.hosting && id == 0 && (0..<240).contains(value):
            guard roster.count>=2,(consent == mode || (autoMatch && mode == .rumble)),roster.allSatisfy(\.ready) else { return }
            matchRules.reset();link.lock();begin(peer:link.localID,seed:value)
        default:break
        }
    }
    func ready(_ value:Bool) {
        consent = value ? mode:nil
        send(.ready(mode,value))
    }
    func changePause(_ state:Bool) {
        if duo { send(guest ? .pause(state) : .waiting(Array(waiting))) }
    }
    private func applyPauses() {
        if !waiting.isEmpty { sheet = .pause;feedback.stop() }
        else if !link.recovering && foreground && sheet == .pause { resume() }
    }
    private func forfeit(_ i:Int) {
        for key in matchRules.abandon(i) { world.receipt(key,from:i,accepted:false) }
        world.forfeit(i)
        matchRules.holds.remove(i)
        if waiting.remove(i) != nil { changePause(false);applyPauses() }
    }
    private func input(_ msg:Wire,slot:Int) {
        let clock = world.elapsed
        switch msg {
        case let .control(tilt,impulse) where active:
            guard hypot(tilt.dx,tilt.dy)<1.05,hypot(impulse.dx,impulse.dy)<1.05 else { return }
            if impulse != .zero && clock - (matchRules.lastInput[slot] ?? -1) < 0.115 { return }
            if impulse != .zero { matchRules.lastInput[slot] = clock }
            world.remoteInput(slot,tilt,impulse)
        case let .requestDig(dark):
            guard active,mode.loot,matchRules.active[slot] == nil,
                  clock >= (matchRules.nextDig[slot] ?? 0) else { send(.pin(false),to:slot);return }
            matchRules.blind[slot] = dark
            world.remoteDig(slot,true)
        case .dig(false):
            matchRules.active[slot] = nil
            world.remoteDig(slot,false)
        case let .proof(ticket,samples) where mode.loot:
            let approved = matchRules.verify(ticket,samples:samples,slot:slot,now:clock)
            world.remoteDig(slot,false)
            send(.ore(ticket,approved),to:slot)
        case let .acceptedOre(ticket,ok) where mode.loot:
            if matchRules.redeem(ticket,slot:slot),ok { world.cargo(slot,matchRules.increment(slot)) }
        case let .receipt(key,ok) where mode.loot:
            guard let offer = matchRules.receipt(key,slot:slot) else { return }
            world.receipt(key,from:slot,accepted:ok)
            if ok && offer.owner != slot { world.cargo(slot,matchRules.increment(slot)) }
        case let .pause(state):
            if state {
                let now = ProcessInfo.processInfo.systemUptime
                guard !waiting.contains(slot), now - (matchRules.lastToggle[slot] ?? 0) >= 0.5 else { return }
                matchRules.lastToggle[slot] = now
                waiting.insert(slot)
            } else if !matchRules.holds.contains(slot) { waiting.remove(slot) }
            changePause(state);applyPauses()
        case .end(.leave):forfeit(slot)
        default:break
        }
    }
    private func receive(_ message:Wire,_ id:Int) {
        if page == .home && sheet == .room { receiveLobby(message,id);return }
        guard page == .game,duo,let slot = roster.firstIndex(where:{$0.id == id}) else { return }
        if !guest {
            guard slot != local, link.peers.contains(id) else { return }
            input(message,slot:slot)
            return
        }
        guard id == 0 else { return }
        switch message {
        case let .standings(list):
            guard list.count == roster.count,list.allSatisfy(\.valid),
                  list.map(\.id) == Array(roster.indices) else { return }
            standings = list
        case .pin(false):world.confirmDig(false)
        case let .challenge(ticket) where ticket.valid && mode.loot && ending == nil:
            guard matchRules.current == nil, book.available.contains(ticket.style) else {
                world.confirmDig(false);send(.dig(false));return
            }
            matchRules.current = ticket;matchRules.samples = []
            world.confirmDig(true)
        case let .ore(id,approved):
            guard let ticket = matchRules.submitted,ticket.id == id else { return }
            matchRules.submitted = nil
            let accepted = approved && claim(ticket.style)
            if accepted { foundDig(blind:ticket.blind) }
            if !approved { tell(L("挖掘未通过验证，请重试","Dig not verified. Try again.","採掘を確認できません。再試行してください","挖掘未通過驗證，請重試")) }
            send(.acceptedOre(id,accepted))
        case let .waiting(all) where all.count<=8 && all.allSatisfy(roster.indices.contains):
            waiting = Set(all);applyPauses()
        case let .settled(reason,points,rank) where (0...100000).contains(points) && (1...Island.count).contains(rank):
            guard ending == nil,mode.loot == (reason == .extracted) || !reason.won else { return }
            score = points;position = rank;settle(reason)
        case let .end(reason):finish(reason == .leave ? .leave : .offline,notify:false)
        case let .frame(time,actors,drops,broken):
            guard time >= 0,time >= matchRules.lastFrame,time <= Double(mode.duration)+1,actors.count == Island.count,
                  actors.allSatisfy(\.valid),drops.count <= 256,drops.allSatisfy(\.valid),
                  Set(drops.map(\.id)).count == drops.count,
                  broken.count<=Streets.crates.count,broken.allSatisfy(Streets.crates.indices.contains) else { return }
            matchRules.lastFrame = time
            let me = actors[local]
            matchRules.lastPoint = CGPoint(x:me.x,y:me.y)
            matchRules.known = Dictionary(uniqueKeysWithValues:drops.map { ($0.id,$0) })
            world.sync(time,actors,drops,broken)
        case let .hit(strength,wall,glass,point):
            let clock = world.elapsed
            guard !spectating,(0...1).contains(strength),(!glass || wall),
                  City.bounds.insetBy(dx:-60,dy:-60).contains(point),
                  (matchRules.lastPoint ?? world.peerPoint(local)).distance(point) <= 190 else { return }
            if !wall {
                guard clock-matchRules.lastHit >= 0.07 else { return }
                matchRules.lastHit = clock
            }
            world.jolt(strength,wall:wall,glass:glass,at:point)
        case .brake:feedback.brake();sound.play(.brake)
        case .lost where mode.loot && world.elapsed - matchRules.lastHit < 0.45:
            dropWorn()
        case let .acquired(drop,hits) where mode.loot && (0...10000).contains(hits):
            guard let p = matchRules.lastPoint,matchRules.permits(drop,at:p,players:roster) else {
                send(.receipt(drop.id,false));return
            }
            world.accept(drop,hits:hits)
        default:break
        }
    }
}
#endif
