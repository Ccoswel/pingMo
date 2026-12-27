// swiftc -O PingMo/Treasures.swift Tests/AtelierCheck.swift -o /tmp/AtelierCheck && /tmp/AtelierCheck
import Foundation

@main
enum AtelierCheck {
    private struct Seed: RandomNumberGenerator {
        var state: UInt64 = 0x220388
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    static func main() throws {
        try returnToCamp()
        try migration()
        try v3Migration()
        try transfer()
        try apartment()
        try remodeling()
        try sanitization()
        try settlement()
        try validation()
        distributions()
        print("Atelier checks passed")
    }

    static func returnToCamp() throws {
        let key = "pingmo.camp.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName:key)!
        defer { defaults.removePersistentDomain(forName:key) }
        var book = CollectionBook()
        let protected = book.reserve(3)!
        book.restore(protected)
        let loose = book.reserve(6)!
        book.save(defaults:defaults)
        var camp = CollectionBook.resumeFromCamp(defaults:defaults)
        precondition(camp.items.contains(where:{$0.uuid == protected.uuid}))
        precondition(camp.catalog[3]?.uuid == protected.uuid && camp.catalog[6] == nil)
        let next = camp.reserve(6)!
        precondition(next.serial == loose.serial && next.uuid != loose.uuid)
        camp.releaseUnbanked([next])
        let all = (0...6).flatMap(CollectionBook.districtSet)
        precondition(Set(all).count == 24 && all.count == 24)
        let initial = camp.materials
        for district in 0...6 {
            precondition(!camp.claimSet(district))
            for style in CollectionBook.districtSet(district) where camp.catalog[style] == nil { _ = camp.mint(style) }
            precondition(camp.claimSet(district))
            precondition(!camp.claimSet(district))
        }
        camp.save(defaults:defaults)
        var recovered = CollectionBook.resumeFromCamp(defaults:defaults)
        precondition(recovered.completedSets.count == 7 && recovered.materials == initial+70 && !recovered.claimSet(4))
    }

    static func migration() throws {
        let suite = "pingmo.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        let old = Data("""
        {"issued":[10,4,2,0,0,0,2,0],"items":[{"style":0,"serial":5},{"style":1,"serial":2}],
         "equipped":{"style":1,"serial":2},"haptics":false,"sounds":false,"sensitivity":0.75,"rounds":49}
        """.utf8)
        defaults.set(old,forKey:"book.v1")
        var book = CollectionBook.load(defaults:defaults)
        precondition(!book.haptics && !book.sounds && book.sensitivity == 0.75 && book.rounds == 49)
        precondition(book.items.count == 2 && book.items[0].style == 0 && book.items[0].serial == 5)
        precondition(book.equipped.uuid == book.items[1].uuid && book.equipped.acquired == nil)
        precondition(book.beast == 0 && book.issued.count == Treasure.names.count)
        precondition(book.issued[6] == 2 && book.reserve(0) == nil)
        precondition(defaults.data(forKey:"book.v1") == old && defaults.data(forKey:"book.v4") != nil)
        let reread = CollectionBook.load(defaults:defaults)
        precondition(reread.items.map(\.uuid) == book.items.map(\.uuid))
        precondition(reread.equipped.uuid == book.equipped.uuid)
        book.beast = 5
        let reservation = book.reserve(6)!
        precondition(reservation.serial == 3 && book.items.count == 2)
        book.save(defaults:defaults)
        var restored = CollectionBook.load(defaults:defaults)
        precondition(restored.beast == 5)
        restored.restore(reservation)
        restored.restore(reservation)
        precondition(restored.items.count == 3 && restored.items[0].uuid == reservation.uuid)
        precondition(restored.items[0].acquired == reservation.acquired)
        precondition(restored.reserve(6)?.serial == 4)
        let empty = Data("""
        {"issued":[2,4,2,0,0,0,2,0],"items":[],"equipped":{"style":1,"serial":0}}
        """.utf8)
        var loaner = try JSONDecoder().decode(CollectionBook.self,from:empty)
        precondition(loaner.items.isEmpty && loaner.equipped.uuid == Treasure.loan.uuid)
        precondition(loaner.mint(1)?.serial == 5 && loaner.equipped.serial == 5)
    }

    static func v3Migration() throws {
        let suite = "pingmo.v3.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        var old = CollectionBook()
        let stake = old.equipped
        old.recordHits(32,for:stake)
        old.beast = 5
        old.haptics = false
        old.sensitivity = 1.4
        old.rounds = 400
        let pending = old.reserve(10)!
        let spare = old.mint(1)!
        precondition(old.recycle(spare))
        for i in CollectionBook.districtSet(5) where old.catalog[i] == nil { _ = old.mint(i) }
        precondition(old.claimSet(5))
        precondition(old.furnish(4))
        let medal = old.awardMilestone()!
        old.exhibit(medal,at:1)
        var saved = try JSONSerialization.jsonObject(with:JSONEncoder().encode(old)) as! [String:Any]
        saved.removeValue(forKey:"decor")
        saved.removeValue(forKey:"badge")
        saved["equipped"] = try JSONSerialization.jsonObject(with:JSONEncoder().encode(medal))
        let raw = try JSONSerialization.data(withJSONObject:saved)
        defaults.set(raw,forKey:"book.v3")
        var book = CollectionBook.load(defaults:defaults)
        precondition(defaults.data(forKey:"book.v3") == raw && defaults.data(forKey:"book.v4") != nil)
        precondition(book.badge?.uuid == medal.uuid && book.equipped.uuid == stake.uuid)
        precondition(book.canDeploy && !book.isBorrowing && book.decor == RoomDecor())
        precondition(book.issued == old.issued && book.items.map(\.uuid) == old.items.map(\.uuid))
        precondition(book.items.first { $0.uuid == stake.uuid }?.hits == 32 && book.rounds == 400 && book.beast == 5)
        precondition(book.catalog[stake.style]?.uuid == spare.uuid)
        precondition(book.sensitivity == 1.4 && !book.haptics && book.materials == old.materials)
        precondition(book.room == old.room && book.furniture == old.furniture && book.shelf == old.shelf)
        precondition(!book.canImport(spare) && book.completedSets == [5])
        book.equip(medal)
        book.equip(stake)
        book.restore(pending)
        book.save(defaults:defaults)
        let next = CollectionBook.resumeFromCamp(defaults:defaults)
        precondition(next.badge == nil && next.equipped.uuid == stake.uuid && next.catalog[10]?.uuid == pending.uuid)
        precondition(defaults.data(forKey:"book.v3") == raw)
        saved["items"] = [saved["equipped"]!]
        let medalsOnly = try JSONDecoder().decode(CollectionBook.self,from:JSONSerialization.data(withJSONObject:saved))
        precondition(medalsOnly.badge?.uuid == medal.uuid && medalsOnly.equipped == .loan && medalsOnly.canDeploy)
        saved["equipped"] = try JSONSerialization.jsonObject(with:JSONEncoder().encode(Treasure.loan))
        saved["items"] = try JSONSerialization.jsonObject(with:JSONEncoder().encode(old.items))
        let denied = try JSONDecoder().decode(CollectionBook.self,from:JSONSerialization.data(withJSONObject:saved))
        precondition(!denied.isBorrowing && !denied.equipped.isProtected && denied.canDeploy)
    }

    static func remodeling() throws {
        var book = CollectionBook()
        let tint = RoomDecor.Change.dye(.lights,1)
        let budget = book.materials
        let preview = book.decor.preview(tint)!
        precondition(preview.color(.lights) == RoomDecor.hues[0] && book.decor.color(.lights) == nil)
        precondition(!book.customize(.expand(1)) && !book.customize(.dye(.rug,48)))
        precondition(book.materials == budget && book.shelf.count == 3 && book.decor == RoomDecor())
        precondition(book.customize(tint) && book.materials == budget-10)
        precondition(book.customize(.dye(.lights,0)) && book.customize(tint) && book.materials == budget-10)
        precondition(book.decor.price(.dye(.rug,1)) == 10)
        book.addMaterials(10000)
        let start = book.materials
        precondition(!book.customize(.expand(2)) && !book.customize(.expand(-1)))
        precondition(!book.customize(.dye(.lights,Int.max)) && !book.customize(.dye(.lights,-1)))
        precondition(book.decor.preview(.expand(1))?.capacity == 4 && book.shelf.count == 3)
        precondition(book.customize(.expand(1)) && !book.customize(.expand(1)))
        let extra = book.mint(1)!
        book.exhibit(extra,at:3)
        precondition(book.customize(.expand(2)) && !book.customize(.expand(3)))
        precondition(book.shelf[3] == extra.uuid && book.materials == start-RoomDecor.slotCosts.reduce(0,+))
        let badge = book.awardMilestone()!
        book.exhibit(badge,at:4)
        let price = RoomDecor.finishes.reduce(0,+)*RoomDecor.hues.count*RoomDecor.Zone.allCases.count
        for zone in RoomDecor.Zone.allCases {
            for i in 1...48 {
                precondition(book.customize(.dye(zone,i)) && book.decor.color(zone) != nil)
                precondition(book.decor.owns(zone,i) && book.decor.sparkles(zone) == (i > 36))
            }
        }
        precondition(book.materials == budget+10000-price-RoomDecor.slotCosts.reduce(0,+))
        var copy = try JSONDecoder().decode(CollectionBook.self,from:JSONEncoder().encode(book))
        precondition(copy.decor == book.decor && copy.shelf == book.shelf && copy.shelf.count == 5)
        precondition(copy.shelf[4] == badge.uuid && copy.recycle(extra) && copy.shelf[3] == nil)
        precondition(copy.customize(tint) && copy.materials == book.materials+extra.recycleValue)
    }

    static func sanitization() throws {
        let original = CollectionBook()
        var invoice = try JSONSerialization.jsonObject(with:JSONEncoder().encode(original)) as! [String:Any]
        invoice["shelf"] = [original.items[0].id,original.items[0].id,UUID().uuidString,original.items[1].id]
        invoice["decor"] = ["expansions":8,"owned":[-1,1,195,405],"selected":[1,1,2,48,0]]
        let bytes = try JSONSerialization.data(withJSONObject:invoice)
        let book = try JSONDecoder().decode(CollectionBook.self,from:bytes)
        precondition(book.shelf == [original.items[0].uuid,nil,nil])
        precondition(book.decor.expansions == 0 && book.decor.owns(.lights,1))
        precondition(book.decor.swatch(.lights) == 1 && book.decor.swatch(.sofa) == 0)
        precondition(!book.decor.owns(.sky,1) && book.decor.swatch(.sky) == 0)
        precondition(book.decor.swatch(.rug) == 0 && book.decor.finish(.rug) == nil)
        precondition(book.items.map(\.uuid) == original.items.map(\.uuid))
        var badDecor = invoice
        badDecor["decor"] = "malformed"
        let recovered = try JSONDecoder().decode(CollectionBook.self,from:JSONSerialization.data(withJSONObject:badDecor))
        precondition(recovered.decor == RoomDecor() && recovered.items.map(\.uuid) == original.items.map(\.uuid))

        // Lower grade takes priority, then duplicates before the last copy.
        var bag = CollectionBook()
        let first = bag.equipped
        let commonDuplicate = bag.mint(2)!
        let legend = bag.mint(20)!
        let uncommon = bag.mint(3)!
        bag.equip(uncommon)
        bag.drop(uncommon)
        precondition(bag.equipped.uuid == commonDuplicate.uuid)
        bag.drop(commonDuplicate)
        precondition(bag.equipped.uuid == first.uuid)
        bag.equip(legend)
        let checked = try JSONDecoder().decode(CollectionBook.self,from:JSONEncoder().encode(bag))
        precondition(checked.equipped.uuid == legend.uuid)
    }

    static func transfer() throws {
        var original = CollectionBook(), friend = CollectionBook()
        let initial = original.equipped
        original.recordHits(77,for:initial)
        let prize = original.equipped
        precondition(prize.uuid == initial.uuid && prize.wear > initial.wear)
        precondition(prize.hits == 77 && prize.battles == 1)
        original.drop(prize)
        let foreign = friend.importPrize(prize)!
        precondition(foreign.uuid == initial.uuid && foreign.id == initial.id)
        precondition(foreign.serial == 2 && foreign.previousOwners.count == 1)
        precondition(foreign.pattern == initial.pattern && foreign.acquired == initial.acquired)
        precondition(!friend.canImport(prize) && friend.importPrize(prize) == nil)
        friend.recordHits(13,for:foreign)
        let latest = friend.items[0]
        precondition(latest.hits == 90 && latest.battles == 2)
        friend.drop(latest)
        let copy = try JSONDecoder().decode(CollectionBook.self,from:JSONEncoder().encode(original))
        original = copy
        let home = original.importPrize(latest)!
        precondition(home == initial && home.uuid == initial.uuid && home.previousOwners.count == 2)
        precondition(home.hits == 90 && original.issued[1] == 1)
        let unique = original.mint(Treasure.seasonStyle)!
        let second = friend.mint(Treasure.seasonStyle)!
        precondition(!friend.canImport(unique) && friend.importPrize(unique) == nil)
        friend.drop(second)
        precondition(friend.importPrize(unique) == nil && friend.importPrize(second) == nil)
        precondition(friend.items.contains(second))
        let medal = friend.awardMilestone()!
        friend.drop(medal)
        precondition(medal.isProtected && friend.items.contains(medal) && friend.awardMilestone() == nil)
        precondition(!original.canImport(medal))
    }

    static func apartment() throws {
        let suite = "pingmo.v2.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        var v2 = CollectionBook()
        let star = v2.reserve(Treasure.seasonStyle)!
        let rare = v2.mint(20)!
        v2.equip(rare)
        v2.beast = 4
        v2.haptics = false
        v2.rounds = 14
        var data = try JSONSerialization.jsonObject(with:JSONEncoder().encode(v2)) as! [String:Any]
        let legacyKeys = ["beast","haptics","sounds","sensitivity","rounds","issued","items","equipped","archive"]
        data = data.filter { legacyKeys.contains($0.key) }
        data["issued"] = Array(v2.issued.prefix(25))
        let legacy = try JSONSerialization.data(withJSONObject:data)
        defaults.set(legacy,forKey:"book.v2")
        var book = CollectionBook.load(defaults:defaults)
        precondition(defaults.data(forKey:"book.v2") == legacy)
        precondition(book.items.contains(where:{ $0.uuid == star.uuid }) && book.issued[23] == 1)
        precondition(book.beast == 4 && book.equipped.uuid == rare.uuid && book.rounds == 14 && !book.haptics)
        precondition(book.materials == 18 && book.room == CollectionBook.initialRoom)
        let extra = book.mint(1)!
        book.exhibit(extra,at:2)
        precondition(book.shelf[2] == extra.uuid)
        precondition(!book.canRecycle(rare) && book.canRecycle(extra))
        let before = book.materials
        precondition(book.recycle(extra) && !book.recycle(extra))
        precondition(book.materials == before + extra.recycleValue && book.shelf[2] == nil)
        precondition(!book.canImport(extra))
        book.restore(extra)
        precondition(!book.items.contains(extra))
        let count = book.materials
        precondition(book.furnish(1) && book.materials == count-8)
        precondition(book.furnish(0) && book.furnish(1) && book.materials == count-8)
        precondition(!book.furnish(-1) && !book.furnish(15) && !book.furnish(14))
        book.drop(rare)
        precondition(book.catalog[20]?.uuid == rare.uuid)
        let pending = book.reserve(Treasure.materialStyle)!
        book.restore(pending)
        book.restore(pending)
        precondition(book.materials == count-8+3 && !book.items.contains(pending))
        book.drop(pending)
        precondition(book.materials == count-8)
        book.save(defaults:defaults)
        var cold = CollectionBook.load(defaults:defaults)
        cold.restore(pending)
        precondition(cold.materials == count-8+3 && cold.room[0] == 1)
        precondition(!cold.canImport(extra) && cold.catalog[20]?.uuid == rare.uuid)
        cold.restore(rare)
        precondition(cold.items.first?.uuid == rare.uuid)
    }

    static func validation() throws {
        var book = CollectionBook()
        for piece in [Treasure(style:-1,serial:1),Treasure(style:Int.max,serial:1),
                      Treasure(style:1,serial:Int.max),Treasure(style:0,serial:0),.loan] {
            precondition(!book.canImport(piece) && book.importPrize(piece) == nil)
            _ = piece.name
            _ = piece.number
            _ = piece.rarity
        }
        let valid = Treasure(style:3,serial:2)
        var object = try JSONSerialization.jsonObject(with:JSONEncoder().encode(valid)) as! [String:Any]
        for owners in [["arbitrary text"],["ABCDEFABCD"],Array(repeating:"123ABC",count:17)] {
            object["previousOwners"] = owners
            let packet = try JSONSerialization.data(withJSONObject:object)
            let record = try JSONDecoder().decode(Treasure.self,from:packet)
            precondition(!record.isValid && !book.canImport(record))
        }
        object["previousOwners"] = [String]()
        object.removeValue(forKey:"uuid")
        let packet = try JSONSerialization.data(withJSONObject:object)
        precondition((try? JSONDecoder().decode(Treasure.self,from:packet)) == nil)
    }

    static func settlement() throws {
        var book = CollectionBook()
        let held = book.reserve(6)!
        let spent = book.reserve(6)!
        let lostRare = book.reserve(20)!
        let loose = book.reserve(Treasure.materialStyle)!
        let foreign = book.importPrize(Treasure(style:6,serial:23))!
        book.drop(foreign)
        // A common was insured but a rare later replaced it. Only the second
        // common was extracted. Neither the exchange nor unique history changes.
        book.restore(held)
        book.drop(held)
        book.restore(spent)
        let n = book.materials
        book.releaseUnbanked([held,spent,lostRare,loose,foreign])
        precondition(book.catalog[6]?.uuid == spent.uuid)
        precondition(book.remaining(6) == Treasure.limits[6]-2)
        precondition(book.remaining(20) == Treasure.limits[20]-1)
        precondition(book.materials == n)
        let bytes = try JSONEncoder().encode(book)
        var saved = try JSONDecoder().decode(CollectionBook.self,from:bytes)
        let new = saved.reserve(6)!
        precondition(new.serial == held.serial && new.uuid != held.uuid)
        saved.restore(held)
        precondition(!saved.items.contains(new))
        saved.restore(new)
        saved.releaseUnbanked([new])
        precondition(saved.items.contains(new))
        saved.restore(foreign)
        precondition(saved.items.contains(where:{ $0.uuid == foreign.uuid }))
        saved.restore(loose)
        precondition(saved.materials == n)
        precondition(!saved.canImport(loose) && !saved.canImport(.loan))
        let credit = saved.reserve(Treasure.materialStyle)!
        saved.restore(credit)
        saved.releaseUnbanked([credit])
        saved.drop(credit)
        precondition(saved.materials == n+Treasure.fragmentValue)
        precondition(!saved.items.contains(where:\.isMaterial))
    }

    static func distributions() {
        var book = CollectionBook(), rng = Seed()
        precondition(Treasure.names.count == Treasure.limits.count && Treasure.names.count == Treasure.districts.count)
        precondition(Set(Treasure.names).count == Treasure.names.count)
        precondition(!book.available.contains(Treasure.seasonStyle))
        var counts = [Int](repeating:0,count:6)
        let total = 100_000
        for _ in 0..<total {
            let index = book.draw(district:0,bonus:0,using:&rng)!
            precondition(index != Treasure.seasonStyle && index != Treasure.sakuraStyle)
            counts[Treasure.rarity(index)] += 1
        }
        let rates = [0.55,0.28,0.12,0.04,0.009,0.001]
        for (i,p) in rates.enumerated() {
            let n = Double(total)
            precondition(abs(Double(counts[i])-n*p) < 6*sqrt(n*p*(1-p)))
        }
        var sakura = 0
        for _ in 0..<1000 {
            let item = book.draw(district:5,bonus:1,using:&rng)!
            precondition(Treasure.rarity(item) >= 3 && item != Treasure.seasonStyle)
            if item == Treasure.sakuraStyle { sakura += 1 }
        }
        precondition(sakura > 100)
        for i in Treasure.names.indices where i != Treasure.sakuraStyle && i != 1 && i != Treasure.materialStyle {
            while book.reserve(i) != nil {}
        }
        precondition(book.draw(district:3,bonus:1,using:&rng) == 1)
        while book.reserve(1) != nil {}
        precondition(book.draw() == Treasure.materialStyle && book.draw(district:5,bonus:1,using:&rng) == Treasure.sakuraStyle)
        while book.reserve(Treasure.sakuraStyle) != nil {}
        precondition(book.available == [Treasure.materialStyle] && book.draw() == Treasure.materialStyle)
        print("Rarity results out of \(total):",counts)
    }
}
