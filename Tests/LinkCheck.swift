// swiftc PingMo/{Language,Treasures,Expedition,City,Physics,Link}.swift Tests/LinkCheck.swift -o /tmp/LinkCheck && /tmp/LinkCheck
import Foundation
import CoreGraphics

// The CLI target has no SpriteKit scene. Its only dependency is the actor count.
enum Island { static let count = 24 }

@main
enum LinkCheck {
    static func main() throws {
        let ledger = MatchRules()
        let item = Treasure(style: 1, serial: 1)
        let roster = [Seat(id: 0, beast: 0, item: item), Seat(id: 1, beast: 1, item: .loan)]
        let badge = Treasure(style:Treasure.milestoneStyle,serial:1)
        let decorated = Seat(id:0,beast:3,item:item,badge:badge.style,trail:4)
        let copy = try JSONDecoder().decode(Seat.self,from:JSONEncoder().encode(decorated))
        precondition(copy.valid && copy.badge == badge.style && copy.trail == 4)
        precondition(!Seat(id:0,beast:0,item:badge).valid)
        precondition(!Seat(id:0,beast:0,item:item,badge:9).valid)
        precondition(!Seat(id:0,beast:0,item:item,trail:5).valid)
        precondition(!StreetDrop(id:3,style:badge.style,owner:0,point:City.center).valid)
        precondition(roster.allSatisfy { $0.valid })
        let drop = StreetDrop(id: 3, style: 1, owner: 0, point: City.center)
        precondition(!ledger.permits(drop, at: City.center, players: roster))
        ledger.known = [3: drop]
        precondition(ledger.permits(drop, at: City.center, players: roster))
        precondition(!ledger.permits(drop, at: .zero, players: roster))
        let changed = StreetDrop(id: 3, style: 3, owner: 0, point: City.center)
        precondition(!ledger.permits(changed, at: City.center, players: roster))
        ledger.offer(drop, to: 1)
        precondition(ledger.receipt(3, slot: 2) == nil)
        precondition(ledger.receipt(3, slot: 1) == drop)
        precondition(ledger.receipt(3, slot: 1) == nil)
        ledger.offer(drop, to: 1)
        precondition(ledger.abandon(1) == [3] && ledger.receipt(3, slot: 1) == nil)
        let fakeCounter = Data("{\"cargo\":{\"_0\":100}}".utf8)
        precondition((try? JSONDecoder().decode(Wire.self, from: fakeCounter)) == nil)
        for style in [0, 1, 3, 5, 22, Treasure.materialStyle] {
            let ticket = DigTicket(id:UUID(),target:0.61,style:style,blind:true,ground:2)
            var samples: [ShakeStep] = []
            var dig = ticket.excavation
            var result = Excavation.Result.digging
            while result == .digging {
                let step = ShakeStep(strength: dig.ready ? 0 : 0.59, dt: 1 / 60)
                samples.append(step)
                result = dig.update(strength: step.strength, dt: step.dt)
            }
            precondition(result == .found)
            let wire = Wire.proof(ticket:ticket.id, samples:samples)
            let data = try JSONEncoder().encode(wire)
            guard case let .proof(id, steps) = try JSONDecoder().decode(Wire.self, from:data) else {
                fatalError("Expected proof")
            }
            precondition(ticket.verifies(steps,elapsed:dig.duration+0.13))
            precondition(!ticket.verifies(steps,elapsed:0.4))
            precondition(!ticket.verifies(steps,elapsed:17))
            precondition(!ticket.verifies(Array(steps.dropLast()),elapsed:dig.duration))
            precondition(!ticket.verifies(steps+[steps[0]],elapsed:dig.duration))
            precondition(!ticket.verifies([ShakeStep(strength:4,dt:0.016)]+steps,elapsed:dig.duration))
            precondition(!ticket.verifies([ShakeStep(strength:0.5,dt:1.23)]+steps,elapsed:dig.duration))
            ledger.active[1] = (ticket, 5)
            let end = 5 + dig.duration
            precondition(!ledger.verify(id,samples:steps,slot:2,now:end))
            precondition(!ledger.verify(UUID(),samples:steps,slot:1,now:end))
            precondition(ledger.verify(id,samples:steps,slot:1,now:end))
            precondition(!ledger.verify(id,samples:steps,slot:1,now:end))
            precondition(!ledger.redeem(id,slot:2))
            precondition(ledger.redeem(id,slot:1))
            precondition(!ledger.redeem(id,slot:1))
            precondition(ledger.nextDig[1]! > end)
        }
        precondition(ledger.increment(1) == 1 && ledger.increment(1) == 2 && ledger.increment(2) == 1)
        ledger.reset()
        precondition(ledger.increment(1) == 1 && ledger.nextDig.isEmpty && ledger.known.isEmpty)
        print("Link checks passed: drop provenance, seat ownership, proof replay, invalid strokes, single-use rewards")
    }
}
