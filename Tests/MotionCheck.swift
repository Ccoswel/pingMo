// swiftc -O PingMo/MotionFeedback.swift PingMo/GameSounds.swift PingMo/TrainingCourse.swift Tests/MotionCheck.swift -o /tmp/MotionCheck && /tmp/MotionCheck
// No sensor, audio session, device or simulator is needed.
import Foundation
import CoreGraphics

@main
enum MotionCheck {
    typealias Vector = SIMD3<Double>
    static let flat = Vector(0, 0, -1)

    /// A single displacement and its braking half. Each sample is read twice
    /// to catch accidental double firing on high-refresh displays.
    static func stroke(_ force: Vector, spin: Vector = .zero, duration: Double = 0.083,
                       hz: Int = 60, sensitivity: Double = 1, gentle: Bool = false) -> [CGVector] {
        var motion = MotionFilter()
        var result = [CGVector]()
        for i in 0...hz {
            let time = Double(i) / Double(hz)
            let t = time - 0.2
            let weight = t < 0 || t >= duration * 2 ? 0.0 : t < duration ? 1.0 : -1.0
            let input = motion.sample(at: 1 + time, gravity: flat, rotation: spin * weight,
                                      acceleration: force * weight, shakeSensitivity: sensitivity, gentle: gentle)
            precondition((0...1).contains(input.shake))
            precondition(hypot(input.impulse.dx, input.impulse.dy) <= 1.00001)
            if input.impulse != .zero { result.append(input.impulse) }
            let repeated = motion.sample(at: 1 + time, gravity: flat, rotation: .zero, acceleration: .zero)
            precondition(repeated.impulse == .zero && repeated.shake == input.shake)
        }
        return result
    }

    static func sensors() {
        for hz in [30, 60, 100] {
            precondition(stroke(Vector(0.08, 0, 0), hz: hz).isEmpty)
            precondition(stroke(Vector(0.07, 0, 0), hz: hz, sensitivity: 1.8, gentle: true).isEmpty)
            precondition(stroke(Vector(-1, 0, 0), duration: 0.007, hz: hz).isEmpty)
            let assisted = stroke(Vector(-0.23, 0, 0), hz: hz, gentle: true)
            precondition(assisted.count == 1 && assisted[0].dx > 0.44)
            for g in [0.20, 0.50, 0.80] {
                let values = stroke(Vector(-g, 0, 0), hz: hz)
                precondition(values.count == 1)
                precondition(abs(values[0].dx - (0.09 + g)) < 0.025 && values[0].dy == 0)
            }
            let z = stroke(Vector(0, 0, -0.72), hz: hz)
            let pitch = stroke(.zero, spin: Vector(-3, 0, 0), hz: hz)
            precondition(z.count == 1 && z[0].dy > 0.74)
            precondition(pitch.count == 1 && pitch[0].dy > 0.44 && pitch[0].dy < 0.74)
        }
        let diagonal = stroke(Vector(-0.3, -0.4, 0))
        precondition(diagonal.count == 1 && abs(diagonal[0].dx / diagonal[0].dy - 0.75) < 0.001)
        precondition(stroke(Vector(-1, 0, 0), duration: 0.007).isEmpty)
        let soft = stroke(Vector(0, -0.55, 0), sensitivity: 0.5)
        let hard = stroke(Vector(0, -0.55, 0), sensitivity: 1.5)
        precondition(soft[0].dy < 0.44 && hard[0].dy > 0.74)
        var motion = MotionFilter()
        let rest = motion.sample(at: 1, gravity: Vector(0, -1, 0), rotation: .zero, acceleration: .zero)
        precondition(rest.tilt == .zero)
        let tilted = Vector(0, -cos(0.24), -sin(0.24))
        for i in 1...50 {
            let input = motion.sample(at: 1 + Double(i) / 60, gravity: tilted,
                                      rotation: .zero, acceleration: i < 30 ? Vector(0.5, 0, 0) : .zero)
            if i == 29 { precondition(input.shake > 0.67 && input.tilt.dy > 0.5) }
            if i == 40 { precondition(input.shake < 0.12) }
        }
        let resumed = motion.sample(at: 4, gravity: flat, rotation: .zero, acceleration: .zero)
        precondition(resumed.impulse == .zero && resumed.tilt == .zero && resumed.shake == 0)
    }

    static func fitting() {
        // Measure the physical stroke without applying an existing preference.
        // The multiplier should subsequently classify the same motion as dash.
        for hz in [30, 60, 100, 120] {
            var fit = MotionFit()
            var sample = 0
            @discardableResult
            func feed(_ n: Int, _ force: Double = 0, gentle: Bool = false) -> [Double] {
                var scores = [Double]()
                for _ in 0..<n {
                    sample += 1
                    let frame = MotionReading(time: Double(sample) / Double(hz) + 7, gravity: flat,
                                              rotation: .zero, acceleration: Vector(-force, 0, 0))
                    let power = fit.read(frame, gentle: gentle)
                    if power > 0 { scores.append(power) }
                    precondition(fit.read(frame) == 0)
                }
                return scores
            }
            func flick(_ force: Double, gentle: Bool = false) -> [Double] {
                let n = hz / 10
                let strokes = feed(n, force, gentle: gentle) + feed(n, -force, gentle: gentle)
                let rest = feed(hz * 2)
                return strokes + rest
            }
            // Interrupted stillness and a moving start cannot set neutral.
            feed(hz / 2)
            feed(1, 0.42)
            feed(hz / 2)
            precondition(fit.message == .steady && fit.pose == nil)
            feed(hz)
            precondition(fit.message == .ready && fit.pose == flat)
            for (force, expected) in [(0.11, MotionFit.Message.quicker), (0.97, .softer)] {
                feed(hz / 10, force)
                precondition(fit.message == expected && fit.count == 0)
                feed(hz * 2)
                precondition(fit.message == .ready)
            }
            for force in [0.16, 0.36, 0.70] {
                precondition(flick(force).isEmpty)
            }
            precondition(fit.count == 0 && fit.measuring && fit.message == .ready)
            // Two reliable samples and an outlier are enough.
            for force in [0.25, 0.64, 0.25] { precondition(flick(force).isEmpty) }
            precondition(fit.count == 3 && fit.message == .tryOut)
            precondition((1.92...2.01).contains(fit.gain))
            for gentle in [false, true] {
                let actual = flick(0.25, gentle: gentle)
                precondition(actual.count == 1 && (0.44..<0.74).contains(actual[0]))
            }
            let hop = flick(0.12), slam = flick(0.52)
            precondition(hop.count == 1 && hop[0] < 0.44)
            precondition(slam.count == 1 && slam[0] > 0.74)
        }
        print("Personal setup passed at 30, 60, 100 and 120 Hz")
    }

    static func handling() {
        let side = Vector(sin(0.20), 0, -cos(0.20))
        let upright = Vector(0, -1, 0)
        // A short physical tap and its opposite rebound along Z must
        // never be combined into a projected dash or a dig pulse.
        for hz in [30, 60, 100, 120] {
            var tap = MotionFilter()
            tap.center(flat, at: 0)
            for i in 1...12 {
                let z = i == 4 ? -1.2 : i == 5 ? 1.15 : 0
                let frame = tap.sample(at: Double(i) / Double(hz), gravity: flat,
                                       rotation: .zero, acceleration: Vector(0, 0, z),
                                       gentle: true, oneHand: true, personalGain: 3.25)
                precondition(frame.impulse == .zero && frame.shake == 0)
            }
        }
        var motion = MotionFilter()
        motion.center(flat, at: 0)
        // Tilt is retained during UI taps. A one-handed depth flick keeps
        // the crosshair direction even if the wrist pitches during release.
        var fires = [CGVector]()
        for i in 1...120 {
            let time = Double(i) / 60
            if i == 30 { motion.suppressTap(at: time) }
            let tap = (30...34).contains(i), flick = (55...59).contains(i)
            let reading = motion.sample(at: time, gravity: side,
                                        rotation: flick ? Vector(-3.5, 0, 0) : .zero,
                                        acceleration: tap || flick ? Vector(0, 0.21, -0.5) : .zero,
                                        oneHand: true)
            if tap { precondition(reading.shake == 0 && reading.tilt.dx > 0.63) }
            if reading.impulse != .zero { fires.append(reading.impulse) }
        }
        precondition(fires.count == 1 && fires[0].dx > 0.5 && abs(fires[0].dy) < 0.001)
        // A sustained turn must not drift toward the neutral point.
        for i in 121...1800 {
            let input = motion.sample(at: Double(i) / 60, gravity: side,
                                      rotation: .zero, acceleration: .zero, oneHand: true)
            precondition(input.tilt.dx > 0.62 && abs(input.tilt.dy) < 0.00001)
        }
        precondition(motion.activity > 0.96)
        // Crossing into a new grip suppresses steering until stable, then
        // resumes relative to the *new* pose, never carrying a stored flick.
        for i in 1801...1840 {
            let newPose = motion.sample(at: Double(i) / 60, gravity: upright,
                                        rotation: .zero, acceleration: .zero)
            precondition(newPose.tilt == .zero && newPose.impulse == .zero && newPose.shake == 0)
        }
        precondition(motion.activity < 0.01)
        for i in 1841...1870 {
            let newPose = motion.sample(at: Double(i) / 60, gravity: Vector(0,-cos(0.2),-sin(0.2)),
                                        rotation: .zero, acceleration: .zero)
            if i == 1870 { precondition(newPose.tilt.dy > 0.47 && newPose.tilt.dx == 0) }
        }
        let invalid = motion.sample(at: .nan, gravity: .zero, rotation: .zero, acceleration: .zero)
        precondition(invalid.shake == 0 && invalid.tilt == .zero && invalid.impulse == .zero)
        var rested = MotionFilter(), active = MotionFilter()
        // Sustained activity reduces the effort needed to dig, but does
        // not alter the three physical dash boundaries.
        rested.center(flat, at: 0)
        active.center(flat, at: 0)
        for i in 1...1300 {
            let force = (1201...1208).contains(i) ? Vector(-0.24, 0, 0) : .zero
            let a = rested.sample(at: Double(i)/60, gravity: flat, rotation: .zero, acceleration: force, gentle: true)
            let b = active.sample(at: Double(i)/60, gravity: side, rotation: .zero, acceleration: force, gentle: true)
            precondition(a.impulse == b.impulse)
            if i == 1208 { precondition(b.shake > a.shake * 1.17) }
        }
        print("One-handed grip, sustained tilt, tap rejection, fatigue assistance and pose changes passed")
    }

    static func inspect(_ data: Data) -> (rms: Double, peak: Int) {
        precondition(data.prefix(4) == Data("RIFF".utf8) && data[8..<16] == Data("WAVEfmt ".utf8))
        precondition(data[36..<40] == Data("data".utf8))
        return data.withUnsafeBytes { bytes in
            func word(_ offset: Int) -> UInt32 {
                UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
            }
            precondition(word(4) == data.count - 8 && word(40) == data.count - 44)
            precondition(word(20) == 0x00010001 && word(24) == 24_000 && word(28) == 48_000)
            let samples = bytes.bindMemory(to: Int16.self).dropFirst(22)
            var peak = 0, energy: Double = 0
            for amplitude in samples {
                let value = Int(amplitude)
                peak = max(peak, abs(value))
                energy += Double(value * value)
            }
            let rms = sqrt(energy / Double(samples.count)) / 32767
            precondition(rms > 0.025 && rms < 0.32, "Unexpected audio energy")
            return (rms, peak)
        }
    }

    static func audio() {
        var distinct = Set<Data>()
        for cue in GameSounds.Cue.allCases {
            let wav = GameSounds.wave(cue)
            precondition(distinct.insert(wav).inserted)
            precondition(inspect(wav).peak < 32767)
        }
        for cue in [GameSounds.Cue.dash, .boost, .overdrive, .brake] {
            let voices = (0...5).map { GameSounds.wave(cue, beast: $0) }
            precondition(Set(voices).count == 6)
            for wav in voices { precondition(inspect(wav).peak < 32767) }
        }
        var songs = Set<Data>()
        var cacheBytes = 0
        for district in 0...6 {
            let stems = GameSounds.compose(district)
            precondition(stems.count == 3)
            let expected = (district == 0 ? 32 : 16) * 24_000 * 2 + 44
            for wav in stems {
                precondition(wav.count == expected)
                precondition(songs.insert(wav).inserted)
                cacheBytes += wav.count
            }
            let readings = stems.map(inspect)
            print("Area", district, "RMS", readings.map { Int($0.rms * 1000) }, "peaks", readings.map { $0.peak })
            precondition(readings.allSatisfy { $0.peak < 32767 })
        }
        precondition(cacheBytes < 19_000_000)
        print("Checks passed for", distinct.count, "cues and", songs.count, "unique stems")
    }

    static func practice() {
        for hz in [24, 30, 60] {
            var demo = TrainingCourse()
            var cues = [TrainingCourse.Cue]()
            let dt = 1.0 / Double(hz)
            for _ in 0..<(hz * 20) {
                let signal = demo.demonstrate(dt)
                if signal != .none && signal != .gate && signal != .scrape { cues.append(signal) }
                precondition((0...1).contains(demo.progress))
            }
            precondition(cues == [.calibrated, .aimed, .dash, .hit, .stop, .dug, .complete])
            precondition(demo.phase == .complete)
        }
        var round = TrainingCourse()
        @discardableResult
        func move(_ x: Double = 0, _ power: Double = 0, _ shake: Double = 0) -> TrainingCourse.Cue {
            round.advance(1.0 / 30, tilt: CGVector(dx: x, dy: 0),
                          impulse: CGVector(dx: power, dy: 0), shake: shake)
        }
        for _ in 0..<60 { move(1, 0.7, 0.5) }
        precondition(round.phase == .tilt && round.settling > 0)
        for _ in 0..<50 { move(1) }
        precondition(round.phase == .dash)
        precondition(move(0, 0.32) == .hop)
        precondition(move(0, 0.58) == .dash)
        for _ in 0..<31 { move() }
        precondition(round.phase == .dig)
        for _ in 0..<115 {
            if move(0, 0, 0.6) == .retry { break }
        }
        precondition(round.phase == .dig && round.retryHint > 0)
        for _ in 0..<60 {
            if move(0, 0, 0.5) == .stop { break }
        }
        precondition(round.phase == .stop)
        for _ in 0..<8 { move() }
        precondition(round.phase == .stop)
        for _ in 0..<14 { move() }
        precondition(round.phase == .gate)
        for _ in 0..<36 { move(-1) }
        precondition(round.hold > 0)
        for _ in 0..<22 { move(1) }
        precondition(round.hold == 0)
        for _ in 0..<140 { move(-1) }
        precondition(round.phase == .complete)
        print("Training checks passed for calibration, tilt, dash, dig, overshoot, stop, interrupted exit and demo")
    }

    static func main() {
        sensors()
        fitting()
        handling()
        practice()
        audio()
    }
}
