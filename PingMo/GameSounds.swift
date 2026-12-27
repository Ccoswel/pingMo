import Foundation
#if os(iOS)
import AVFoundation
#endif

final class GameSounds {
    nonisolated enum Cue: CaseIterable, Sendable {
        case click, enter, bonk, crash, dig, treasure, drop, splash, win, dash, boost, clang
        case brake, overdrive, extract, pulse, gate, glass, event, stop, combo
    }

    #if os(iOS)
    private let mixer = GameMixer()
    private var area = 0
    var beast: Int = 0 {
        didSet {
            guard oldValue != beast else { return }
            mixer.perform { [beast] in $0.selectBeast(beast) }
        }
    }
    var musicEnabled = true {
        didSet {
            guard oldValue != musicEnabled else { return }
            mixer.perform { [musicEnabled] in
                $0.musicEnabled = musicEnabled
                $0.reconcile()
            }
        }
    }
    var enabled = true {
        didSet {
            guard oldValue != enabled else { return }
            mixer.perform { [enabled] in
                $0.effectsEnabled = enabled
                $0.reconcile()
            }
        }
    }

    func setMusic(active: Bool, playing: Bool) {
        mixer.perform {
            $0.foreground = active
            $0.arena = playing
            $0.reconcile()
        }
    }

    func district(_ index: Int) {
        let target = min(6, max(0, index))
        guard area != target else { return }
        area = target
        mixer.perform {
            $0.district = target
            $0.reconcile()
        }
    }

    func play(_ cue: Cue) {
        mixer.perform { $0.play(cue) }
    }
    #endif

    nonisolated private static let rate = 24_000

    nonisolated static func wave(_ cue: Cue, beast: Int = 0) -> Data {
        let hz = Double(rate)
        var mix = [Double]()
        var seed: UInt32 = 73

        // Only motion effects shift register. Interface cues and music stay put.
        let movement = cue == .dash || cue == .boost || cue == .brake || cue == .overdrive
        let character = min(5, max(0, beast))
        let pitch = movement ? [1.0, 0.67, 1.19, 1.47, 0.86, 0.54][character] : 1.0

        // Rounded pulse wave with an optional pitch glide and filtered noise.
        func note(_ start: Double, _ end: Double, _ duration: Double, _ volume: Double,
                  at offset: Double = 0, grit: Double = 0) {
            let first = Int(offset * hz)
            let count = Int(duration * hz)
            if first + count > mix.count {
                mix.append(contentsOf: repeatElement(0, count: first + count - mix.count))
            }
            var phase = 0.0
            var noise = 0.0
            for i in 0..<count {
                let u = Double(i) / Double(count)
                let remaining = (1 - u) * (1 - u)
                let frequency = end + (start - end) * remaining
                phase += 2 * .pi * frequency * pitch / hz
                let body = sin(phase) + 0.20 * sin(3 * phase) + 0.065 * sin(5 * phase)
                seed = 1_664_525 &* seed &+ 1_013_904_223
                noise += 0.36 * (Double(seed) / Double(UInt32.max) * 2 - 1 - noise)
                let attack = min(1, Double(i) / (hz * 0.003))
                let envelope = attack * (1 - u) * (1 - 0.55 * u)
                mix[first + i] += volume * envelope * (body * (1 - grit) + 1.7 * grit * noise)
            }
        }

        switch cue {
        case .click:
            note(740, 880, 0.056, 0.33)
        case .enter:
            note(392, 440, 0.14, 0.39)
            note(523, 523, 0.16, 0.42, at: 0.066)
            note(659, 784, 0.21, 0.43, at: 0.14)
        case .bonk:
            note(380, 152, 0.105, 0.53)
            note(225, 300, 0.065, 0.19, at: 0.049)
        case .clang:
            note(1160, 933, 0.123, 0.31, grit:0.21)
            note(1720, 1390, 0.111, 0.18, at:0.018)
            note(360, 240, 0.15, 0.26)
        case .crash:
            note(320, 73, 0.18, 0.73, grit: 0.24)
            note(167, 92, 0.135, 0.38, at: 0.05)
        case .dash:
            note(210, 660, 0.107, 0.35, grit: 0.15)
            note(440, 880, 0.082, 0.15, at: 0.044)
        case .boost:
            note(164, 494, 0.148, 0.47, grit: 0.29)
            note(330, 880, 0.165, 0.34, at: 0.035)
            note(988, 1319, 0.11, 0.24, at: 0.105)
        case .brake:
            note(554, 110, 0.15, 0.44, grit: 0.35)
            note(217, 115, 0.079, 0.34, at: 0.125)
        case .overdrive:
            for (i, frequency) in [220.0, 330, 440, 554, 660, 880].enumerated() {
                note(frequency * 0.93, frequency, 0.14, 0.29, at: Double(i) * 0.042)
            }
            note(196, 587, 0.35, 0.42, grit: 0.16)
            note(1109, 1109, 0.28, 0.31, at: 0.255)
        case .extract:
            note(330, 659, 0.12, 0.34)
            note(659, 988, 0.17, 0.28, at: 0.065)
            note(1319, 1319, 0.24, 0.22, at: 0.16)
        case .stop:
            // Mirror the 126 ms spacing of the two-tap digging cue.
            note(880, 987, 0.073, 0.46)
            note(880, 987, 0.073, 0.46, at: 0.126)
        case .pulse:
            note(156, 95, 0.088, 0.49)
            note(272, 177, 0.075, 0.31, at: 0.069)
        case .gate:
            note(220, 440, 0.32, 0.37)
            note(329, 659, 0.31, 0.34, at: 0.045)
            note(440, 880, 0.29, 0.28, at: 0.09)
        case .glass:
            note(1760, 1397, 0.164, 0.3, grit: 0.26)
            note(2093, 1661, 0.155, 0.19, at: 0.039)
            note(1320, 1109, 0.165, 0.22, at: 0.067)
            note(988, 740, 0.17, 0.18, at: 0.104)
        case .combo:
            note(554, 659, 0.064, 0.28)
            note(831, 880, 0.061, 0.27, at: 0.036)
            note(1109, 1319, 0.104, 0.29, at: 0.072)
        case .event:
            note(740, 740, 0.132, 0.34)
            note(988, 988, 0.132, 0.32, at: 0.118)
            note(740, 740, 0.095, 0.31, at: 0.236)
            note(1109, 1109, 0.268, 0.38, at: 0.32)
        case .dig:
            note(225, 123, 0.066, 0.29, grit: 0.61)
        case .treasure:
            note(659, 659, 0.13, 0.37)
            note(784, 784, 0.15, 0.38, at: 0.063)
            note(1047, 1047, 0.29, 0.42, at: 0.13)
            note(1319, 1319, 0.22, 0.18, at: 0.14)
        case .drop:
            note(784, 523, 0.118, 0.35)
            note(523, 330, 0.18, 0.37, at: 0.091)
        case .splash:
            note(330, 82, 0.32, 0.58, grit: 0.65)
            note(175, 440, 0.12, 0.33, at: 0.09)
            note(330, 659, 0.15, 0.25, at: 0.187)
        case .win:
            for (i, f) in [392.0, 523, 659, 784].enumerated() {
                note(f, f, 0.195, 0.4, at: 0.087 * Double(i))
            }
            note(1047, 1047, 0.42, 0.36, at: 0.39)
            note(659, 659, 0.42, 0.24, at: 0.39)
            note(523, 523, 0.42, 0.19, at: 0.39)
        }

        if cue == .dash || cue == .boost {
            // Each character has a short, recognisable finish to its movement.
            let t = cue == .dash ? 0.071 : 0.137
            switch character {
            case 1:
                note(690, 226, 0.127, 0.29, at: t, grit: 0.22)
            case 2:
                note(660, 784, 0.067, 0.21, at: t)
                note(784, 988, 0.072, 0.22, at: t + 0.057)
            case 3:
                for i in 0..<3 { note(635, 908, 0.045, 0.16, at: t + Double(i) * 0.036) }
            case 4:
                note(387, 1018, 0.149, 0.20, at: t)
                note(920, 543, 0.133, 0.16, at: t + 0.049)
            case 5:
                note(404, 162, 0.168, 0.49, at: t, grit: 0.26)
            default:
                note(835, 1110, 0.078, 0.12, at: t)
            }
        }
        return pcm(mix)
    }

    /// All seven original scores share a clock and related keys. The melody,
    /// drums and combat ostinato wrap on exactly the same sixteenth note.
    nonisolated static func compose(_ index: Int) -> [Data] {
        let area = min(6, max(0, index))
        let step = rate / 8
        let frames = (area == 0 ? 16 : 8) * 16 * step
        let hz = Double(rate)
        var synth = [Double](repeating: 0, count: frames)
        var rhythm = [Double](repeating: 0, count: frames)
        var combat = [Double](repeating: 0, count: frames)
        enum Voice { case lead, arp, pad, bass, chase }

        func tone(_ voice: Voice, _ midi: Int, _ start: Int, _ steps: Double, _ gain: Double) {
            let frequency = 440 * pow(2.0, Double(midi - 69) / 12)
            let increment = 2 * Double.pi * frequency / hz
            let count = Int(steps * Double(step))
            let first = start * step
            let onset = voice == .pad ? 0.092 : 0.006
            let release = voice == .pad ? 0.26 : 0.042
            for i in 0..<count {
                let phase = Double(i) * increment
                let time = Double(i) / hz
                let attack = min(1, time / onset)
                let tail = min(1, Double(count - i) / (hz * release))
                let amplitude = gain * attack * tail
                let j = (first + i) % frames
                switch voice {
                case .lead:
                    let angle = phase + min(time, 0.25) * 0.65 * sin(32 * time)
                    let sound: Double
                    switch area {
                    case 1: // Short picked strings
                        sound = sin(phase + 0.82 * sin(2 * phase) * exp(-22 * time)) * exp(-3 * time)
                    case 2: // Radio call with a slow fifth
                        sound = 0.78 * sin(angle) + 0.25 * sin(angle * 1.5)
                    case 3: // Glass mallet
                        sound = (sin(phase) + 0.34 * sin(phase * 3.01)) * exp(-2.6 * time)
                    case 4: // Bright pulse
                        sound = sin(angle) + 0.22 * sin(2 * angle) + 0.28 * sin(3 * angle)
                    case 5: // Breath and soft octave
                        sound = 0.85 * sin(angle) + 0.19 * sin(angle * 2.004)
                    case 6: // Metallic FM reed
                        sound = sin(phase + 1.15 * sin(phase * 2) * exp(-4.8 * time))
                    default:
                        sound = sin(angle) + 0.23 * sin(3 * angle) + 0.085 * sin(5 * angle)
                    }
                    synth[j] += amplitude * sound * (0.73 + 0.27 * exp(-time * 12))
                case .chase:
                    let growl = sin(phase + 0.72 * sin(2 * phase)) + 0.29 * sin(phase * 2)
                    combat[j] += amplitude * growl * exp(-4 * time)
                case .arp:
                    let chime = sin(phase) + 0.24 * sin(phase * 2.01)
                    synth[j] += amplitude * chime * exp(-time * 10)
                case .pad:
                    let chorus = sin(phase * 0.997) + sin(phase * 1.003)
                    let pump = min(1, 0.43 + Double(j % (step * 4)) / (hz * 0.17))
                    synth[j] += amplitude * chorus * pump
                case .bass:
                    let edge = 0.31 * sin(2 * phase) + 0.17 * sin(3 * phase)
                    rhythm[j] += amplitude * (sin(phase) + edge) * (0.71 + 0.29 * exp(-12 * time))
                }
            }
        }

        // Bass root, then four upper chord tones. The middle eight lift before
        // the opening motif returns with an octave answer.
        let d = [38, 62, 66, 69, 73], e = [40, 64, 68, 71, 73]
        let cs = [37, 61, 64, 68, 71], fs = [42, 61, 64, 66, 69]
        let bm = [35, 62, 66, 69, 71], a = [33, 61, 64, 68, 69]
        let chords: [[Int]]
        let melody: [[(Int, Int, Double)]]
        let bassSteps: [Int], kickSteps: [Int], arpSteps: [Int]
        // Each tuple is a sixteenth-note offset, MIDI pitch, and note length.
        switch area {
        case 1: // 地下黑市 · Lantern Hop
            chords = [a, d, e, fs, a, d, bm, e]
            bassSteps = [0, 3, 6, 10, 12, 15]
            kickSteps = [0, 6, 10]
            arpSteps = [0, 3, 6, 9, 12, 14]
            melody = [
                [(0,76,1.8),(3,73,1.4),(6,69,2.9),(10,73,1.6),(12,76,2.1)],
                [(1,78,1.8),(4,81,3),(9,78,1.9),(12,74,2.4)],
                [(0,76,2.7),(4,71,1.3),(6,73,2.8),(10,71,1.8),(12,68,2.6)],
                [(0,69,3.7),(6,66,2.4),(10,69,1.6),(13,73,2.6)],
                [(0,76,1.6),(3,73,1.7),(6,69,2.7),(10,73,1.8),(12,81,3.4)],
                [(1,78,1.5),(4,74,2),(7,73,1.8),(10,69,3.4)],
                [(0,71,2),(3,74,1.7),(6,78,2.4),(10,76,1.7),(12,74,2.3)],
                [(0,73,1.7),(3,71,2.6),(8,68,2.8),(12,71,1.8),(14,73,1.8)]
            ]
        case 2: // 数据中心 · Shortwave
            chords = [fs, bm, d, cs, fs, a, d, e]
            bassSteps = [0, 6, 8, 11, 14]
            kickSteps = [0, 7, 10]
            arpSteps = [2, 6, 10, 14]
            melody = [
                [(0,66,4.7),(6,73,1.1),(8,73,1.2),(10,73,4.7)],
                [(0,71,3.8),(6,69,1.6),(8,66,5.8)],
                [(2,69,2.7),(6,74,1.2),(8,74,1.2),(10,78,3.8)],
                [(0,76,4.8),(6,73,4.5),(12,68,2.8)],
                [(0,66,3.3),(4,69,2),(7,73,2.7),(10,78,4.7)],
                [(2,76,2.6),(6,73,1.1),(8,73,1.2),(10,69,4.8)],
                [(0,74,4.8),(6,73,1.6),(8,69,3.7),(14,66,1.7)],
                [(0,68,2.5),(4,71,1.2),(6,71,1.2),(8,76,4.8),(14,68,1.7)]
            ]
        case 3: // 空中天台 · Afterimage
            chords = [d, cs, bm, a, d, e, fs, a]
            bassSteps = [0, 5, 10, 14]
            kickSteps = [0, 9]
            arpSteps = [1, 5, 9, 13]
            melody = [
                [(0,81,4.8),(6,78,2.8),(10,74,4.8)],
                [(2,76,4.6),(8,73,5.8)],
                [(0,78,4.7),(6,74,2.6),(10,71,4.7)],
                [(2,73,3.7),(7,71,1.8),(10,69,5.8)],
                [(0,74,4.8),(6,78,2.8),(10,81,4.8)],
                [(2,80,2.7),(6,76,3.6),(11,71,3.9)],
                [(0,73,3.8),(6,69,2.7),(10,66,4.8)],
                [(0,69,4.7),(6,73,2.7),(10,76,5.2)]
            ]
        case 4: // 传送工厂 · Parallel Lines
            chords = [e, fs, d, a, e, cs, d, e]
            bassSteps = [0, 2, 4, 6, 8, 11, 14]
            kickSteps = [0, 4, 8, 12]
            arpSteps = [0, 2, 4, 6, 8, 10, 12, 14]
            melody = [
                [(0,71,1.4),(2,73,1.4),(4,76,1.4),(6,80,2.3),(10,76,1.5),(12,71,2.9)],
                [(0,73,1.4),(2,76,1.4),(4,78,1.4),(6,81,2.3),(10,78,1.5),(12,73,2.9)],
                [(0,74,2.7),(4,73,1.3),(6,69,2.7),(10,66,1.5),(12,69,2.5)],
                [(0,73,3.6),(5,76,2.4),(8,81,3.6),(14,76,1.6)],
                [(0,80,1.5),(2,76,1.4),(4,71,1.4),(6,68,2.4),(10,71,1.5),(12,76,2.8)],
                [(0,73,1.5),(2,71,1.4),(4,68,1.4),(6,64,2.4),(10,68,1.5),(12,73,2.8)],
                [(0,74,3),(4,76,1.6),(6,78,2.6),(10,81,1.4),(12,78,2.6)],
                [(0,76,2.6),(4,73,1.5),(6,71,2.4),(10,68,4.2)]
            ]
        case 5: // 樱花庭院 · Float
            chords = [a, cs, d, e, fs, d, bm, a]
            bassSteps = [0, 4, 9, 12]
            kickSteps = [0, 8, 14]
            arpSteps = [0, 3, 6, 8, 11, 14]
            melody = [
                [(0,69,5.6),(7,73,3.9),(12,76,3.2)],
                [(0,80,6.4),(8,76,3.7),(13,73,2.8)],
                [(0,74,4.6),(6,73,2.6),(10,69,4.9)],
                [(0,71,6.8),(9,68,5.6)],
                [(0,69,4.7),(6,73,2.6),(10,78,4.9)],
                [(0,81,6.6),(8,78,3.7),(13,74,2.8)],
                [(0,71,4.6),(6,74,2.6),(10,78,4.7)],
                [(0,76,5.5),(7,73,3.9),(12,69,3.7)]
            ]
        case 6: // 能源核心 · Ratchet
            chords = [cs, fs, cs, bm, cs, d, e, fs]
            bassSteps = [0, 1, 4, 7, 8, 11, 12, 14]
            kickSteps = [0, 3, 8, 11]
            arpSteps = [1, 4, 7, 9, 12, 15]
            melody = [
                [(0,61,1.8),(3,68,1.1),(5,68,1.1),(8,71,2.3),(11,73,3.6)],
                [(0,69,2.5),(4,66,1.3),(7,66,2.3),(11,73,1.1),(13,69,1.2)],
                [(0,61,1.8),(3,68,1.1),(5,68,1.1),(8,73,2.4),(11,76,3.6)],
                [(0,74,2.5),(4,71,1.3),(7,66,2.3),(11,69,1.1),(13,71,1.3)],
                [(0,73,1.8),(3,71,1.1),(5,68,1.1),(8,64,2.4),(11,61,3.6)],
                [(0,62,2.5),(4,66,1.3),(7,69,2.3),(11,74,1.1),(13,73,1.3)],
                [(0,71,1.6),(3,68,1.2),(5,68,1.2),(8,76,2.3),(11,71,3.6)],
                [(0,69,2.6),(4,66,1.2),(7,61,2.3),(11,66,3.8)]
            ]
        default: // 霓虹商街 · Electric Orchard
            chords = [d, e, cs, fs, d, e, cs, fs, bm, cs, d, e, d, e, cs, a]
            bassSteps = [0, 3, 6, 8, 10, 14]
            kickSteps = [0, 4, 8, 12]
            arpSteps = [0, 2, 4, 6, 8, 10, 12, 14]
            melody = [
            [(0,73,2.7),(3,74,0.9),(4,76,3.4),(10,73,1.6),(12,69,2.8)],
            [(2,71,1.6),(4,73,2.8),(7,71,0.9),(8,68,3.5),(14,64,1.8)],
            [(0,68,2.7),(3,69,0.9),(4,71,3.2),(8,76,2.6),(12,73,3.2)],
            [(0,69,4.3),(6,68,1.7),(8,66,5.6)],
            [(0,73,2.7),(3,74,0.9),(4,76,3.5),(10,78,1.4),(12,81,2.9)],
            [(0,80,3.4),(5,76,2.2),(8,73,2.8),(12,71,2.7)],
            [(2,68,1.7),(4,71,1.5),(6,73,1.5),(9,76,3.3),(14,73,1.7)],
            [(0,78,3.1),(4,76,1.6),(6,73,1.5),(8,69,4.2)],
            [(2,66,2.6),(5,69,2.2),(8,74,5.7)],
            [(0,73,4.2),(6,68,1.5),(8,71,3.2),(12,73,2.9)],
            [(0,74,3.6),(5,76,1.8),(8,78,4.0),(14,81,1.6)],
            [(0,80,3.6),(4,78,1.4),(6,76,3.5),(12,71,1.6),(14,68,1.6)],
            [(0,73,2.7),(3,74,0.9),(4,76,3.4),(10,73,1.6),(12,69,2.8)],
            [(2,71,1.6),(4,73,2.8),(7,71,0.9),(8,76,3.1),(12,80,2.4)],
            [(0,76,2.7),(3,73,0.9),(4,71,3.2),(8,68,2.6),(12,64,2.8)],
            [(0,69,5.0),(7,71,0.9),(8,73,3.5),(14,69,1.4)]
            ]
        }

        var seed: UInt32 = 149
        enum Drum { case kick, snare, hat }
        func drum(_ drum: Drum, _ start: Int, _ volume: Double, chase: Bool = false) {
            let count = drum == .hat ? step / 2 : step * 2
            var last = 0.0
            for i in 0..<count {
                let t = Double(i) / hz
                seed = 1_664_525 &* seed &+ 1_013_904_223
                let noise = Double(seed) / Double(UInt32.max) * 2 - 1
                let value: Double
                switch drum {
                case .kick:
                    let cycles = 54 * t + 2.9 * (1 - exp(-48 * t))
                    value = sin(2 * .pi * cycles) * exp(-19 * t)
                case .snare:
                    value = noise * exp(-18 * t) + 0.46 * sin(1175 * t) * exp(-33 * t)
                case .hat:
                    value = (noise - last) * exp(-70 * t)
                }
                last = noise
                let j = (start * step + i) % frames
                if chase { combat[j] += volume * value }
                else { rhythm[j] += volume * value }
            }
        }
        for bar in chords.indices {
            let chord = chords[bar], base = bar * 16
            for pitch in chord.dropFirst() {
                tone(.pad, pitch - 12, base, 17.6, 0.027)
            }
            let figure = bar % 2 == 0 ? [1, 3, 2, 4, 1, 2, 3, 4] : [4, 2, 3, 1, 2, 4, 3, 2]
            for (i, offset) in arpSteps.enumerated() {
                tone(.arp, chord[figure[i]] + 12, base + offset, 1.94, i % 2 == 0 ? 0.075 : 0.112)
            }
            for (offset, pitch, length) in melody[bar] {
                tone(.lead, pitch, base + offset, length, area == 1 || area == 3 ? 0.29 : 0.22)
                tone(.lead, pitch, base + offset + 3, length, 0.046)
            }
            let root = chord[0]
            for (i, offset) in bassSteps.enumerated() {
                let higher = i % 3 == 1
                let span = (i + 1 == bassSteps.count ? 16 : bassSteps[i + 1]) - offset
                let duration = min(higher ? 1.32 : 2.44, Double(span) - 0.1)
                tone(.bass, root + (higher ? 12 : 0), base + offset, duration, 0.23)
            }
            // Keep the chase layer continuously in phase, even when inaudible.
            for offset in [0, 2, 3, 6, 8, 10, 11, 14, 15] {
                let pitch = offset == 6 || offset == 14 ? chord[2] : root + 12
                tone(.chase, pitch, base + offset, 0.88, offset % 2 == 0 ? 0.32 : 0.19)
            }
            for offset in [1, 5, 7, 9, 13, 15] { drum(.hat, base + offset, 0.11, chase: true) }
            drum(.snare, base + 7, 0.15, chase: true)
            drum(.snare, base + 13, 0.12, chase: true)
            for offset in kickSteps { drum(.kick, base + offset, 0.49) }
            for offset in [0, 4, 8, 12] {
                if area == 3 || area == 5 {
                    if offset == 8 { drum(.snare, base + offset, 0.14) }
                } else if offset % 8 == 4 { drum(.snare, base + offset, 0.21) }
                drum(.hat, base + offset + 2, 0.085)
                if bar >= 4 { drum(.hat, base + offset, 0.037) }
            }
            if bar % 4 == 3 {
                if !kickSteps.contains(11) { drum(.kick, base + 11, 0.36) }
                drum(.snare, base + 14, 0.14)
                drum(.snare, base + 15, 0.10)
            }
        }
        return [pcm(synth), pcm(rhythm), pcm(combat)]
    }

    // In-memory 16-bit PCM WAVE. No file I/O during play.
    nonisolated private static func pcm(_ mix: [Double]) -> Data {
        let samples = mix.map { Int16(max(-1, min(1, $0)) * 32767).littleEndian }
        let byteCount = UInt32(samples.count * 2)
        var data = Data()
        func write<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        write(36 + byteCount)
        data.append(contentsOf: "WAVEfmt ".utf8)
        write(UInt32(16))
        write(UInt16(1))
        write(UInt16(1))
        write(UInt32(rate))
        write(UInt32(rate * 2))
        write(UInt16(2))
        write(UInt16(16))
        data.append(contentsOf: "data".utf8)
        write(byteCount)
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }
}

#if os(iOS)
/// Session and all player operations share one serial queue. Wave rendering
/// never blocks a collision sound, the SpriteKit loop, or an interruption.
nonisolated private final class GameMixer: @unchecked Sendable {
    typealias Cue = GameSounds.Cue
    private let queue = DispatchQueue(label: "pingmo.mix", qos: .userInitiated)
    private let renderQueue = DispatchQueue(label: "pingmo.score", qos: .utility)
    private let session = AVAudioSession.sharedInstance()
    private var observers: [NSObjectProtocol] = []

    var effectsEnabled = true
    var musicEnabled = true
    var foreground = false
    var arena = false
    var district = 0
    private var beast = 0
    private var desired: Int { arena ? district : 0 }
    private var interrupted = false
    private var activated = false
    private var retry: DispatchWorkItem?
    private var retries = 0
    private var effects: [Cue: AVAudioPlayer] = [:]
    private var cueTimes: [Cue: Double] = [:]
    private var songs: [Int: [Data]] = [:]
    private var rendering = false
    private var current = -1
    private var stems: [AVAudioPlayer] = []
    private var outgoing: [AVAudioPlayer] = []
    private var combat = false
    private var cooldown: DispatchWorkItem?
    private var canPlay: Bool { foreground && !interrupted && (musicEnabled || effectsEnabled) }

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification,
                                             object: session, queue: nil) { [weak self] notice in
            guard let raw = notice.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            self?.perform {
                $0.interrupted = type == .began
                $0.activated = false
                $0.reconcile()
            }
        })
        observers.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification,
                                             object: nil, queue: nil) { [weak self] _ in
            self?.perform {
                $0.activated = false
                $0.interrupted = false
                $0.effects.removeAll()
                $0.stems.removeAll()
                $0.outgoing.removeAll()
                $0.current = -1
                $0.reconcile()
            }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                             object: session, queue: nil) { [weak self] notice in
            guard let raw = notice.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: raw),
                  reason == .oldDeviceUnavailable || reason == .newDeviceAvailable else { return }
            self?.perform {
                $0.activated = false
                $0.pauseMusic()
                $0.reconcile()
            }
        })
    }

    deinit {
        for token in observers { NotificationCenter.default.removeObserver(token) }
    }

    func perform(_ action: @escaping @Sendable (GameMixer) -> Void) {
        queue.async { [weak self] in
            if let self { action(self) }
        }
    }

    private func activate() -> Bool {
        if activated { return true }
        do {
            // Mixing ambient audio follows the user's hardware silent switch.
            try session.setCategory(.ambient, mode: .default)
            try session.setActive(true)
            activated = true
            return true
        } catch {
            recover()
            return false
        }
    }

    private func recover() {
        activated = false
        guard canPlay, retry == nil, retries < 4 else { return }
        let task = DispatchWorkItem { [weak self] in
            self?.retry = nil
            self?.reconcile()
        }
        retry = task
        retries += 1
        queue.asyncAfter(deadline: .now() + 0.25 * Double(retries), execute: task)
    }

    private func pauseMusic() {
        cooldown?.cancel()
        combat = false
        for player in outgoing { player.stop() }
        outgoing.removeAll()
        for player in stems {
            player.pause()
            player.volume = 0
        }
    }

    func selectBeast(_ index: Int) {
        guard index != beast else { return }
        beast = index
        for cue in [Cue.dash, .boost, .brake, .overdrive] { effects.removeValue(forKey: cue) }
        reconcile()
    }

    func reconcile() {
        if !arena {
            cooldown?.cancel()
            combat = false
        }
        if !effectsEnabled || !canPlay {
            for player in effects.values where player.isPlaying { player.pause() }
        }
        if !musicEnabled || !canPlay { pauseMusic() }
        guard canPlay else {
            retry?.cancel()
            retry = nil
            retries = 0
            if activated && !foreground {
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
                activated = false
            }
            return
        }
        guard activate() else { return }
        if effectsEnabled, effects.count < Cue.allCases.count {
            for cue in Cue.allCases where effects[cue] == nil {
                guard let effect = makePlayer(GameSounds.wave(cue, beast: beast)) else { continue }
                effect.volume = cue == .dig ? 0.79 : cue == .pulse ? 0.48 : 0.61
                effects[cue] = effect
            }
        }
        guard musicEnabled else { return }
        if current == desired && stems.count == 3 {
            if stems.allSatisfy({ $0.isPlaying }) { balance(duration: 0.32) }
            else { start(stems, at: stems[0].currentTime, district: current) }
            return
        }
        if let tracks = songs[desired] {
            let next = tracks.compactMap(makePlayer)
            guard next.count == 3 else { recover(); return }
            for player in next { player.numberOfLoops = -1 }
            let phase = stems.first?.currentTime ?? 0
            start(next, at: phase, district: desired)
        } else if !rendering {
            // Only render areas actually visited. A fast pass through several
            // tiles coalesces to the latest request, with the old song still audible.
            rendering = true
            let index = desired
            renderQueue.async { [weak self] in
                let song = GameSounds.compose(index)
                self?.perform {
                    $0.rendering = false
                    $0.songs[index] = song
                    $0.reconcile()
                }
            }
        }
    }

    private func makePlayer(_ wave: Data) -> AVAudioPlayer? {
        guard let player = try? AVAudioPlayer(data: wave, fileTypeHint: AVFileType.wav.rawValue)
        else { return nil }
        _ = player.prepareToPlay()
        return player
    }

    private func start(_ next: [AVAudioPlayer], at phase: Double, district index: Int) {
        let transition = current != index
        let previousPlaying = transition && stems.first?.isPlaying == true
        let target = (phase + (previousPlaying ? 0.07 : 0)).truncatingRemainder(dividingBy: next[0].duration)
        let downbeat = next[0].deviceCurrentTime + 0.07
        for player in next {
            player.currentTime = target
            player.volume = 0
            if !player.play(atTime: downbeat) {
                for stem in next { stem.stop() }
                recover()
                return
            }
        }
        if transition {
            for player in outgoing { player.stop() }
            outgoing = stems
            for old in outgoing { old.setVolume(0, fadeDuration: 0.44) }
            if let old = outgoing.first {
                queue.asyncAfter(deadline: .now() + 0.49) { [weak self, weak old] in
                    guard let self, let old, self.outgoing.first === old else { return }
                    for player in self.outgoing { player.stop() }
                    self.outgoing.removeAll()
                }
            }
        }
        current = index
        stems = next
        retries = 0
        // Apply fades after the scheduled start, including on a cold launch.
        queue.asyncAfter(deadline: .now() + 0.077) { [weak self, weak first = next.first] in
            guard let self, self.stems.first === first, self.canPlay, self.musicEnabled else { return }
            self.balance(duration: previousPlaying ? 0.33 : 0.19)
        }
    }

    private func balance(duration: Double) {
        guard stems.count == 3 else { return }
        stems[0].setVolume(arena ? (combat ? 0.42 : 0.49) : 0.42, fadeDuration: duration)
        stems[1].setVolume(arena ? 0.38 : 0.16, fadeDuration: duration)
        stems[2].setVolume(combat && arena ? 0.43 : 0, fadeDuration: duration)
    }

    private func stirCombat() {
        guard arena && musicEnabled else { return }
        cooldown?.cancel()
        if !combat {
            combat = true
            balance(duration: 0.16)
        }
        let task = DispatchWorkItem { [weak self] in
            self?.combat = false
            self?.balance(duration: 0.87)
        }
        cooldown = task
        queue.asyncAfter(deadline: .now() + 3.1, execute: task)
    }

    func play(_ cue: Cue) {
        guard canPlay else { return }
        if cue == .crash || cue == .boost || cue == .overdrive { stirCombat() }
        guard effectsEnabled else { return }
        if !activated && retry == nil { reconcile() }
        guard activated, let player = effects[cue] else { return }
        let time = ProcessInfo.processInfo.systemUptime
        guard time - (cueTimes[cue] ?? 0) > (cue == .combo ? 0.145 : 0.041) else { return }
        cueTimes[cue] = time
        player.currentTime = 0
        if !player.play() { recover() }
    }
}
#endif
