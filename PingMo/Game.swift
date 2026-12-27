import SwiftUI
import SpriteKit

enum Page { case home, game, result }
enum Sheet { case help, gear, pause, options, room, deploy, career, training, habitat, journey, stats, styles, sets, rush, crew }

final class Game:ObservableObject {
    @Published var language = Language.selected {
        didSet { Language.selected = language; UserDefaults.standard.set(language.rawValue,forKey:"ui.language") }
    }
    let stats = PlayStats()
    let matchRules = MatchRules()
    let effects = StyleShop()
    var previewBond = false
    @Published var rush = RushBook.load()
    var bondGain = 0
    var equippedTrail:Int {
        effects.available(effects.selection,progress,friend:rush.level(book.beast)) ? effects.selection : 0
    }
    func seat(_ id:Int,ready:Bool = true) -> Seat {
        Seat(id:id,beast:book.beast,item:book.equipped,ready:ready,badge:book.badge?.style,trail:equippedTrail)
    }
    func awardBond(_ points:Int) -> Int {
        var record = rush
        let delta = record.bond(book.beast,points)
        if delta>0 { rush = record;record.save() }
        return delta
    }
    @Published var progress = JourneyProgress.load()
    @Published var mission:Mission?
    @Published var objectiveCount = 0
    var goalReached:Bool { objectiveCount >= (mission?.goal ?? 0) }
    var missionBonus = 0
    var newPlayer:Bool { progress.soloRuns<3 }
    var protection:Bool { !duo && mode == .raid && newPlayer }
    @Published var page = Page.home
    @Published var sheet:Sheet?
    @Published var book = CollectionBook.resumeFromCamp() {
        didSet { book.save(); applySettings() }
    }
    @Published var career = Career.load()
    @Published var music = UserDefaults.standard.object(forKey:"music.on") as? Bool ?? true {
        didSet { UserDefaults.standard.set(music,forKey:"music.on"); sound.musicEnabled = music }
    }
    @Published var mode = Mode.raid
    @Published var blind = false
    var canBlind:Bool { book.haptics && feedback.supportsHaptics }
    func foundDig(blind:Bool) {
        if blind {
            progress.perfectDigs += 1;progress.save()
            stats.log("dig.blindSuccess")
        }
        stats.log("dig.found")
    }
    @Published var standings:[Standing] = []
    @Published var roster:[Seat] = []
    @Published var waiting = Set<Int>()
    @Published var autoMatch = false
    var consent:Mode?
    var readyTimer:Timer?
    var seed = 0
    var duo = false
    var guest = false
    var local = 0
    var localPaused:Bool { waiting.contains(local) }
    var remotePaused:Bool { !waiting.subtracting([local]).isEmpty }
    private var didVisit = false
    var foreground = true
    let feedback = MotionFeedback()
    let sound = GameSounds()
    let link = Nearby()
    let radar = Radar()
    lazy var world:Island = {
        let scene = Island()
        scene.game = self
        scene.scaleMode = .resizeFill
        return scene
    }()
    @Published var seconds = 0
    @Published var hits = 0
    @Published var finds:[Treasure] = []
    @Published var dig:Excavation?
    @Published var cooldown = 0
    @Published var notice = ""
    @Published var warning = false
    @Published var dropped:Treasure?
    @Published var ending:Ending?
    @Published var score = 0
    @Published var alive = 0
    @Published var position = 0
    @Published var extraction = 0.0
    @Published var stormTime = 0.0
    @Published var event = ""
    @Published var worn:Treasure?
    var banked:[Treasure] = []
    var insured:Treasure?
    var gain = 0
    var seasonPrize:Treasure?
    var noticeUntil:Double = 0
    var active:Bool { page == .game && sheet == nil && foreground && (!duo || !link.recovering) }
    var spectating:Bool { ending != nil && page == .game }

    init() { applySettings(); configureLink() }
    private func applySettings() {
        feedback.hapticsEnabled = book.haptics
        feedback.sensitivity = book.sensitivity
        feedback.beast = book.beast
        sound.beast = book.beast
        sound.enabled = book.sounds
        sound.musicEnabled = music
    }
    func appActive(_ value:Bool) {
        if value && (!foreground || !didVisit) { didVisit = true;stats.visit() }
        if !value { stats.save() }
        foreground = value
        if !value {
            if page == .game && sheet == nil { pause() }
            feedback.stop()
        } else if page == .game && waiting.isEmpty && sheet == .pause && (!duo || !link.recovering) { resume() }
        sound.setMusic(active:value,playing:page == .game)
    }
    func touch() { sound.play(.click); feedback.click() }
    func select(_ piece:Treasure) {
        book.equip(piece)
        world.changeAccessory()
        dismiss()
    }
    func chooseBeast(_ i:Int) {
        guard page == .home, Species.names.indices.contains(i) else { return }
        book.beast = i
        world.showHome()
        touch()
    }
    func trained() {
        var saved = book
        if saved.awardMilestone() != nil { book = saved;_ = awardBond(5);world.changeAccessory() }
        stats.log("training.complete");stats.save()
    }
    func expedition(_ choice:Mission) {
        guard page == .home, progress.open(choice) else { return }
        mode = .raid;mission = choice;enter()
    }
    func enter() {
        guard mode != .pairs else { present(.room);return }
        leaveRoom()
        roster = [seat(0)]
        begin(peer:0,seed:mission?.seed ?? Int.random(in:0..<240))
    }
    func begin(peer:Int,seed:Int) {
        guard let slot = roster.firstIndex(where:{$0.id == peer}),
              roster[slot].item.uuid == book.equipped.uuid,
              book.canDeploy,roster[slot].valid,roster[slot].beast == book.beast else { return }
        self.seed = seed;local = slot; duo = roster.count>1;guest = slot != 0
        if duo || mode != .raid { mission = nil }
        objectiveCount = 0;missionBonus = 0;bondGain = 0
        stats.log("start");stats.log("mode."+String(mode.rawValue))
        if duo { stats.log("multiplayer") }
        if let mission { stats.log("chapter."+String(mission.id)) }
        stats.save()
        waiting.removeAll();standings = [];ending = nil
        finds = [];banked = [];insured = nil;seasonPrize = nil
        hits = 0;seconds = mode.duration;cooldown = 0;notice = "";noticeUntil = 0
        score = 0;alive = Island.count;position = 1;extraction = 0;stormTime = 0;event = ""
        worn = book.equipped; dropped = nil; sheet = nil; dig = nil; warning = false
        blind = blind && canBlind
        feedback.start(); feedback.calibrate()
        sound.setMusic(active:foreground,playing:true); sound.play(.enter)
        page = .game
        world.begin()
        if !foreground { pause() }
    }
    private func pause() {
        feedback.stop();sheet = .pause
        waiting.insert(local)
        changePause(true)
    }
    func present(_ sheet:Sheet) {
        previewBond = sheet == .styles && self.sheet == .crew
        touch()
        if sheet == .pause { pause() }
        else {
            if sheet == .room { mission = nil;leaveRoom() }
            if sheet == .training { stats.log("training.open");stats.save() }
            if sheet == .deploy { mission = nil;stats.log("deploy") }
            if sheet == .deploy && mode == .pairs { mode = .raid }
            if sheet == .career { career = .load() }
            self.sheet = sheet
        }
    }
    func resume() {
        if !spectating {
            feedback.start(); feedback.calibrate()
            tell(L("握姿已校准","Grip calibrated","姿勢を調整しました","握姿已校準"),for:1.2)
        }
        sheet = nil
    }
    func dismiss() {
        if sheet == .room { leaveRoom() }
        if page == .game {
            guard !duo || !link.recovering else { return }
            if localPaused { waiting.remove(local);changePause(false) }
            guard !remotePaused,foreground else { return }
            resume()
        } else { sheet = nil }
        touch()
    }

    /// Each device commits exactly once, even if a spectator later leaves the room.
    func settle(_ end:Ending) {
        guard page == .game,ending == nil else { return }
        stats.log("end."+end.rawValue);stats.log("hits",by:hits)
        if end.won { stats.log("win") }
        ending = end;dig = nil;extraction = 0
        banked = end == .extracted ? finds : [insured].compactMap { $0 }
        var saved = book
        saved.rounds += 1
        saved.recordHits(hits,for:roster[local].item)
        for item in banked where item.uuid != insured?.uuid { saved.restore(item) }
        saved.releaseUnbanked(finds)
        if !duo && mode == .raid {
            var record = progress
            record.soloRuns += 1
            missionBonus = record.reward(for:mission,count:objectiveCount,extracted:end == .extracted)
            if missionBonus>0 { saved.addMaterials(missionBonus); stats.log("chapter.firstWin") }
            record.save();progress = record
        }
        stats.log("banked",by:banked.count);stats.save()
        if end != .offline && end != .leave && (end.won || hits>0 || !banked.isEmpty || score>0) {
            bondGain = awardBond((end.won ? 6:2)+(missionBonus>0 ? 3:0))
        }
        gain = career.record(end,hits:hits,saved:banked.count,score:score)
        if career.points>=100 { seasonPrize = saved.mint(Treasure.seasonStyle) }
        book = saved
        if end == .water || end == .storm { sound.play(.splash); feedback.lost() }
        else if end.won { sound.play(.win); feedback.success() }
        else { touch() }
        DispatchQueue.main.asyncAfter(deadline:.now()+0.65) { [weak self] in
            if self?.ending != nil { self?.feedback.stop() }
        }
    }
    func finish(_ end:Ending,notify:Bool = true) {
        guard page == .game else { return }
        settle(end)
        if duo && notify { send(.end(guest ? .leave : .offline)) }
        sheet = nil;page = .result
        sound.setMusic(active:foreground,playing:false)
    }
    func home() {
        standings = [];feedback.stop();leaveRoom()
        sheet = nil;page = .home;mission = nil;ending = nil
        world.showHome()
        touch()
    }
    func tell(_ message:String, for length:Double = 1.8) {
        notice = message;noticeUntil = world.elapsed+length
    }
    func dropWorn() {
        guard ending == nil,mode.loot,let piece = worn,!piece.isProtected,!protection else { return }
        worn = nil;dropped = piece;book.drop(piece)
        tell(L("饰品撞掉了，快去捡！","Gear dropped! Grab it!","装備を拾い直そう！","飾品撞掉了，快去撿！"),for:2.6)
        sound.play(.drop)
    }
    @discardableResult func claim(_ style:Int, owner:Int? = nil,dropHits:Int = 0) -> Bool {
        guard mode.loot, ending == nil else { return false }
        var saved = book
        if let owner,owner == local {
            guard let piece = dropped,piece.style == style else { return false }
            saved.restore(piece);saved.equip(piece);dropped = nil;worn = piece
            world.changeAccessory();tell(L("捡回了","Recovered ","回収 ","撿回了")+piece.name)
        } else {
            let newItem:Treasure?
            if let owner,roster.indices.contains(owner) {
                let origin = roster[owner].item.afterBattle(dropHits)
                guard !origin.isProtected,origin.style == style,!finds.contains(where:{$0.uuid == origin.uuid}) else { return false }
                newItem = saved.importPrize(origin)
                if let newItem { saved.drop(newItem) }
            } else { newItem = saved.reserve(style) }
            guard let piece = newItem else { tell(L("该款编号已满","Edition limit reached","発行上限です","該款編號已滿"));return false }
            finds.append(piece)
            // Reserve every serial immediately. Save the best item atomically with
            // the issue ledger, so a cold launch cannot duplicate or lose the slot.
            if insured == nil || piece.rarity > (insured?.rarity ?? -1) {
                if let insured { saved.drop(insured) }
                insured = piece;saved.restore(piece)
            }
            tell(L("获得 ","Got ","入手 ","獲得 ")+piece.name+" · "+(piece.uuid == insured?.uuid ? L("安全格","Safe","保証","保險格") : L("待撤离","At risk","持ち帰ろう","待撤離")),for:2.2)
            if mission?.kind == .loot { objectiveCount = 1 }
            stats.log("find");world.celebrate()
        }
        book = saved
        if (finds.last?.rarity ?? 0)>=2 { feedback.treasure() } else { feedback.success() }
        sound.play(.treasure)
        return true
    }
}
