// swiftc PingMo/Treasures.swift Tests/TreasureCheck.swift -o /tmp/TreasureCheck && /tmp/TreasureCheck
import Foundation

@main
enum TreasureCheck {
    static func main() throws {
        checkSupply()
        try checkInventory()
        try checkLoadout()
        try checkRecycling()
        print("Treasure checks passed")
    }

    static func checkSupply() {
        var book = CollectionBook()
        var issuedIDs = Set(book.items.map(\.id))
        precondition(issuedIDs.count == book.items.count)
        precondition(book.mint(-1) == nil && book.mint(Treasure.limits.count) == nil)

        for (style, limit) in Treasure.limits.enumerated() where style != Treasure.materialStyle {
            for serial in (book.issued[style] + 1)...limit {
                let piece = book.mint(style)!
                precondition(piece == Treasure(style: style, serial: serial))
                precondition(issuedIDs.insert(piece.id).inserted)
                book.restore(piece)
                precondition(book.items.count == issuedIDs.count)
            }
            precondition(!book.available.contains(style) && book.mint(style) == nil)
            let last = book.items.first { $0.style == style && $0.serial == limit }!
            book.drop(last)
            precondition(book.items.contains(last) == last.isProtected)
            precondition(book.mint(style) == nil)
            book.restore(Treasure(style:style,serial:limit))
            precondition(book.items.contains(last) == last.isProtected)
            book.restore(last)
            precondition(book.items.contains(last))
        }
        precondition(book.issued == Treasure.limits && book.draw() == Treasure.materialStyle)
        precondition(book.items.count == Treasure.limits.reduce(0, +))
        precondition(Set(book.items.map(\.id)) == issuedIDs)
    }

    static func checkLoadout() throws {
        var book = CollectionBook()
        let original = book.equipped
        let badge = book.awardMilestone()!
        let crown = book.mint(Treasure.seasonStyle)!
        precondition(book.badge == nil && book.battleItems.count == 2)
        book.equip(badge)
        book.equip(.loan)
        precondition(book.equipped == original && book.badge?.uuid == badge.uuid)
        let fake = Treasure(style:original.style,serial:original.serial)
        book.drop(fake)
        precondition(!book.isBorrowing && book.equipped == original)
        book.equip(crown)
        book.drop(crown)
        book.recordHits(50,for:crown)
        precondition(book.badge?.uuid == crown.uuid && book.badge?.hits == 0 && book.canDeploy)
        book.drop(original)
        precondition(!book.equipped.isProtected && book.battleItems.count == 1 && book.canDeploy)
        book.drop(book.equipped)
        precondition(book.items.count == 2 && book.isBorrowing && book.canDeploy)
        book.equip(crown)
        precondition(book.badge == nil && book.equipped == .loan)
        var saved = try JSONDecoder().decode(CollectionBook.self,from:JSONEncoder().encode(book))
        precondition(saved.badge == nil && saved.isBorrowing && saved.canDeploy)
        saved.equip(badge)
        saved.restore(original)
        saved.equip(.loan)
        precondition(saved.equipped.uuid == original.uuid && !saved.isBorrowing && saved.canDeploy)
        saved.drop(original)
        let foreign = Treasure(style:10,serial:1)
        precondition(saved.importPrize(foreign) != nil && saved.equipped.uuid == foreign.uuid)
        precondition(saved.badge?.uuid == badge.uuid && saved.canDeploy)
        var empty = CollectionBook()
        for item in empty.battleItems { empty.drop(item) }
        let unlocked = empty.awardMilestone()!
        empty.equip(unlocked)
        precondition(empty.isBorrowing && empty.canDeploy && empty.badge == unlocked)
    }

    static func checkRecycling() throws {
        var book = CollectionBook()
        let original = book.equipped
        let badge = book.awardMilestone()!
        book.equip(badge)
        precondition(book.recyclable.isEmpty)
        let duplicate = book.mint(original.style)!
        let spare = book.mint(2)!
        precondition(Set(book.recyclable.map(\.uuid)) == [duplicate.uuid,spare.uuid,book.items.first { $0.style == 2 && $0.serial == 1 }!.uuid])
        book.exhibit(duplicate,at:1)
        let budget = book.materials
        precondition(!book.recycle(.loan) && !book.recycle(badge))
        let falseSerial = Treasure(style:duplicate.style,serial:duplicate.serial)
        precondition(!book.recycle(falseSerial))
        book.equip(duplicate)
        precondition(!book.recycle(duplicate) && book.shelf[1] == duplicate.uuid)
        precondition(book.recycle(original) && !book.recycle(original))
        precondition(book.recycle(spare) && book.recyclable.isEmpty)
        precondition(book.materials == budget+spare.recycleValue+original.recycleValue)
        precondition(!book.canImport(original) && !book.canImport(spare))
        let restored = try JSONDecoder().decode(CollectionBook.self,from:JSONEncoder().encode(book))
        precondition(restored.recyclable.isEmpty && restored.shelf[1] == duplicate.uuid)
        precondition(restored.equipped.uuid == duplicate.uuid && restored.badge?.uuid == badge.uuid)
    }

    static func checkInventory() throws {
        var book = CollectionBook()
        let first = book.equipped
        let second = book.items.first { $0 != first }!
        let unknown = Treasure(style: first.style, serial: book.issued[first.style] + 1)
        book.restore(unknown)
        book.equip(unknown)
        precondition(book.items.count == 2 && book.equipped == first)
        book.equip(second)
        book.drop(first)
        precondition(book.equipped == second)
        book.restore(first)
        precondition(book.equipped == second)
        book.drop(second)
        book.equip(second)
        precondition(book.equipped == first)
        book.drop(first)
        book.restore(.loan)
        precondition(book.items.isEmpty && book.equipped == .loan)
        book.restore(second)
        precondition(book.items == [second] && book.equipped == second)
        book.haptics = false
        book.sounds = false
        book.sensitivity = 1.25
        book.rounds = 4

        let data = try JSONEncoder().encode(book)
        var copy = try JSONDecoder().decode(CollectionBook.self, from: data)
        precondition(copy.issued == book.issued && copy.items == book.items && copy.equipped == second)
        precondition(!copy.haptics && !copy.sounds && copy.sensitivity == 1.25 && copy.rounds == 4)
        copy.drop(second)
        let new = copy.mint(first.style)!
        precondition(new.serial == first.serial + 1 && copy.equipped == new)
    }
}
