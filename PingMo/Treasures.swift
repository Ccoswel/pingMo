import Foundation

struct Treasure: Codable, Equatable, Identifiable {
    // IDs 0...7 and their original supplies are part of the v1 save format.
    private static let simplified = [
        "日耀王冠","双叶芽","草莓蝴蝶结","海蓝晶","许愿星","月夜魔法帽","红伞菇","樱花",
        "电弧发带","跳频天线","派对磁带","喷气猫耳","闪电终端","星空软糖","三色霓虹","泡泡飞碟",
        "破晓之翼","蒸汽礼帽","深海水母","晶焰龙角","月环卫星","九尾狐面","黑曜日蚀","极光星冠","千瓣花灯",
        "训练勋章","霓虹碎片"
    ]
    private static let english = [
        "Solar Crown","Twin Sprout","Berry Bow","Ocean Gem","Wish Star","Moon Hat","Red Cap","Sakura",
        "Arc Band","Twin Aerials","Mixtape","Jet Ears","Lightning","Star Candy","Neon Trio","Bubble UFO",
        "Dawn Wings","Steam Hat","Sea Jelly","Flame Horns","Lunar Orbit","Fox Mask","Eclipse","Aurora Crown","Bloom Lantern",
        "Training Medal","Neon Shards"
    ]
    private static let japanese = [
        "太陽の王冠","ふたば","苺リボン","海の宝石","願い星","月夜の帽子","赤キノコ","桜",
        "電光バンド","アンテナ","カセット","ジェット耳","稲妻","星のグミ","虹色ネオン","泡の円盤",
        "夜明けの翼","蒸気帽","深海クラゲ","炎の竜角","月の衛星","九尾の面","黒曜の日食","極光の王冠","桜提灯",
        "訓練メダル","ネオンの欠片"
    ]
    private static let traditional = [
        "日耀王冠","雙葉芽","草莓蝴蝶結","海藍晶","許願星","月夜魔法帽","紅傘菇","櫻花",
        "電弧髮帶","跳頻天線","派對磁帶","噴氣貓耳","閃電終端","星空軟糖","三色霓虹","泡泡飛碟",
        "破曉之翼","蒸汽禮帽","深海水母","晶焰龍角","月環衛星","九尾狐面","黑曜日蝕","極光星冠","千瓣花燈",
        "訓練勳章","霓虹碎片"
    ]
    private static func text(_ zh:String, _ en:String, _ ja:String, _ tw:String) -> String {
        #if os(iOS)
        return L(zh,en,ja,tw)
        #else
        return zh
        #endif
    }
    static var names:[String] {
        switch text("zh","en","ja","tw") {
        case "en": return english
        case "ja": return japanese
        case "tw": return traditional
        default: return simplified
        }
    }
    static var rarityNames:[String] {
        switch text("zh","en","ja","tw") {
        case "en": return ["Common","Fine","Rare","Epic","Legendary","Unique"]
        case "ja": return ["コモン","上質","レア","エピック","伝説","唯一"]
        case "tw": return ["普通","精良","稀有","史詩","傳說","唯一"]
        default: return ["普通","精良","稀有","史诗","传说","唯一"]
        }
    }
    // A zero limit marks a renewable material, never a numbered accessory.
    static let limits = [10,80,60,30,24,16,48,36, 72,72,68,38,40,32,24,20, 9,18,10,8,4,3,1,1,9,1,0]
    private static let ranks = [3,0,0,1,2,2,0,1, 0,0,0,1,1,1,2,2, 3,2,3,3,4,4,5,5,3,3,0]
    static let districts = [0,5,1,3,4,2,1,5, 0,2,1,6,0,3,1,2, 4,6,3,6,4,5,0,0,5,0,0]
    static let seasonStyle = 23
    static let sakuraStyle = 24
    static let milestoneStyle = 25
    static let materialStyle = 26
    static let fragmentValue = 3
    static let collectible = 0..<materialStyle
    static func commemorative(_ i:Int) -> Bool { i == seasonStyle || i == milestoneStyle }
    var isMaterial:Bool { style == Self.materialStyle }
    var isBadge:Bool { Self.commemorative(style) }
    var isProtected:Bool { serial == 0 || isBadge }
    var recycleValue:Int { [6,10,15,22,32,45][rarity] }
    static let loan = Treasure(style:1,serial:0)
    private static let loanID = UUID(uuidString:"00000000-0000-0000-0000-000000000001")!

    let style: Int
    fileprivate(set) var serial: Int
    let uuid: UUID
    let acquired: Date?
    fileprivate(set) var battles: Int
    fileprivate(set) var hits: Int
    fileprivate(set) var previousOwners: [String]
    // A fresh per-piece alias on every handoff avoids sharing a player's device/name.
    fileprivate var holder: String
    fileprivate static func alias() -> String { String(UUID().uuidString.prefix(6)) }

    init(style: Int, serial: Int, acquired: Date? = Date()) {
        self.style = style
        self.serial = serial
        uuid = serial == 0 ? Self.loanID : UUID()
        self.acquired = serial == 0 ? nil : acquired
        battles = 0
        hits = 0
        previousOwners = []
        holder = serial == 0 ? "000000" : Self.alias()
    }

    // Local inventory comparisons use the immutable slot. Cross-device transfers
    // always check uuid separately, as a peer has its own numbering system.
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.style == rhs.style && lhs.serial == rhs.serial }
    var id: String { uuid.uuidString }
    fileprivate var slot: String { "\(style)-\(serial)" }
    var name: String { Self.names.indices.contains(style) ? Self.names[style] : Self.text("未知款式","Unknown","不明","未知款式") }
    var number: String {
        if isMaterial { return "+\(Self.fragmentValue)" }
        guard Self.limits.indices.contains(style), serial > 0 else { return Self.text("借用","Loan","貸出","借用") }
        return String(format:"#%03d / %03d",serial,Self.limits[style])
    }
    static func rarity(_ style: Int) -> Int { ranks.indices.contains(style) ? ranks[style] : 0 }
    var rarity: Int { Self.rarity(style) }
    var rarityName: String { Self.rarityNames[rarity] }
    var pattern: Int { Int(uuid.uuid.0) * 256 + Int(uuid.uuid.1) }
    var wear: Double {
        guard serial > 0 else { return 0 }
        return min(1,Double(uuid.uuid.2)/1000 + Double(hits)*0.0007 + Double(battles)*0.001)
    }
    var condition: String {
        switch wear {
        case ..<0.07: return Self.text("崭新出厂","Mint","新品","嶄新出廠")
        case ..<0.15: return Self.text("略有磨损","Light wear","微細な傷","略有磨損")
        case ..<0.38: return Self.text("久经沙场","Field-tested","使用感あり","久經沙場")
        case ..<0.60: return Self.text("破损不堪","Heavily worn","傷だらけ","破損不堪")
        default: return Self.text("战痕累累","Battle-scarred","激戦の跡","戰痕累累")
        }
    }
    func afterBattle(_ n:Int) -> Treasure {
        guard !isProtected, !isMaterial else { return self }
        var item = self
        item.battles = min(1_000_000,battles+1)
        item.hits = min(1_000_000_000,hits+max(0,min(1_000_000_000,n)))
        return item
    }
    var isValid: Bool {
        func token(_ s: String) -> Bool {
            s.utf8.count == 6 && s.utf8.allSatisfy { (48...57).contains($0) || (65...70).contains($0) }
        }
        guard Self.limits.indices.contains(style),
              (0...1_000_000).contains(battles), (0...1_000_000_000).contains(hits),
              previousOwners.count <= 16, token(holder), previousOwners.allSatisfy(token)
        else { return false }
        if let date = acquired, !(0...32_503_680_000).contains(date.timeIntervalSince1970) { return false }
        if serial == 0 { return style == 1 && uuid == Self.loanID && previousOwners.isEmpty && battles == 0 && hits == 0 }
        return serial > 0 && (isMaterial || serial <= Self.limits[style]) && uuid != Self.loanID
    }
}

/// Local apartment finishes stay off the multiplayer wire. A finish belongs to
/// a zone, so replacing a sofa or changing a window never consumes another dye.
struct RoomDecor: Codable, Equatable {
    enum Zone:Int,CaseIterable { case lights, sky, sofa, rug }
    enum Change:Equatable {
        case dye(Zone, Int)
        case expand(Int)
    }
    // These IDs are persisted. Zero is the original artwork in every zone.
    static let hues:[UInt32] = [
        0xff4572,0xff7c3c,0xffc83f,0xbaff4a,0x40f977,0x21f9bc,
        0x33f5ff,0x4196ff,0x7465ff,0xac53ff,0xeb60ff,0xff62ba
    ]
    static let finishes = [10,16,24,36]
    static let slotCosts = [54,105]
    private static let colors = 1...(hues.count*finishes.count)
    private(set) var expansions = 0
    private var selected = Array(repeating:0,count:Zone.allCases.count)
    private var owned = Set<Int>()
    var capacity:Int { 3 + expansions }
    var cacheKey:[Int] { [expansions] + selected }
    init() {}
    init(from decoder:Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        let level = try c.decode(Int.self,forKey:.expansions)
        expansions = (0...Self.slotCosts.count).contains(level) ? level : 0
        let unlocked = try c.decode(Set<Int>.self,forKey:.owned)
        owned = unlocked.filter { Zone(rawValue:$0/100) != nil && Self.colors.contains($0%100) }
        let saved = try c.decode([Int].self,forKey:.selected)
        for zone in Zone.allCases where saved.indices.contains(zone.rawValue) {
            let swatch = saved[zone.rawValue]
            if owns(zone,swatch) { selected[zone.rawValue] = swatch }
        }
    }
    func swatch(_ zone:Zone) -> Int { selected[zone.rawValue] }
    func color(_ zone:Zone) -> UInt32? { Self.color(swatch(zone)) }
    func finish(_ zone:Zone) -> Int? {
        let tint = swatch(zone)
        return tint == 0 ? nil : (tint-1)/Self.hues.count
    }
    func sparkles(_ zone:Zone) -> Bool { finish(zone) == 3 }
    static func color(_ swatch:Int) -> UInt32? {
        guard colors.contains(swatch) else { return nil }
        let color = hues[(swatch-1)%hues.count]
        let finish = (swatch-1)/hues.count
        func channel(_ n:UInt32) -> UInt32 {
            let value = (color >> n) & 255
            switch finish {
            case 1: return (value+255)/2
            case 2: return (value*3+((UInt32(0x37195f) >> n) & 255)*2)/5
            case 3: return min(255,value*5/4)
            default: return value
            }
        }
        return (channel(16)<<16) | (channel(8)<<8) | channel(0)
    }
    func owns(_ zone:Zone,_ swatch:Int) -> Bool {
        swatch == 0 || (Self.colors.contains(swatch) && owned.contains(zone.rawValue*100+swatch))
    }
    func price(_ change:Change) -> Int? {
        switch change {
        case .dye(let zone,let tint):
            if owns(zone,tint) { return 0 }
            guard Self.colors.contains(tint) else { return nil }
            return Self.finishes[(tint-1)/Self.hues.count]
        case .expand(let level):
            guard level == expansions+1, Self.slotCosts.indices.contains(expansions) else { return nil }
            return Self.slotCosts[expansions]
        }
    }
    /// The UI renders a copy while browsing. Only CollectionBook applies the
    /// transaction, after checking the quote against the current balance.
    func preview(_ change:Change) -> Self? {
        guard price(change) != nil else { return nil }
        var next = self
        switch change {
        case .dye(let zone,let tint):
            next.selected[zone.rawValue] = tint
            if tint != 0 { next.owned.insert(zone.rawValue*100+tint) }
        case .expand(let level): next.expansions = level
        }
        return next
    }
}

/// Numbered pieces live in one local save. A dropped or unextracted item stays in
/// the archive, so a recovered original can reclaim its number without reissuing it.
struct CollectionBook: Codable {
    private(set) var issued: [Int]
    private(set) var items: [Treasure]
    private(set) var equipped: Treasure
    private(set) var badge: Treasure?
    var battleItems:[Treasure] { items.filter { !$0.isProtected } }
    // A migration or a lost item can invalidate the old selection. Prefer
    // expendable duplicates at the lowest grade, and never change a valid pick.
    private static func fallback(in items:[Treasure]) -> Treasure {
        let gear = items.filter { !$0.isProtected && !$0.isMaterial }
        let stocks = Dictionary(grouping:gear,by:\.style)
        return gear.min { a,b in
            if a.rarity != b.rarity { return a.rarity < b.rarity }
            let na = stocks[a.style]?.count ?? 0,nb = stocks[b.style]?.count ?? 0
            if na != nb { return na > nb }
            if a.style == b.style { return a.serial > b.serial }
            return a.style < b.style
        } ?? .loan
    }
    var isBorrowing:Bool { equipped.uuid == Treasure.loan.uuid }
    var canDeploy:Bool {
        if isBorrowing { return items.allSatisfy(\.isProtected) }
        return !equipped.isProtected && items.contains { $0.uuid == equipped.uuid && $0 == equipped }
    }
    private var archive: [String:Treasure]
    private(set) var materials = 18
    private(set) var catalog:[Int:Treasure] = [:]
    private var recycled = Set<UUID>()
    // Each distinct design belongs to one district. Album credit survives loss
    // and recycling. Claiming a district award changes only this local book.
    private(set) var completedSets = Set<Int>()
    static func districtSet(_ d:Int) -> [Int] {
        Treasure.collectible.filter { !Treasure.commemorative($0) && Treasure.districts[$0] == d }
    }
    @discardableResult mutating func claimSet(_ d:Int) -> Bool {
        let designs = Self.districtSet(d)
        guard !designs.isEmpty,!completedSets.contains(d),designs.allSatisfy({ catalog[$0] != nil }) else { return false }
        completedSets.insert(d)
        addMaterials(10)
        return true
    }
    // Only unbanked local drops may give up their temporary slot. The issuance
    // counter stays monotonic even when a lower slot becomes available again.
    private var staged = Set<UUID>()
    private var released:[Int:Set<Int>] = [:]
    private var creditedFragment:UUID?
    // Every three designs form one furniture slot. The first of each is free.
    static let initialRoom = [0,3,6,9,12]
    private(set) var room = initialRoom
    private(set) var furniture = Set(initialRoom)
    private(set) var decor = RoomDecor()
    private(set) var shelf:[UUID?] = [nil,nil,nil]
    var beast = 0
    var haptics = true
    var sounds = true
    var sensitivity: Double = 1
    var rounds = 0

    init() {
        issued = Array(repeating:0, count:Treasure.names.count)
        issued[1] = 1
        issued[2] = 1
        items = [Treasure(style:1,serial:1),Treasure(style:2,serial:1)]
        equipped = items[0]
        archive = [:]
        catalog = Dictionary(uniqueKeysWithValues:items.map { ($0.style,$0) })
        shelf = [items[0].uuid,nil,items[1].uuid]
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        completedSets = (try c.decodeIfPresent(Set<Int>.self,forKey:.completedSets) ?? []).filter { (0..<7).contains($0) }
        let counts = try c.decode([Int].self,forKey:.issued)
        // Accept records lacking an identity only inside an old, local book.
        struct LegacyPiece: Decodable {
            let style, serial: Int
            var migrated: Treasure { Treasure(style:style,serial:serial,acquired:nil) }
        }
        let inventory: [Treasure], worn: Treasure
        if c.contains(.archive) {
            inventory = try c.decode([Treasure].self,forKey:.items)
            worn = try c.decode(Treasure.self,forKey:.equipped)
        } else {
            inventory = try c.decode([LegacyPiece].self,forKey:.items).map(\.migrated)
            worn = try c.decode(LegacyPiece.self,forKey:.equipped).migrated
        }
        let savedArchive = try c.decodeIfPresent([String:Treasure].self,forKey:.archive) ?? [:]
        let legacy = !c.contains(.materials)
        staged = try c.decodeIfPresent(Set<UUID>.self,forKey:.staged) ?? []
        materials = min(1_000_000_000,max(0,try c.decodeIfPresent(Int.self,forKey:.materials) ?? 18))
        creditedFragment = try c.decodeIfPresent(UUID.self,forKey:.creditedFragment)
        recycled = try c.decodeIfPresent(Set<UUID>.self,forKey:.recycled) ?? []
        let savedCatalog = try c.decodeIfPresent([Int:Treasure].self,forKey:.catalog) ?? [:]
        catalog = savedCatalog.filter { key,piece in
            key == piece.style && piece.isValid && piece.serial > 0 && !piece.isMaterial
        }
        furniture.formUnion((try c.decodeIfPresent(Set<Int>.self,forKey:.furniture) ?? []).filter { (0..<15).contains($0) })
        for (slot,i) in (try c.decodeIfPresent([Int].self,forKey:.room) ?? []).prefix(room.count).enumerated() {
            if furniture.contains(i), i/3 == slot { room[slot] = i }
        }
        let species = try c.decodeIfPresent(Int.self,forKey:.beast) ?? 0
        beast = (0..<6).contains(species) ? species : 0
        haptics = try c.decodeIfPresent(Bool.self,forKey:.haptics) ?? true
        sounds = try c.decodeIfPresent(Bool.self,forKey:.sounds) ?? true
        sensitivity = try c.decodeIfPresent(Double.self,forKey:.sensitivity) ?? 1
        rounds = try c.decodeIfPresent(Int.self,forKey:.rounds) ?? 0
        issued = Treasure.limits.indices.map { i in
            let limit = i == Treasure.materialStyle ? Int.max : Treasure.limits[i]
            return counts.indices.contains(i) ? min(limit,max(0,counts[i])) : 0
        }
        var ids = Set<UUID>(), slots = Set<String>()
        items = []
        archive = [:]
        for p in inventory where p.isValid && p.serial > 0 && !p.isMaterial && !recycled.contains(p.uuid) {
            guard !ids.contains(p.uuid), !slots.contains(p.slot) else { continue }
            ids.insert(p.uuid)
            slots.insert(p.slot)
            issued[p.style] = max(issued[p.style],p.serial)
            items.append(p)
            if catalog[p.style] == nil { catalog[p.style] = p }
        }
        for p in savedArchive.values where p.isValid && p.serial > 0 && !recycled.contains(p.uuid) {
            guard !ids.contains(p.uuid), !slots.contains(p.slot) else { continue }
            ids.insert(p.uuid)
            slots.insert(p.slot)
            issued[p.style] = max(issued[p.style],p.serial)
            if legacy && !p.isMaterial && catalog[p.style] == nil { catalog[p.style] = p }
            if legacy && p.style == Treasure.seasonStyle {
                // A pre-v3 owner may have lost the commemorative crown. Recover
                // its original identity once, without issuing a second edition.
                items.append(p)
            } else { archive[p.slot] = p }
        }
        let vacancies = try c.decodeIfPresent([Int:Set<Int>].self,forKey:.released) ?? [:]
        for (style,serials) in vacancies where Treasure.collectible.contains(style) && Treasure.rarity(style) <= 2 {
            let last = issued[style]
            released[style] = serials.filter { $0 > 0 && $0 <= last && !slots.contains("\(style)-\($0)") }
        }
        decor = (try? c.decode(RoomDecor.self,forKey:.decor)) ?? RoomDecor()
        shelf = Array(repeating:nil,count:decor.capacity)
        let savedShelf = try c.decodeIfPresent([UUID?].self,forKey:.shelf) ?? items.prefix(3).map { $0.uuid }
        for (i,id) in savedShelf.prefix(decor.capacity).enumerated() {
            if let id, items.contains(where:{ $0.uuid == id }), !shelf.contains(id) { shelf[i] = id }
        }
        // A v1 equipped value was encoded separately. Reuse the canonical migrated
        // inventory copy, never the independently decoded UUID.
        // Up to v3 a protected award could occupy the combat slot. Keep it
        // visible while selecting low-grade gear, or a loan if needed.
        let oldBadge = try c.decodeIfPresent(Treasure.self,forKey:.badge) ?? (worn.isBadge ? worn : nil)
        badge = items.first { $0.isBadge && $0.uuid == oldBadge?.uuid }
        equipped = items.first(where:{ !$0.isProtected && $0 == worn }) ??
                   Self.fallback(in:items)
    }

    var available: [Int] {
        var result = Treasure.collectible.filter { !Treasure.commemorative($0) && remaining($0) > 0 }
        if !result.contains(where:{ Treasure.rarity($0) == 0 }) { result.append(Treasure.materialStyle) }
        return result
    }
    func draw() -> Int? { draw(district:-1,bonus:0) }

    func draw(district: Int, bonus: Double) -> Int? {
        var rng = SystemRandomNumberGenerator()
        return draw(district:district,bonus:bonus,using:&rng)
    }

    func draw<R: RandomNumberGenerator>(district: Int, bonus: Double, using rng: inout R) -> Int? {
        // Draw the grade first to preserve the displayed odds regardless of how
        // many designs are in a grade. A district boosts matching designs 3×.
        let options = available.filter { $0 != Treasure.sakuraStyle || district == 5 }
        guard !options.isEmpty else { return nil }
        let grades = Set(options.map(Treasure.rarity))
        let base = [550,280,120,40,9,1]
        let boosted = [180,280,320,160,50,10]
        let jackpot = [0,0,0,650,300,50]
        let t = min(1,max(0,bonus))*2
        let left = t < 1 ? base : boosted
        let right = t < 1 ? boosted : jackpot
        let factor = t < 1 ? t : t-1
        let weights: [Double] = base.indices.map { i in
            grades.contains(i) ? Double(left[i])+Double(right[i]-left[i])*factor : 0
        }
        let sum = weights.reduce(0,+)
        var grade = grades.max()!
        if sum > 0 {
            var roll = Double.random(in:0..<sum,using:&rng)
            for i in weights.indices {
                roll -= weights[i]
                if roll < 0 { grade = i; break }
            }
        }
        let pool = options.filter { Treasure.rarity($0) == grade }
        return pool.flatMap { i in
            Array(repeating:i,count:Treasure.districts[i] == district ? 3 : 1)
        }.randomElement(using:&rng)
    }

    mutating func equip(_ item: Treasure) {
        guard let owned = items.first(where:{ $0.uuid == item.uuid && $0 == item }) else { return }
        if owned.isBadge { badge = badge?.uuid == owned.uuid ? nil : owned }
        else { equipped = owned }
    }
    func remaining(_ style:Int) -> Int {
        guard Treasure.collectible.contains(style) else { return 0 }
        return Treasure.limits[style] - issued[style] + (released[style]?.count ?? 0)
    }
    private mutating func nextSerial(_ style:Int) -> Int {
        if let vacancy = released[style]?.min() {
            released[style]?.remove(vacancy)
            return vacancy
        }
        issued[style] += 1
        return issued[style]
    }
    mutating func reserve(_ style: Int) -> Treasure? {
        guard issued.indices.contains(style), issued[style] < Int.max,
              style == Treasure.materialStyle || remaining(style) > 0 else { return nil }
        let piece = Treasure(style:style,serial:nextSerial(style))
        staged.insert(piece.uuid)
        archive[piece.slot] = piece
        return piece
    }
    mutating func mint(_ style: Int) -> Treasure? {
        guard let piece = reserve(style) else { return nil }
        staged.remove(piece.uuid)
        restore(piece)
        return piece
    }
    mutating func releaseUnbanked(_ finds:[Treasure]) {
        for piece in finds where staged.remove(piece.uuid) != nil {
            if creditedFragment == piece.uuid { creditedFragment = nil }
            if let kept = items.first(where:{ $0.uuid == piece.uuid }) {
                catalog[kept.style] = kept
                continue
            }
            guard let pending = archive[piece.slot],pending.uuid == piece.uuid,
                  pending.previousOwners.isEmpty,pending.battles == 0,
                  pending.rarity <= 2,!pending.isProtected,!recycled.contains(pending.uuid) else { continue }
            archive.removeValue(forKey:piece.slot)
            if !pending.isMaterial { released[pending.style,default:[]].insert(pending.serial) }
        }
    }
    mutating func drop(_ piece: Treasure) {
        guard !piece.isProtected else { return }
        // The safe slot can be upgraded during the round. Undo its fragment
        // credit until extraction, exactly as for a temporarily banked hat.
        if piece.isMaterial {
            guard creditedFragment == piece.uuid,materials >= Treasure.fragmentValue else { return }
            materials -= Treasure.fragmentValue
            creditedFragment = nil
            archive[piece.slot] = piece
            return
        }
        guard let i = items.firstIndex(where:{ $0.uuid == piece.uuid && $0 == piece }) else { return }
        let saved = items.remove(at:i)
        unpin(saved)
        if !staged.contains(saved.uuid) { catalog[saved.style] = saved }
        archive[saved.slot] = saved
        if equipped == saved { equipped = Self.fallback(in:items) }
    }
    mutating func restore(_ piece: Treasure) {
        guard piece.isValid,piece.serial > 0,let original = archive[piece.slot],
              original.uuid == piece.uuid else { return }
        archive.removeValue(forKey:piece.slot)
        if original.isMaterial {
            addMaterials(Treasure.fragmentValue)
            creditedFragment = original.uuid
            return
        }
        if !staged.contains(original.uuid) { catalog[original.style] = original }
        items.insert(original,at:0)
        if isBorrowing && !original.isProtected { equipped = original }
    }
    mutating func recordHits(_ n: Int, for piece: Treasure) {
        guard !piece.isProtected, !piece.isMaterial, n >= 0 else { return }
        if let i = items.firstIndex(where:{ $0.uuid == piece.uuid }) {
            items[i] = items[i].afterBattle(n)
            catalog[piece.style] = items[i]
            if equipped == items[i] { equipped = items[i] }
        } else if archive[piece.slot]?.uuid == piece.uuid {
            archive[piece.slot] = archive[piece.slot]?.afterBattle(n)
            if catalog[piece.style]?.uuid == piece.uuid { catalog[piece.style] = archive[piece.slot] }
        }
    }

    func canImport(_ piece: Treasure) -> Bool {
        guard piece.isValid, !piece.isProtected, !piece.isMaterial, !recycled.contains(piece.uuid), !items.contains(where:{ $0.uuid == piece.uuid }) else { return false }
        if let original = archive.values.first(where:{ $0.uuid == piece.uuid }) {
            return original.style == piece.style
        }
        return remaining(piece.style) > 0
    }

    @discardableResult mutating func importPrize(_ piece: Treasure) -> Treasure? {
        guard canImport(piece) else { return nil }
        var local = piece
        if let saved = archive.values.first(where:{ $0.uuid == piece.uuid }) {
            local.serial = saved.serial
            local.battles = max(local.battles,saved.battles)
            local.hits = max(local.hits,saved.hits)
        } else {
            local.serial = nextSerial(piece.style)
        }
        local.previousOwners = Array((piece.previousOwners + [piece.holder]).suffix(16))
        local.holder = Treasure.alias()
        archive[local.slot] = local
        restore(local)
        return local
    }

    @discardableResult mutating func awardMilestone() -> Treasure? { mint(Treasure.milestoneStyle) }

    mutating func addMaterials(_ amount:Int) {
        materials = min(1_000_000_000,materials + min(1_000_000_000,max(0,amount)))
    }
    var recyclable:[Treasure] {
        // One pass over the stock list for the whole workshop filter. The
        // confirmation rechecks the live count before retiring a serial.
        var counts:[Int:Int] = [:]
        for item in items { counts[item.style,default:0] += 1 }
        return items.filter { !$0.isProtected && $0.uuid != equipped.uuid && counts[$0.style,default:0] > 1 }
    }
    func canRecycle(_ p:Treasure) -> Bool {
        recyclable.contains { $0.uuid == p.uuid && $0 == p }
    }
    @discardableResult mutating func recycle(_ p:Treasure) -> Bool {
        guard canRecycle(p) else { return false }
        items.removeAll { $0.uuid == p.uuid }
        unpin(p)
        recycled.insert(p.uuid)
        addMaterials(p.recycleValue)
        return true
    }
    private mutating func unpin(_ item:Treasure) {
        if let i = shelf.firstIndex(of:item.uuid) { shelf[i] = nil }
    }
    mutating func exhibit(_ piece:Treasure?,at slot:Int) {
        guard shelf.indices.contains(slot) else { return }
        if let piece {
            guard items.contains(where:{ $0.uuid == piece.uuid }) else { return }
            unpin(piece)
        }
        shelf[slot] = piece?.uuid
    }
    func furnishingPrice(_ id:Int) -> Int {
        guard (0..<15).contains(id),!furniture.contains(id) else { return 0 }
        return [0,8,16][id%3] + (id/3)*2
    }
    @discardableResult mutating func furnish(_ id:Int) -> Bool {
        guard (0..<15).contains(id) else { return false }
        let cost = furnishingPrice(id)
        guard materials >= cost else { return false }
        materials -= cost
        furniture.insert(id)
        room[id/3] = id
        return true
    }
    @discardableResult mutating func customize(_ change:RoomDecor.Change) -> Bool {
        guard let price = decor.price(change), materials >= price,
              let updated = decor.preview(change) else { return false }
        materials -= price
        shelf += Array(repeating:nil,count:updated.capacity-shelf.count)
        decor = updated
        return true
    }

    /// Called once per process, never while the player is still in a run.
    /// The insured item has already been banked, so only pending loot is released.
    static func resumeFromCamp(defaults: UserDefaults = .standard) -> Self {
        var book = load(defaults:defaults)
        guard !book.staged.isEmpty else { return book }
        let pending = Array(book.archive.values) + book.items
        book.releaseUnbanked(pending)
        book.staged.removeAll()
        book.creditedFragment = nil
        book.save(defaults:defaults)
        return book
    }
    static func load(defaults: UserDefaults = .standard) -> Self {
        let decoder = JSONDecoder()
        if let data = defaults.data(forKey:"book.v4"),
           let book = try? decoder.decode(Self.self,from:data) { return book }
        // Keep all legacy keys for rollback and migrate only once.
        let old = ["book.v3","book.v2","book.v1"].lazy.compactMap { key in
            defaults.data(forKey:key).flatMap { try? decoder.decode(Self.self,from:$0) }
        }.first
        let book = old ?? Self()
        book.save(defaults:defaults)
        return book
    }
    func save(defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data,forKey:"book.v4") }
    }
}
