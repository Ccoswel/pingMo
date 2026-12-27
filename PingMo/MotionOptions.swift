import SwiftUI

/// These controls are local to the handset. A saved inventory or another
/// player's preferences must never change the response of this device.
struct MotionOptions: View {
    @ObservedObject var game: Game
    @AppStorage("motion.gentle") private var gentle = false
    @AppStorage("motion.oneHand") private var oneHand = false
    @AppStorage("motion.fit") private var fit = 0.0
    @AppStorage("motion.disableFit") private var disableFit = false
    @AppStorage("motion.shake") private var shake = 1.0
    @AppStorage("motion.strength") private var strength = 1.0
    @State private var expanded: Bool
    @State private var selected: MotionFeedback.Preview?
    @State private var fitting = false
    @Environment(\.scenePhase) private var scene
    private let managesPreview: Bool

    init(game: Game, expanded: Bool = false, managesPreview: Bool = true) {
        self.game = game
        self.managesPreview = managesPreview
        _expanded = State(initialValue: expanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Button { fitting = true } label: {
                HStack(spacing: 10) {
                    Glyph.shock.draw(18, light: true)
                    Text(L("握姿与轻摇校准","Grip & flick setup","持ち方と振り方の調整","握姿與輕搖校準"))
                        .lineLimit(1).minimumScaleFactor(0.74)
                    Spacer(minLength: 3)
                    Text("›").font(.game(24))
                }.foregroundStyle(Color.neon).padding(.horizontal, 13).frame(height: 46)
                    .background(Cut(c: 5).fill(Color.hex(0x363259)))
            }
            if fit > 0 {
                Toggle(isOn: Binding(get: { !disableFit }, set: { disableFit = !$0 })) {
                    HStack(spacing: 7) {
                        Text(L("使用个人校准","Use my calibration","個人設定を使う","使用個人校準"))
                        Text(String(format: "×%.2f", fit)).font(.game(13)).foregroundStyle(Color.neon)
                    }.lineLimit(1).minimumScaleFactor(0.77)
                }
            }
            Toggle(isOn: $oneHand) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("单手操控","One-handed","片手操作","單手操控"))
                    Text(L("轻倾瞄准，前后轻摇也能沿瞄准方向冲刺。",
                           "Aim with less tilt. Flick forward or back to dash that way.",
                           "少し傾けて狙い、前後に軽く振るとその方向にダッシュ。","輕傾瞄準，前後輕搖也能沿瞄準方向衝刺。"))
                        .font(.game(12, .bold)).foregroundStyle(Color.lilac)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Toggle(isOn: $gentle) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("省力模式","Gentle motion","省エネ操作","省力模式"))
                    Text(L("小动作即可冲刺、挖掘。连续操作时减少移动震动。",
                           "Dash and dig with smaller motions. Travel vibrations ease during sustained play.",
                           "小さく振ってダッシュや発掘。連続操作中は移動時の振動が減ります。","小動作即可衝刺、挖掘。連續操作時減少移動震動。"))
                        .font(.game(12, .bold)).foregroundStyle(Color.lilac)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            adjustment(L("摇动灵敏度","Shake sensitivity","シェイク感度","搖動靈敏度"), $shake, 0.55...1.8)
            adjustment(L("触感强度","Haptic strength","振動の強さ","觸感強度"), $strength, 0.25...1) {
                game.feedback.preview(.stop)
            }.disabled(!game.book.haptics)
            Button {
                expanded.toggle()
                selected = nil
            } label: {
                HStack(spacing: 9) {
                    Glyph.shock.draw(15, light: true)
                    Text(L("触感试听","Try haptics","振動を試す","觸感試聽")).font(.game(15))
                    Spacer()
                    Text(expanded ? "−" : "+").font(.game(21))
                }.foregroundStyle(Color.neon).padding(.horizontal, 14).frame(height: 44)
                    .background(Cut(c: 4).fill(Color.hex(0x363259)))
            }
            if expanded { library }
        }
        .font(.game(16)).foregroundStyle(.white).tint(Color.hex(0x14b9b2))
        .onAppear { if managesPreview && scene == .active { game.feedback.beginPreview() } }
        .onDisappear { if managesPreview { game.feedback.endPreview() } }
        .onChange(of: scene) { phase in
            if managesPreview {
                if phase == .active { game.feedback.beginPreview() }
                else { game.feedback.endPreview() }
            }
        }
        .onChange(of: shake) { game.feedback.shakeSensitivity = $0 }
        .onChange(of: strength) { game.feedback.hapticStrength = $0 }
        .onChange(of: gentle) { game.feedback.gentle = $0 }
        .onChange(of: oneHand) { game.feedback.oneHand = $0 }
        .onChange(of: disableFit) { game.feedback.personalGain = $0 ? 0 : fit }
        .sheet(isPresented: $fitting) {
            MotionFitting(game: game, hasFit: fit > 0) { gain in
                fit = gain
                disableFit = false
                game.feedback.personalGain = gain
                if gain > 0 {
                    shake = 1
                    game.feedback.shakeSensitivity = 1
                }
            }
        }
    }

    private func adjustment(_ label: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                            ended: @escaping () -> Void = {}) -> some View {
        VStack(spacing: 1) {
            HStack {
                Text(label).lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                Text(String(format: "%.0f%%", value.wrappedValue * 100))
                    .font(.system(size: 15, weight: .bold, design: .monospaced)).foregroundStyle(Color.neon)
            }
            Slider(value: value, in: range, step: 0.05, onEditingChanged: { if !$0 { ended() } })
                .accessibilityLabel(label)
        }
    }

    @ViewBuilder private var library: some View {
        if !game.feedback.supportsHaptics {
            Text(L("此设备不支持精细触感，可看屏幕提示。","No precise haptics on this device. Follow the visual cues.",
                   "この端末では細かい振動を使えません。画面の合図を見てください。","此裝置不支援細緻觸感，請看畫面提示。"))
                .font(.game(13, .bold)).foregroundStyle(Color.lilac)
        } else if !game.book.haptics {
            Text(L("打开「触感反馈」后试听。","Turn on haptics to try the patterns.",
                   "振動をオンにすると試せます。","開啟「觸感回饋」後試聽。"))
                .font(.game(13, .bold)).foregroundStyle(Color.lilac)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(MotionFeedback.Preview.allCases, id: \.rawValue) { cue in
                    Button {
                        selected = cue
                        game.feedback.preview(cue)
                    } label: {
                        VStack(spacing: 5) {
                            let active = selected == cue
                            HStack(alignment: .center, spacing: 3) {
                                ForEach(0..<9, id: \.self) { i in
                                    Rectangle().frame(width: 3, height: pattern(cue, i))
                                }
                            }.frame(height: 15).foregroundStyle(active ? Color.ink : tint(cue))
                            Text(title(cue)).font(.game(12)).lineLimit(1).minimumScaleFactor(0.68)
                        }.frame(maxWidth: .infinity).frame(height: 51)
                            .foregroundStyle(selected == cue ? Color.ink : Color.white)
                            .background(Cut(c: 3).fill(selected == cue ? tint(cue) : Color.ink))
                    }
                }
            }
        }
    }

    private func tint(_ cue: MotionFeedback.Preview) -> Color {
        switch cue {
        case .danger, .edge, .heartbeat, .impact, .dash: return .pink
        case .treasure, .stop, .combo, .slam: return .golden
        default: return .neon
        }
    }

    private static let levels = [[2,3,6,8,7,5,4,2,1], [3,10,2,7,1,3,11,4,1], [15,10,3,8,5,3,2,1,1],
                      [2,5,2,9,2,14,4,2,1], [3,14,8,2,7,3,2,1,1], [2,15,2,1,1,1,2,15,2],
                      [2,3,6,12,10,8,4,3,1], [12,2,12,2,12,2,2,5,2], [2,4,6,8,12,15,8,2,5],
                      [5,3,1,1,1,2,7,3,1], [8,6,5,4,4,4,11,3,1], [11,7,5,4,5,15,2,1,8],
                      [15,9,4,11,4,1,6,2,4], [14,1,5,1,8,1,4,1,2], [6,1,1,10,1,1,1,15,1]]

    private func pattern(_ cue: MotionFeedback.Preview, _ index: Int) -> CGFloat {
        CGFloat(Self.levels[cue.rawValue][index])
    }

    private func title(_ cue: MotionFeedback.Preview) -> String {
        switch cue {
        case .soil: return L("泥土","Soil","土","泥土")
        case .gravel: return L("砂石","Gravel","砂利","砂石")
        case .metal: return L("金属","Metal","金属","金屬")
        case .crystal: return L("水晶","Crystal","水晶","水晶")
        case .heartbeat: return L("心跳","Heartbeat","鼓動","心跳")
        case .stop: return L("双震停手","Stop ×2","停止合図","雙震停手")
        case .edge: return L("临边","Edge","端","臨邊")
        case .danger: return L("危险","Danger","危険","危險")
        case .treasure: return L("宝藏","Treasure","宝物","寶藏")
        case .hop: return Flick.hop.name
        case .dash: return Flick.dash.name
        case .slam: return Flick.boost.name
        case .impact: return L("弹开","Bounce","反発","彈開")
        case .glass: return L("碎裂","Shatter","破片","碎裂")
        case .combo: return L("五连击","Combo ×5","5連続","五連擊")
        }
    }
}
