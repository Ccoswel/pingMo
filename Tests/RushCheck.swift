import Foundation
import CoreGraphics
@main enum RushCheck {
    static func main() {
        let id = "pingmo.rush.tests."+UUID().uuidString
        let store = UserDefaults(suiteName:id)!
        defer { store.removePersistentDomain(forName:id) }
        var book = RushBook()
        book.keepGhost(true)
        for c in RushCourse.allCases {
            var idle = RushRound(c,beast:0)
            precondition(book.finish(&idle,day:0)==nil)
            for _ in 0..<1800 { _ = idle.advance(dt:1/60,tilt:.zero,flick:.zero) }
            precondition(idle.ended && idle.score == 0)
            for b in 0..<6 {
                var a = RushRound(c,beast:b)
                for _ in 0..<1800 {
                    _ = a.advance(dt:1/60,tilt:a.testTilt(),flick:.zero)
                    precondition(RushRound.floor.contains(a.body.p))
                }
                print("course \(c) buddy \(b) score \(a.score) hits \(a.hits) max chain \(a.bestChain)")
                precondition(a.ended && a.trajectory.count==301 && a.score>0 && a.hits>0)
                let points = a.score
                _ = a.advance(dt:0.05,tilt:a.testTilt(),flick:.init(dx:1,dy:0))
                precondition(a.score==points && a.remaining==0)
                precondition(RushRound.replay(a.trajectory,at:0)==RushRound.start)
                precondition(RushRound.replay(a.trajectory,at:30)!.distance(a.body.p)<1)
                let value = book.finish(&a,day:121)!
                precondition(book.finish(&a,day:121)==nil)
                precondition(value.best && value.extra == c.stars(a.score))
                precondition(book.record(c,b)?.line.count==301)
                if b>0 { precondition(!value.daily) }
            }
        }
        precondition(book.total>0 && book.total<=54)
        book.save(store)
        var copy = RushBook.load(store)
        precondition(copy.total==book.total && copy.ghost)
        copy.keepGhost(false);copy.save(store)
        let clean = RushBook.load(store)
        precondition(clean.best.values.allSatisfy { $0.line.isEmpty } && clean.total==book.total)
        precondition(clean.attempts == 18)
        for day in [121,122,120,122] {
            var round = RushRound(.relay,beast:0)
            for _ in 0..<1800 { _ = round.advance(dt:1/60,tilt:round.testTilt(),flick:.zero) }
            let oldDay = copy.day
            let value = copy.finish(&round,day:day)!
            precondition(!value.best && value.extra == 0 && value.daily == (day>oldDay))
            precondition(value.bond == (day>oldDay ? 5:2))
        }
        for b in 0..<6 { _ = copy.bond(b,500);precondition(copy.level(b)==5 && copy.bond(b,1)==0) }
        for hz in [30,60,120] {
            var a = RushRound(.relay,beast:0)
            for i in 0..<(30*hz) {
                let v:CGVector = i<hz*6 ? .init(dx:0,dy:0.85):.zero
                _ = a.advance(dt:1/Double(hz),tilt:v,flick:.zero)
            }
            precondition(a.ended && a.hits==1 && a.score==10)
        }
        print("Rush passed, three disciplines, 18 independent records, 30/60/120 Hz, idle, medals, ghost and erasure")
    }
}
