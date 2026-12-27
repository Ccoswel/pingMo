// swiftc PingMo/City.swift PingMo/Physics.swift PingMo/Expedition.swift Tests/ExpeditionCheck.swift -o /tmp/ExpeditionCheck && /tmp/ExpeditionCheck
import CoreGraphics
import Foundation

@main
enum ExpeditionCheck {
    static func near(_ x: Double, _ y: Double, line: UInt = #line) {
        precondition(abs(x - y) < 1e-8, "Expected \(y), got \(x)", line: line)
    }

    static func main() throws {
        try modesAndSpecies()
        geometry()
        events()
        boost()
        evacuation()
        mining()
        print("Expedition checks passed: 4 modes, 6 species, 49 cells, 14 exits, 56 crates, events, storm, drive, evacuation, excavation")
    }

    static func modesAndSpecies() throws {
        precondition(Mode.allCases == [.raid, .pairs, .rumble, .survival])
        precondition(Mode.allCases.map(\.duration) == [150, 150, 90, 120])
        precondition(Mode.allCases.filter(\.loot) == [.raid, .pairs])
        precondition(Set(Mode.allCases.map(\.title)).count == 4)
        for mode in Mode.allCases {
            precondition(!mode.detail.isEmpty && !mode.risk.isEmpty)
            let copy = try JSONDecoder().decode(Mode.self, from: JSONEncoder().encode(mode))
            precondition(copy == mode)
        }
        precondition(Ending.extracted.won && Ending.winner.won)
        for loss in [Ending.water, .leave, .offline, .timeout, .defeated, .storm] {
            precondition(!loss.won)
        }
        precondition(Set(Species.names).count == 6 && Set(Species.traits).count == 6)
        for values in [Species.mass, Species.thrust, Species.grip, Species.dash] {
            precondition(values.count == 6 && values.allSatisfy { $0.isFinite && $0 > 0 })
        }
        precondition(Set(Species.rhythm).count == 6 && Species.rhythm.min()! > 0)
        precondition(Species.thrust[2] == Species.thrust.max() && Species.dash[2] == Species.dash.max())
        precondition(Species.mass[3] == Species.mass.min() && Species.grip[3] == Species.grip.max())
        precondition(Species.grip[4] == Species.grip.min())
        precondition(Species.mass[5] == Species.mass.max() && Species.dash[5] == Species.dash.min())

        // With equal incoming speed, the bear should impart more momentum than the chick.
        func transfer(_ species: Int) -> CGFloat {
            var attacker = Physics.Body(p: .zero, v: CGVector(dx: 250, dy: 0), radius: 20, mass: Species.mass[species])
            var other = Physics.Body(p: CGPoint(x: 40, y: 0), v: .zero, radius: 20, mass: Species.mass[0])
            precondition(Physics.collide(&attacker, &other) != nil)
            return other.v.dx
        }
        precondition(transfer(5) > transfer(0) && transfer(0) > transfer(3))
    }

    static func geometry() {
        precondition(City.names.count == 7 && Streets.effects.count == 7)
        precondition(Streets.exits.count == 14 && Streets.crates.count == 56)
        let mobileRadius: CGFloat = 26
        func checkSpace(_ p: CGPoint, radius: CGFloat) {
            precondition(Physics.margin(p, in: City.bounds, corner: 36) > radius)
            precondition(City.blocks.allSatisfy { Physics.margin(p, in: $0.rect, corner: 12) < -radius })
        }
        for i in 0..<49 {
            let p = Streets.center(i)
            precondition(Streets.tile(p) == i && City.free(p))
            let nearest = Streets.closest(p)
            precondition(Streets.exits.contains(nearest))
            precondition(Streets.exits.allSatisfy { $0.distance(p) >= nearest.distance(p) })
            let count = Streets.crates.filter { Streets.tile($0) == i }.count
            precondition(count == (City.district(p) == 0 ? 2 : 1))
        }
        for (i, p) in Streets.exits.enumerated() {
            checkSpace(p, radius: Streets.gateRadius + mobileRadius)
            precondition(Streets.closest(p) == p)
            precondition(Streets.exits.dropFirst(i+1).allSatisfy { p.distance($0) > 2 * Streets.gateRadius })
        }
        for (i, p) in Streets.crates.enumerated() {
            checkSpace(p, radius: 24 + mobileRadius)
            precondition(City.free(p) && Streets.closest(p).distance(p) > Streets.gateRadius + 24)
            precondition(Streets.crates.dropFirst(i+1).allSatisfy { p.distance($0) > 48 })
        }
    }

    static func events() {
        let market = (0..<49).map(Streets.center).first { City.district($0) == 1 }!
        let calm = Streets.Event(time: 0, seed: 0)
        precondition(calm.bonus(market) == 0.34 && calm.bonus(City.center) == 0)
        var treasureTiles = Set<Int>()
        for seed in 0..<240 {
            for slot in 0...4 {
                func event(_ phase: Double) -> Streets.Event {
                    Streets.Event(time: 32 * Double(slot) + phase, seed: seed)
                }
                precondition(event(5.99).treasure == nil && event(22.99).treasure != nil)
                let start = event(0).blackoutStart
                precondition(event(23).treasure == nil && event(start).blackout)
                precondition(!event(start-0.01).blackout && event(start+3.59).blackout && !event(start+3.61).blackout)
                let active = event(6)
                let p = active.treasure!
                precondition(active.slot == slot && active.bonus(p) == 0.72 && City.free(p))
                precondition(!Streets.exits.contains(p))
                precondition(active.bonus(CGPoint(x: p.x+170, y: p.y)) < 0.72)
                treasureTiles.insert(Streets.tile(p))
            }
            let skies = [0.0, 25, 50].map { Streets.Event(time: $0, seed: seed).sky }
            precondition(Set(skies) == Set([0, 1, 2]))
            precondition(skies[0] == Streets.Event(time: 75, seed: seed).sky)
        }
        precondition(treasureTiles.count == 8)
        for tile in 0..<49 {
            for i in 0..<90 {
                let t = Double(i) / 10
                let phase = Streets.pulse(t, tile)
                precondition(phase >= 0 && phase < 9)
                near(phase, Streets.pulse(t + 9, tile))
            }
        }
        near(Streets.radius(0), 3028)
        near(Streets.radius(7), 3028)
        near(Streets.radius(117), 68)
        near(Streets.radius(180), 68)
        var previous = Streets.radius(0)
        for frame in 1...(Mode.survival.duration * 60) {
            let next = Streets.radius(Double(frame) / 60)
            precondition(next <= previous && next >= 68)
            if frame > 7*60 && frame <= 117*60 { precondition(next < previous) }
            previous = next
        }
    }

    static func boost() {
        var drive = Drive()
        precondition(!drive.burst(0.51, at: 0) && drive.chain == 1)
        precondition(!drive.burst(0.9, at: 0.3) && drive.chain == 2)
        precondition(!drive.burst(0.50, at: 0.6) && drive.chain == 0)
        precondition(!drive.burst(1, at: 1))
        precondition(!drive.burst(1, at: 1.71) && drive.chain == 1)
        precondition(!drive.burst(1, at: 2))
        precondition(drive.burst(1, at: 2.5) && drive.chain == 0)
        near(drive.surgeUntil, 4.05)
        precondition(!drive.burst(1, at: 6.49) && drive.chain == 0)
        precondition(!drive.burst(1, at: 6.5) && drive.chain == 1)
        precondition(!drive.burst(1, at: 6.8))
        precondition(drive.burst(1, at: 7.1))
    }

    static func evacuation() {
        var gate = Evacuation()
        precondition(!gate.tick(inside: true, interrupted: false, assisted: false, dt: 1.5))
        near(gate.progress, 0.5)
        precondition(!gate.tick(inside: false, interrupted: false, assisted: true, dt: 0.1))
        near(gate.progress, 0)
        precondition(!gate.tick(inside: true, interrupted: false, assisted: true, dt: 1.4))
        precondition(!gate.tick(inside: true, interrupted: true, assisted: true, dt: 0.1))
        near(gate.progress, 0)
        precondition(!gate.tick(inside: true, interrupted: false, assisted: false, dt: 1.5))
        precondition(gate.tick(inside: true, interrupted: false, assisted: true, dt: 0.75))
        near(gate.progress, 1)
        for assisted in [true, false] {
            for hz in [30, 60, 120] {
                var timer = Evacuation()
                var frames = 0
                let target = assisted ? hz * 3 / 2 : hz * 3
                repeat {
                    frames += 1
                    precondition(frames <= target + 1)
                } while !timer.tick(inside: true, interrupted: false, assisted: assisted, dt: 1 / Double(hz))
                precondition(frames >= target && timer.progress == 1)
            }
        }
    }

    static func mining() {
        for grade in 0...5 {
            for blind in [false, true] {
                for ground in 1...3 {
                    for target in [0.52, 0.71] {
                        let base = Excavation(target: target, grade: grade, style: 1, blind: blind, ground: ground)
                        near(base.width, 0.23 - Double(grade) * 0.022 + (blind ? 0.025 : 0))
                        precondition(base.width > 0 && base.target + base.width < 1)
                        var strata = base
                        for (ratio, expected) in [(0.0, 0), (0.3, 1), (0.6, ground), (0.9, grade >= 2 ? 4 : ground)] {
                            strata.progress = ratio * target
                            precondition(strata.material == expected && !strata.stratum.isEmpty)
                        }

                        var attempt = base
                        let dt = 1.0 / 60
                        precondition(attempt.update(strength: 0.139, dt: dt) == .digging && attempt.progress == 0)
                        while !attempt.ready {
                            precondition(attempt.update(strength: 0.62, dt: dt) == .digging)
                            precondition(attempt.duration < 5 && attempt.heat == 0)
                        }
                        precondition(attempt.proximity == 1 && attempt.material == (grade >= 2 ? 4 : ground))
                        var overshoot = attempt
                        precondition(attempt.update(strength: 0.05, dt: 0.30) == .digging)
                        precondition(attempt.update(strength: 0.14, dt: dt) == .digging && attempt.quiet == 0)
                        precondition(attempt.update(strength: 0.05, dt: 0.30) == .digging)
                        precondition(attempt.update(strength: 0.05, dt: 0.02) == .found)
                        var result = Excavation.Result.digging
                        while result == .digging { result = overshoot.update(strength: 0.7, dt: dt) }
                        precondition(result == .tooFar && overshoot.progress > target + overshoot.width)
                    }
                }
            }
        }
        var hot = Excavation(target: 0.65, grade: 2, style: 4, blind: false, ground: 2)
        precondition(hot.update(strength: 1, dt: 0.4) == .digging)
        near(hot.heat, 0.58)
        precondition(hot.update(strength: 0.6, dt: 0.1) == .digging)
        near(hot.heat, 0.52)
        precondition(hot.update(strength: 0, dt: 0.4) == .digging)
        near(hot.heat, 0)
        precondition(hot.update(strength: 1, dt: 0.70) == .damaged)
        var common = Excavation(target: 0.65, grade: 0, style: 1, blind: true, ground: 3)
        precondition(common.update(strength: 1, dt: 1) == .digging && common.heat == 0)
        precondition(common.update(strength: 0, dt: 12.01) == .timeout)
    }
}
