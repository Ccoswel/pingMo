import Foundation
import CoreGraphics
#if os(iOS)
import CoreMotion
import CoreHaptics
import UIKit
#endif

/// The coordinates are local to this handset. No raw readings leave memory.
struct MotionReading {
    let time: Double
    let gravity, rotation, acceleration: SIMD3<Double>
    var valid: Bool {
        time.isFinite && (0.75...1.25).contains((gravity * gravity).sum())
            && (rotation * rotation).sum().isFinite && (acceleration * acceleration).sum().isFinite
    }
    var quiet: Bool {
        (acceleration * acceleration).sum() < 0.009 && (rotation * rotation).sum() < 0.1225
    }
}

/// Accept a contiguous, stable window, never the tap used to open the panel.
struct GripCapture {
    let duration: Double
    private var start = 0.0
    private var last = 0.0
    private var count = 0
    private var mean = SIMD3<Double>.zero
    private(set) var progress = 0.0

    init(duration: Double = 0.22) { self.duration = duration }

    mutating func read(_ frame: MotionReading) -> SIMD3<Double>? {
        guard frame.valid, frame.time > last else { return nil }
        let delta = frame.gravity - mean
        if !frame.quiet || frame.time - last > 0.115 || (delta * delta).sum() > 0.0012 {
            count = 0
            progress = 0
        }
        last = frame.time
        guard frame.quiet else { return nil }
        if count == 0 { start = last }
        count += 1
        mean += delta / Double(count)
        progress = min(1, (last - start) / duration)
        guard progress >= 1 else { return nil }
        return mean / sqrt((mean * mean).sum())
    }
}

/// Pure sensor math, shared by the game and the offline motion traces.
struct MotionFilter {
    private var neutral: SIMD3<Double>?
    private var lastReading = 0.0
    private var changingGrip = false
    private var newGrip = GripCapture(duration: 0.32)
    private var steering = false
    private var filteredTilt = CGVector.zero
    private var shakeLevel = 0.0
    private var lastForce = 0.0
    private var lastSamplePush = SIMD3<Double>.zero
    private var strokeVelocity = CGVector.zero
    private var strokeAxis = SIMD3<Double>.zero
    private var wristAim = CGVector.zero
    private var strokeDuration = 0.0
    private var strokeSamples = 0
    private var peak = 0.0
    private var nextFlick = 0.0
    private var suppressUntil = 0.0
    private var rearmed = true
    private var lastPush = SIMD3<Double>.zero
    private(set) var effort = 0.0
    private(set) var activity = 0.0

    mutating func center(_ gravity: SIMD3<Double>, at time: Double) {
        let length = sqrt((gravity * gravity).sum())
        guard length.isFinite, length > 0.001, time.isFinite else { return }
        self = MotionFilter()
        neutral = gravity / length
        lastReading = time
    }

    // Ignore the short acceleration spike from a UI tap and its haptic.
    // Retain continuous steering and never turn this event into a gesture.
    mutating func suppressTap(at time: Double) {
        suppressUntil = max(suppressUntil, time + 0.125)
        cancelStroke()
        shakeLevel = 0
        lastForce = 0
    }

    mutating func sample(at time: Double, gravity: SIMD3<Double>, rotation w: SIMD3<Double>,
                         acceleration a: SIMD3<Double>, sensitivity: Double = 1,
                         shakeSensitivity: Double = 1, gentle: Bool = false,
                         oneHand: Bool = false, personalGain: Double = 0)
        -> (tilt: CGVector, impulse: CGVector, shake: Double) {
        let frame = MotionReading(time: time, gravity: gravity, rotation: w, acceleration: a)
        guard frame.valid else { return (.zero, .zero, 0) }
        guard time > lastReading else { return (filteredTilt, .zero, shakeLevel) }
        guard let rest = neutral, time - lastReading < 0.5 else {
            center(gravity, at: time)
            return (.zero, .zero, 0)
        }
        let dt = time - lastReading
        lastReading = time
        let g = gravity / sqrt((gravity * gravity).sum())
        // Beyond useful steering range, withhold control until the new pose
        // settles. Returning to the previous grip cancels the transition.
        let alignment = (rest * g).sum()
        if !changingGrip && alignment < 0.59 {
            changingGrip = true
            newGrip = GripCapture(duration: 0.32)
            filteredTilt = .zero
            shakeLevel = 0
            cancelStroke()
        }
        if changingGrip {
            if alignment > 0.96 { changingGrip = false }
            else {
                if let mean = newGrip.read(frame) { center(mean, at: time) }
                return (.zero, .zero, 0)
            }
        }
        if dt > 0.105 {
            cancelStroke()
            shakeLevel = 0
            lastForce = 0
        }

        // Build an orthonormal tangent basis from gravity at rest. The local
        // up axis rotates from +Y when flat to -Z when upright. A hand rolled
        // sideways still gets equal horizontal and vertical sensitivity.
        let yz = hypot(rest.y, rest.z)
        let up = yz > 0.001 ? SIMD3(0, -rest.z / yz, rest.y / yz) : SIMD3<Double>(0, 1, 0)
        let right = SIMD3(rest.y * up.z - rest.z * up.y, -rest.x * up.z, rest.x * up.y)
        let derivative = SIMD3(g.y * w.z - g.z * w.y, g.z * w.x - g.x * w.z,
                               g.x * w.y - g.y * w.x)
        let spinX = (derivative * right).sum(), spinY = (derivative * up).sum()
        let x = (g * right).sum() + 0.025 * spinX
        let y = (g * up).sum() + 0.025 * spinY
        let length = hypot(x, y)
        steering = length > (steering ? 0.028 : 0.043)
        if !steering && frame.quiet && length < 0.038 {
            // Only absorb drift inside the dead zone. Holding an intentional
            // turn, even for several seconds, cannot move the neutral point.
            let center = rest + (g - rest) * (1 - exp(-dt / 1.8))
            neutral = center / sqrt((center * center).sum())
        }
        let gain = max(0.3, min(2.5, sensitivity)) * (oneHand ? 1.43 : 1) * (gentle ? 1.12 : 1)
        let scale = steering ? unit((length - 0.028) * 2.85 * gain) / max(length, 0.001) : 0
        let follow = 1 - exp(-dt / (oneHand ? 0.068 : 0.055))
        let priorTilt = filteredTilt
        filteredTilt.dx += (x * scale - filteredTilt.dx) * follow
        filteredTilt.dy += (y * scale - filteredTilt.dy) * follow
        if !steering && hypot(filteredTilt.dx, filteredTilt.dy) < 0.004 { filteredTilt = .zero }

        let fitted = personalGain > 0
        let base = fitted ? min(3.25, max(0.6, personalGain)) : 1
        let assist = gentle ? (fitted ? 1.15 : 1.7) : 1
        let motionGain = min(3.6, max(0.5, shakeSensitivity * base * assist))
        let spin = hypot(spinX, spinY)
        let angular = max(0, spin - 1.05) * 0.195
        let planar = hypot(a.x, a.y)
        let linear = hypot(planar, a.z)
        let force = max(linear, angular)
        let push = angular > linear ? derivative : a
        let floor = gentle || fitted ? 0.079 : 0.1
        let intentional = force >= floor && dt <= 0.105 && time >= suppressUntil
        // Activity only affects sustained digging and travel texture. Dash
        // boundaries must remain predictable as the player gets tired.
        let target = intentional || length > 0.13 ? 1.0 : 0.0
        activity += (target - activity) * (1 - exp(-dt / (target > 0 ? 8 : 4)))
        let relief = gentle || oneHand ? 1 + 0.22 * activity : 1
        let raw = intentional && lastForce >= floor && (lastSamplePush * push).sum() >= 0 ?
            max(0, force - (gentle ? 0.047 : 0.055)) * 1.65 * motionGain * relief : 0
        lastForce = intentional ? force : 0
        lastSamplePush = push
        let strength = unit((gentle || fitted) && raw > 0.7 ? 0.7 + (raw - 0.7) * 0.36 : raw)
        let decay = strength > shakeLevel ? 0.032 : 0.075
        shakeLevel += (strength - shakeLevel) * (1 - exp(-dt / decay))
        if strength == 0 && shakeLevel < 0.006 { shakeLevel = 0 }

        // A depth flick follows the lean. In one-handed play relax the
        // required alignment so a diagonal wrist movement keeps that aim.
        let direction: CGVector
        if oneHand && intentional && wristAim == .zero && abs(a.z) > 0.08 && planar < 1.45 * abs(a.z) {
            // Project a depth stroke onto the last stable steering direction.
            // Wrist rotation during the flick can be much larger than the lean.
            let aim = hypot(priorTilt.dx, priorTilt.dy)
            if aim >= 0.16 {
                wristAim = CGVector(dx: priorTilt.dx / aim, dy: priorTilt.dy / aim)
            }
        }
        if oneHand && wristAim != .zero {
            direction = wristAim
        } else if angular > planar && angular > 0.12 {
            direction = CGVector(dx: spinX / spin, dy: spinY / spin)
        } else if planar > (oneHand && length > 0.075 ? 1.45 : 0.52) * abs(a.z), planar > 0.001 {
            direction = CGVector(dx: -a.x / planar, dy: -a.y / planar)
        } else {
            direction = length > 0.075 ? CGVector(dx: x / length, dy: y / length)
                                     : CGVector(dx: 0, dy: 1)
        }
        if !intentional || (lastPush * push).sum() < 0 { rearmed = true }
        let impulse = flick(intentional ? force * motionGain : 0, direction: direction, push: push, at: time, dt: dt)
        if strokeDuration == 0 { wristAim = .zero }
        if impulse != .zero {
            lastPush = push
            rearmed = !intentional
            effort /= motionGain
        }
        return (filteredTilt, impulse, shakeLevel)
    }

    private mutating func cancelStroke() {
        peak = 0
        strokeAxis = .zero
        wristAim = .zero
        strokeVelocity = .zero
        strokeDuration = 0
        strokeSamples = 0
    }

    /// Integrate the first 56 ms, before the braking stroke. An isolated tap
    /// has less momentum than a purposeful flick with the same peak force.
    private mutating func flick(_ force: Double, direction: CGVector, push: SIMD3<Double>,
                                at time: Double, dt: Double) -> CGVector {
        if strokeDuration == 0 {
            guard time >= nextFlick, force >= 0.155, rearmed else { return .zero }
            strokeAxis = push
        }
        // Opposite physical impulses can project onto the same aim on Z.
        // Check the original 3D axis too, so a tap and its rebound cancel.
        let aligned = strokeVelocity.dx * direction.dx + strokeVelocity.dy * direction.dy >= 0
            && (strokeAxis * push).sum() >= 0
        if aligned && force > 0.09 {
            let interval = min(dt, 0.025, 0.056 - strokeDuration)
            strokeVelocity.dx += direction.dx * force * 9.81 * interval
            strokeVelocity.dy += direction.dy * force * 9.81 * interval
            strokeDuration += interval
            strokeSamples += 1
            peak = max(peak, force)
            if strokeDuration < 0.0559 { return .zero }
        }
        let speed = hypot(strokeVelocity.dx, strokeVelocity.dy)
        defer { cancelStroke() }
        guard speed > 0.029, strokeDuration >= 0.024, strokeSamples >= 2 else { return .zero }
        let sustained = speed / (strokeDuration * 9.81)
        guard sustained > peak * 0.35 else { return .zero }
        effort = 0.57 * min(peak, sustained * 1.48) + 0.78 * speed
        let raw = unit(0.09 + effort)
        // Leave a clear margin around both cut points even after projecting
        // onto a diagonal or transmitting through multiplayer coordinates.
        let power = raw < 0.44 ? min(0.405, raw) : raw < 0.74 ? min(0.705, max(0.475, raw)) : max(0.775, raw)
        nextFlick = time + 0.18
        return CGVector(dx: strokeVelocity.dx * power / speed, dy: strokeVelocity.dy * power / speed)
    }

    private func unit(_ value: Double) -> Double { min(1, max(0, value)) }
}

/// A separate, non-playing session. Three separated strokes estimate a
/// comfortable dash. Only the rounded multiplier can be saved by the user.
struct MotionFit {
    enum Message { case steady, ready, relax, softer, quicker, repeatSet, tryOut }
    private var capture = GripCapture(duration: 0.64)
    private var filter = MotionFilter()
    private var time = 0.0
    private var quiet = 0.0
    private var waitUntil = 0.0
    private var efforts = [Double]()
    private(set) var pose: SIMD3<Double>?
    private(set) var message = Message.steady
    private(set) var gain = 0.0
    private(set) var lastPower = 0.0
    private(set) var meter = 0.0
    private(set) var lean = CGVector.zero
    var count: Int { efforts.count }
    var measuring: Bool { gain == 0 }

    /// Returns the measured strength for tactile acknowledgement during
    /// the final try-out only. Haptics cannot contaminate the sample set.
    @discardableResult
    mutating func read(_ frame: MotionReading, gentle: Bool = false,
                       oneHand: Bool = false, sensitivity: Double = 1) -> Double {
        guard frame.valid, frame.time > time else { return 0 }
        let t = frame.time, dt = t - time
        time = t
        if pose == nil {
            pose = capture.read(frame)
            meter = capture.progress
            if let pose {
                filter.center(pose, at: time)
                message = .ready
                meter = 0
            }
            return 0
        }
        let reading = filter.sample(at: t, gravity: frame.gravity, rotation: frame.rotation,
                                    acceleration: frame.acceleration, sensitivity: sensitivity,
                                    gentle: !measuring && gentle, oneHand: oneHand,
                                    personalGain: measuring ? 2.15 : gain)
        lean = reading.tilt
        let power = hypot(reading.impulse.dx, reading.impulse.dy)
        if !measuring {
            if power > 0 { lastPower = power; meter = power }
            return power
        }
        meter = max(reading.shake, meter - dt * 2)
        if message != .ready {
            quiet = frame.quiet && dt <= 0.115 ? quiet + dt : 0
            if t > waitUntil && quiet >= 0.26 {
                message = .ready
                quiet = 0
            }
            return 0
        }
        guard power > 0 else { return 0 }
        let effort = filter.effort
        waitUntil = t + 0.88
        // Even the maximum gain must turn an accepted sample into a dash.
        if effort < 0.135 { message = .quicker; return 0 }
        if effort > 0.78 { message = .softer; return 0 }
        efforts.append(effort)
        message = .relax
        waitUntil = t + 0.42
        guard count == 3 else { return 0 }

        let sorted = efforts.sorted()
        let median = sorted[1]
        // Ignore one extreme value but ask for a repeat if none agree.
        if min(median - sorted[0], sorted[2] - median) > median * 0.36 {
            efforts.removeAll()
            message = .repeatSet
            waitUntil = t + 1.35
            return 0
        }
        gain = (min(3.25, max(0.6, 0.49 / median)) * 100).rounded() / 100
        message = .tryOut
        meter = 0
        return 0
    }
}

#if os(iOS)
/// Called on the game’s main thread. Both sensor vectors use portrait, y-up coordinates.
final class MotionFeedback {
    private let motion = CMMotionManager()
    private var running = false
    private var filter = MotionFilter()
    var beast = 0
    var sensitivity: Double = 1
    var shakeSensitivity = UserDefaults.standard.object(forKey: "motion.shake") as? Double ?? 1
    var hapticStrength = UserDefaults.standard.object(forKey: "motion.strength") as? Double ?? 1
    var gentle = UserDefaults.standard.bool(forKey: "motion.gentle")
    var oneHand = UserDefaults.standard.bool(forKey: "motion.oneHand")
    var personalGain: Double = UserDefaults.standard.bool(forKey: "motion.disableFit")
        ? 0 : UserDefaults.standard.double(forKey: "motion.fit")
    private var grip: GripCapture?
    private var calibratingSince = 0.0
    private var previewing = false
    var available: Bool { motion.isDeviceMotionAvailable }
    var hapticsEnabled = true {
        didSet {
            guard hapticsEnabled != oldValue else { return }
            if hapticsEnabled { prepareEngine() } else { stopEngine() }
        }
    }

    func start() {
        guard !running else { return }
        running = true
        if available {
            motion.deviceMotionUpdateInterval = 1 / 100
            motion.startDeviceMotionUpdates(using: .xArbitraryZVertical)
        }
        calibrate()
        prepareEngine()
    }

    func beginPreview() {
        previewing = true
        prepareEngine()
    }

    func endPreview() {
        previewing = false
        cancelPreviewCue()
        if !running { stopEngine() }
    }

    func endTracking() {
        running = false
        motion.stopDeviceMotionUpdates()
        calibrate()
        if !previewing { stopEngine() }
    }

    func stop() {
        running = false
        previewing = false
        motion.stopDeviceMotionUpdates()
        calibrate()
        stopEngine()
    }

    func calibrate() {
        // Reject a stale pre-pause reading and average a short, quiet window.
        cancelPreviewCue()
        filter = MotionFilter()
        grip = GripCapture()
        calibratingSince = now
        nextEdge = 0
        nextDanger = 0
        nextTreasure = 0
        nextCombo = 0
        nextGlide = 0
        nextImpact = 0
        nextDig = 0
        nextExtract = 0
        lastDig = 0
        digMaterial = -1
        rollStep = 0
        scrapeStep = 0
    }

    func reading() -> MotionReading? {
        guard running, let reading = motion.deviceMotion,
              reading.timestamp >= calibratingSince, now - reading.timestamp < 0.18 else { return nil }
        let g = reading.gravity, w = reading.rotationRate, a = reading.userAcceleration
        return MotionReading(time: reading.timestamp, gravity: SIMD3(g.x, g.y, g.z),
                             rotation: SIMD3(w.x, w.y, w.z), acceleration: SIMD3(a.x, a.y, a.z))
    }

    func sample() -> (tilt: CGVector, impulse: CGVector, shake: Double) {
        guard let frame = reading(), frame.valid else { return (.zero, .zero, 0) }
        if grip != nil {
            // Keep matches playable when a user is already moving at launch.
            if let rest = grip?.read(frame) {
                filter.center(rest, at: frame.time)
                grip = nil
            } else if frame.time - calibratingSince > 0.83 {
                filter.center(frame.gravity, at: frame.time)
                grip = nil
            }
            return (.zero, .zero, 0)
        }
        return filter.sample(at: frame.time, gravity: frame.gravity, rotation: frame.rotation,
                             acceleration: frame.acceleration, sensitivity: sensitivity,
                             shakeSensitivity: shakeSensitivity, gentle: gentle,
                             oneHand: oneHand, personalGain: personalGain)
    }

    private func unit(_ value: Double) -> Double { min(1, max(0, value)) }

    // MARK: - Haptics

    let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var engine: CHHapticEngine?
    private var ready = false
    private var retryAfter = 0.0
    private var nextImpact = 0.0
    private var nextDig = 0.0
    private var lastDig = 0.0
    private var digMaterial = -1
    private var excavation: CHHapticPatternPlayer?
    private var previewPlayer: CHHapticPatternPlayer?
    private var audition = false
    private var generation: UInt = 0
    private var nextExtract = 0.0
    private var nextGlide = 0.0
    private var nextEdge = 0.0
    private var nextDanger = 0.0
    private var nextTreasure = 0.0
    private var nextCombo = 0.0
    private var rollStep = 0
    private var scrapeStep = 0
    private var now: Double { ProcessInfo.processInfo.systemUptime }

    private func prepareEngine() {
        guard running || previewing, hapticsEnabled, supportsHaptics, engine == nil, now >= retryAfter else { return }
        do {
            let newEngine = try CHHapticEngine()
            newEngine.playsHapticsOnly = true
            newEngine.isAutoShutdownEnabled = true
            engine = newEngine
            let recover = { [weak self, weak newEngine] in
                DispatchQueue.main.async {
                    guard let self, let newEngine, self.engine === newEngine else { return }
                    self.stopEngine()
                    self.retryAfter = self.now + 0.5
                }
            }
            newEngine.resetHandler = recover
            newEngine.stoppedHandler = { _ in recover() }
            newEngine.start { [weak self, weak newEngine] error in
                DispatchQueue.main.async {
                    guard let self, let newEngine, self.engine === newEngine else { return }
                    if error == nil {
                        self.ready = true
                    } else {
                        self.stopEngine()
                        self.retryAfter = self.now + 2
                    }
                }
            }
        } catch {
            retryAfter = now + 2
        }
    }

    private func stopEngine() {
        ready = false
        cancelPreviewCue()
        excavation = nil
        engine?.stop(completionHandler: nil)
        engine = nil
    }

    private typealias Beat = (time: Double, intensity: Double, sharpness: Double)

    /// A soft continuous body underneath the instantaneous contacts.
    private struct Texture {
        let duration: Double
        let intensity: Double
        let sharpness: Double
        let attack: Double
        let release: Double

        func event(gain: Double) -> CHHapticEvent {
            let parameters = [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity * gain)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
                CHHapticEventParameter(parameterID: .attackTime, value: Float(attack)),
                CHHapticEventParameter(parameterID: .releaseTime, value: Float(release))
            ]
            return CHHapticEvent(eventType: .hapticContinuous, parameters: parameters,
                                 relativeTime: 0, duration: duration)
        }
    }

    private func play(_ beats: [Beat], _ body: Texture? = nil, digging: Bool = false) {
        let gain = unit(hapticStrength)
        guard hapticsEnabled, gain > 0, let first = beats.first else { return }
        prepareEngine()
        if ready, let engine {
            do {
                var events = beats.map { beat in
                    CHHapticEvent(eventType: .hapticTransient, parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(beat.intensity * gain)),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(beat.sharpness))
                    ], relativeTime: beat.time)
                }
                if let body { events.append(body.event(gain: gain)) }
                let pattern = try CHHapticPattern(events: events, parameters: [])
                let player = try engine.makePlayer(with: pattern)
                if audition { previewPlayer = player }
                else if digging {
                    try? excavation?.stop(atTime: CHHapticTimeImmediate)
                    excavation = player
                }
                try player.start(atTime: CHHapticTimeImmediate)
                return
            } catch {
                stopEngine()
                retryAfter = now + 1
            }
        }
        let firstForce = first.intensity * gain
        let style: UIImpactFeedbackGenerator.FeedbackStyle = firstForce > 0.68 ? .heavy : .light
        UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: firstForce)
        // Preserve the timing of the most important cue while Core Haptics restarts.
        if digging && first.intensity == 1 {
            let id = generation
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.126) { [weak self] in
                guard let self, id == self.generation, self.running || self.previewing, self.hapticsEnabled else { return }
                UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: firstForce)
            }
        }
    }

    func impact(_ power: Double) {
        let t = now
        guard t >= nextImpact else { return }
        let p = unit(power)
        nextImpact = t + 0.055
        nextGlide = t + 0.22
        // Softer contacts compress longer. Hard hits rebound faster and tumble.
        let bounce = 0.097 - 0.050 * p
        var beats: [Beat] = [(0, 0.2 + 0.8 * p, 0.17 + 0.81 * p)]
        if p > 0.23 { beats.append((bounce, 0.15 + 0.43 * p, 0.24)) }
        if p > 0.69 {
            beats.append((bounce + 0.053, 0.38 * p, 0.55))
            beats.append((bounce + 0.089, 0.21 * p, 0.31))
        }
        let body = Texture(duration: 0.022 + 0.052 * p, intensity: 0.11 + 0.58 * p,
                           sharpness: 0.08, attack: 0, release: 0.12)
        play(beats, body)
    }

    func metal(_ power: Double) {
        guard now >= nextImpact else { return }
        nextImpact = now+0.085
        nextGlide = now+0.17
        let p = unit(power)
        play([(0, 0.32+0.65*p, 1), (0.024, 0.28+0.46*p, 0.84),
              (0.066, 0.11+0.23*p, 0.76), (0.107, 0.12*p, 0.58)],
             Texture(duration:0.046,intensity:p*0.44,sharpness:0.62,attack:0,release:0.1))
    }

    func glass(_ power: Double) {
        let t = now
        guard t >= nextImpact else { return }
        nextImpact = t + 0.095
        nextGlide = t + 0.24
        let p = 0.27 + 0.69 * unit(power)
        // Unlike the continuous steel ring, glass breaks into dry, scattered taps.
        play([(0, p, 1), (0.021, p * 0.42, 0.77), (0.059, p * 0.61, 0.98),
              (0.114, p * 0.31, 0.88), (0.17, p * 0.16, 0.7)])
    }

    func dash(_ power: Double) {
        let p = unit(power)
        nextGlide = now + 0.23
        if p < 0.44 {
            play([(0, 0.13 + 0.44 * p, 0.23), (0.086, 0.18 + 0.51 * p, 0.69)])
            return
        }
        let end = 0.05 + p * 0.055
        let push = 0.21 + 0.52 * p, landing = 0.28 + 0.68 * p
        var beats: [Beat]
        let softness: Double
        switch beast {
        case 1: // Frog: compression, leap, splash.
            beats = [(0, push, 0.11), (end + 0.032, landing, 0.46), (end + 0.067, push * 0.4, 0.61)]
            softness = 0.12
        case 2: // Rabbit: a pair of hind feet.
            beats = [(0, push, 0.47), (0.035, push * 0.84, 0.64), (end + 0.038, landing, 0.9)]
            softness = 0.61
        case 3: // Chick: quick wing beats.
            beats = [(0, push * 0.7, 0.81), (0.025, push, 0.91), (0.05, push, 1), (end + 0.03, landing, 0.92)]
            softness = 0.84
        case 4: // Axolotl: a long, low ripple.
            beats = [(0, push * 0.58, 0.04), (end, landing, 0.3), (end + 0.061, push * 0.46, 0.19)]
            softness = 0.06
        case 5: // Bear: low thump with a heavy aftershock.
            beats = [(0, landing, 0.23), (end, push, 0.11), (end + 0.039, push * 0.53, 0.19)]
            softness = 0.18
        default:
            beats = [(0, push, 0.31), (end, landing, 0.76)]
            softness = 0.44
        }
        if p >= 0.74 { beats.append((end + 0.105, 0.49, 0.98)) }
        let body = Texture(duration: end + (beast == 4 ? 0.063 : 0), intensity: push * (beast == 5 ? 1 : 0.75),
                           sharpness: softness, attack: beast == 5 ? 0 : 0.14, release: 0.075)
        play(beats, body)
    }

    func combo(_ n: Int) {
        let t = now
        guard t >= nextCombo, n > 0 else { return }
        nextCombo = t + 0.145
        nextGlide = t + 0.28
        let level = min(1, Double(n - 1) / 7)
        let spacing = 0.054 - 0.026 * level
        let push = 0.31 + 0.42 * level
        var beats: [Beat] = [(0, push * 0.7, 0.28 + level * 0.31),
                             (spacing, push, 0.61 + level * 0.39)]
        if n.isMultiple(of: 5) { beats.append((spacing * 2.5, 0.79, 1)) }
        play(beats)
    }

    func brake() {
        nextGlide = now + 0.32
        play([(0, 0.69, 0.79), (0.027, 0.5, 0.56), (0.072, 0.32, 0.32), (0.147, 0.58, 0.1)],
             Texture(duration: 0.105, intensity: 0.32, sharpness: 0.29, attack: 0, release: 0.05))
    }

    func overdrive() {
        nextGlide = now + 0.45
        play([(0, 0.46, 0.15), (0.089, 0.58, 0.39), (0.153, 0.73, 0.56),
              (0.197, 0.89, 0.72), (0.23, 1, 1), (0.322, 0.53, 0.21)],
             Texture(duration: 0.234, intensity: 0.57, sharpness: 0.44, attack: 0.28, release: 0.16))
    }

    func extract(_ progress: Double) {
        let t = now, p = unit(progress)
        guard t >= nextExtract else { return }
        nextGlide = t + 0.25
        // Called at 8 Hz. Leave quarter- and half-beat gaps early on.
        nextExtract = t + (p < 0.34 ? 0.32 : p < 0.67 ? 0.19 : 0.085)
        let power = 0.2 + 0.63 * p
        var beats: [Beat] = [(0, power, 0.21 + 0.68 * p)]
        if p > 0.8 { beats.append((0.056, 0.55 * p, 0.96)) }
        play(beats, Texture(duration: 0.045, intensity: 0.08 + 0.3 * p,
                            sharpness: 0.12, attack: 0.04, release: 0.06))
    }

    func glide(_ speed: Double, grating: Bool = false) {
        guard hapticsEnabled, running, speed > 0.33, now >= nextGlide else { return }
        let s = unit(speed)
        let rest = gentle || oneHand ? filter.activity : 0
        if grating {
            nextGlide = now + 0.145 + rest * 0.125
            let step = 0.055 - 0.031 * s
            play([(0, 0.19 + 0.19 * s, 0.63), (step, 0.15 + 0.15 * s, 0.53), (step * 2, 0.12 + 0.12 * s, 0.73)])
            return
        }
        rollStep = (rollStep + 1) % 4
        let interval = 0.38 - 0.22 * s + 0.22 * rest
        let pressure = (0.09 + 0.17 * s) * (1 - 0.45 * rest)
        nextGlide = now + interval + (rollStep == 3 ? 0.12 : 0)
        switch beast {
        case 1:
            nextGlide += 0.13
            play([(0, pressure * 0.6, 0.12), (0.108, pressure * 1.27, 0.31)])
        case 2:
            play([(0, pressure, 0.48), (0.051, pressure * 0.9, 0.72)])
        case 3:
            play([(0, pressure * 0.78, 0.68), (0.03, pressure * 0.64, 0.88), (0.06, pressure * 0.51, 0.99)])
        case 4:
            nextGlide += 0.09
            play([(0, pressure * 0.52, 0.13)], Texture(duration: 0.073, intensity: pressure * 0.86,
                                                       sharpness: 0.12, attack: 0.13, release: 0.1))
        case 5:
            nextGlide += 0.094
            play([(0, pressure * 1.47, 0.14)], Texture(duration: 0.033, intensity: pressure,
                                                       sharpness: 0.04, attack: 0, release: 0.06))
        default:
            play([(0, pressure, rollStep % 2 == 0 ? 0.18 : 0.44)])
        }
    }

    func digPulse(_ proximity: Double) { digPulse(proximity, material: 0) }

    func digPulse(_ proximity: Double, material: Int) {
        let t = now, p = unit(proximity)
        let ready = p >= 0.95
        guard t >= nextDig || (ready && lastDig < 0.95) || material != digMaterial else { return }
        nextGlide = t + 0.3
        nextDig = t + (ready ? 0.32 : 0.34 - 0.195 * p)
        lastDig = p
        digMaterial = material
        if ready {
            // Cut off the current scrape so the stop signal is unambiguous.
            play([(0, 1, 0.99), (0.126, 0.98, 0.98)], digging: true)
            return
        }
        scrapeStep = (scrapeStep + 1) % 3
        let grain = Double(scrapeStep) * 0.049
        let force = 0.22 + 0.54 * p
        switch material {
        case 1: // Loose gravel, uneven grains.
            play([(0, force, 0.46), (0.023 + grain * 0.12, force * 0.52, 0.69),
                  (0.071 - grain * 0.11, force * 0.74, 0.57)], digging: true)
        case 2: // A hard metal face with a fading ring.
            play([(0, force, 1), (0.028, force * 0.55, 0.83), (0.049, force * 0.31, 0.66)],
                 Texture(duration: 0.041, intensity: force * 0.57, sharpness: 0.71,
                         attack: 0, release: 0.1), digging: true)
        case 3: // Crystal pings climb in brightness.
            play([(0, force * 0.41, 0.63), (0.044, force * 0.67, 0.8),
                  (0.078, force, 1)], digging: true)
        case 4: // Heartbeat, soft and asymmetric, distinct from the sharp goal.
            nextDig += 0.046
            play([(0, force, 0.05), (0.064, force * 0.54, 0.14)],
                 Texture(duration: 0.082, intensity: force * 0.54, sharpness: 0.02,
                         attack: 0.03, release: 0.12), digging: true)
        default:
            play([(0, force, 0.14 + grain)],
                 Texture(duration: 0.064 + 0.019 * p, intensity: force * 0.73, sharpness: 0.14 + grain,
                         attack: 0.04, release: 0.09), digging: true)
        }
    }

    /// Low, widely spaced pulses get closer together near the edge.
    func edge(_ proximity: Double) {
        let p = unit(proximity), t = now
        guard p > 0.025, t >= nextEdge, t >= nextImpact, t >= nextDig else { return }
        nextEdge = t + 0.86 - 0.58 * p
        nextGlide = t + 0.21
        let power = 0.21 + 0.55 * p
        play([(0, power, 0.12)],
             Texture(duration: 0.066 + 0.035 * p, intensity: power * 0.64, sharpness: 0.08,
                     attack: 0.07, release: 0.15))
    }

    func danger() {
        let t = now
        guard t >= nextDanger, t >= nextDig else { return }
        nextDanger = t + 1.1
        nextGlide = t + 0.51
        nextEdge = t + 0.6
        play([(0, 0.91, 0.87), (0.08, 0.75, 0.87), (0.16, 0.89, 0.84), (0.32, 0.52, 0.13)],
             Texture(duration: 0.18, intensity: 0.48, sharpness: 0.26, attack: 0.01, release: 0.16))
    }

    func treasure() {
        let t = now
        guard t >= nextTreasure else { return }
        nextTreasure = t + 0.52
        nextGlide = t + 0.49
        try? excavation?.stop(atTime: CHHapticTimeImmediate)
        excavation = nil
        play([(0, 0.32, 0.16), (0.106, 0.51, 0.4), (0.179, 0.71, 0.68),
              (0.23, 0.96, 0.93), (0.28, 0.5, 1), (0.393, 0.34, 0.84)],
             Texture(duration: 0.205, intensity: 0.39, sharpness: 0.35, attack: 0.31, release: 0.15))
    }

    enum Preview: Int, CaseIterable {
        case soil, gravel, metal, crystal, heartbeat, stop, edge, danger, treasure
        case hop, dash, slam, impact, glass, combo
    }

    private func cancelPreviewCue() {
        generation &+= 1
        try? previewPlayer?.stop(atTime: CHHapticTimeImmediate)
        previewPlayer = nil
    }

    func preview(_ cue: Preview) {
        guard previewing, !running else { return }
        cancelPreviewCue()
        audition = true
        defer { audition = false }
        nextDig = 0
        nextCombo = 0
        nextDanger = 0
        nextTreasure = 0
        nextImpact = 0
        nextEdge = 0
        switch cue {
        case .edge: edge(0.87)
        case .danger: danger()
        case .treasure: treasure()
        case .stop: digPulse(1, material: 0)
        case .hop: dash(0.29)
        case .dash: dash(0.58)
        case .slam: dash(0.88)
        case .impact: impact(0.86)
        case .glass: glass(0.79)
        case .combo: combo(5)
        case .soil, .gravel, .metal, .crystal, .heartbeat: digPulse(0.79, material: cue.rawValue)
        }
    }

    func success() {
        try? excavation?.stop(atTime: CHHapticTimeImmediate)
        excavation = nil
        nextGlide = now + 0.38
        play([(0, 0.41, 0.32), (0.065, 0.54, 0.6), (0.13, 0.74, 0.79),
              (0.205, 1, 0.99), (0.3, 0.32, 0.67)],
             Texture(duration: 0.185, intensity: 0.33, sharpness: 0.51, attack: 0.28, release: 0.1))
    }

    func lost() {
        nextGlide = now + 0.42
        play([(0, 1, 0.44), (0.115, 0.76, 0.18), (0.24, 0.46, 0.05), (0.32, 0.22, 0.02)],
             Texture(duration: 0.16, intensity: 0.53, sharpness: 0.04, attack: 0, release: 0.23))
    }

    func click(suppressInput: Bool = true) {
        if running && suppressInput { filter.suppressTap(at: now) }
        play([(0, 0.37, 0.76)])
    }
}
#endif
