import SwiftUI
import Combine

/// Shared by the training room, settings and the pause panel. The test dot
/// and the power meter only react to real device motion.
struct MotionFitting: View {
    @ObservedObject var game: Game
    let hasFit: Bool
    let save: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var fit = MotionFit()
    @State private var lastFrame = 0.0
    @State private var missing = false
    private let clock = Timer.publish(every: 1.0/60, on: .main, in: .common).autoconnect()
    private var unavailable: Bool { missing || !game.feedback.available }
    private var step: Int { fit.pose == nil ? 1 : fit.measuring ? 2 : 3 }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(L("体感校准","Motion setup","体感調整","體感校準"))
                    .font(.game(23, .black)).lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                Button(L("取消","Cancel","キャンセル","取消")) { dismiss() }
                    .font(.game(15)).foregroundStyle(Color.lilac).frame(minHeight: 44)
            }.padding(.top, 9)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    steps
                    if unavailable {
                        Text(L("暂时无法读取传感器。可返回手动调整摇动灵敏度。","No motion readings. You can still adjust shake sensitivity in settings.",
                               "センサーを読み取れません。戻ってシェイク感度を調整できます。","暫時無法讀取感測器。可返回手動調整搖動靈敏度。"))
                            .font(.game(16, .semibold))
                    } else {
                        panel
                        VStack(alignment: .leading, spacing: 6) {
                            Text(instruction.0).font(.game(21)).foregroundStyle(Color.golden)
                            Text(instruction.1).font(.game(15, .semibold)).lineSpacing(3)
                        }.fixedSize(horizontal: false, vertical: true)
                        if fit.measuring {
                            Text(L("握稳手机，手肘可靠在桌上。手累了就休息。","Keep a firm grip. Rest your elbow on a table and take breaks as needed.",
                                   "スマホをしっかり持ち、肘を机に置いてもOK。疲れたらひと休み。","握穩手機，手肘可靠在桌上。手累了就休息。"))
                                .font(.game(13, .medium)).foregroundStyle(Color.lilac)
                        } else {
                            Text(L("仅在本机保存灵敏度系数，摇动微调将回到 100%。",
                                   "Only the multiplier is saved on this phone. Shake sensitivity resets to 100%.",
                                   "倍率だけをこの端末に保存し、シェイク感度を100%に戻します。","僅在本機儲存靈敏度係數，搖動微調將回到 100%。"))
                                .font(.game(13, .medium)).foregroundStyle(Color.lilac)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
            }
            if !fit.measuring && !unavailable {
                GameButton(text: L("保存校准","Save calibration","調整を保存","儲存校準"), icon: .shock) {
                    save(fit.gain)
                    dismiss()
                }
            }
            HStack {
                Button(L("重新校准","Start over","やり直す","重新校準")) { restart() }
                    .frame(maxWidth: .infinity, minHeight: 44)
                if hasFit {
                    Button(L("清除个人校准","Clear saved profile","個人設定を消去","清除個人校準")) {
                        save(0)
                        dismiss()
                    }.frame(maxWidth: .infinity, minHeight: 44)
                }
            }.font(.game(15)).foregroundStyle(Color.neon)
        }.padding(.horizontal, 21).padding(.bottom, 6)
            .foregroundStyle(.white).buttonStyle(Push())
            .background(LinearGradient(colors: [.hex(0x241d4f), .ink], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .onAppear { restart() }
            .onDisappear { if !game.active { game.feedback.endTracking() } }
            .onChange(of: scene) { phase in
                if phase == .active { restart() }
                else if !game.active { game.feedback.endTracking() }
            }
            .onReceive(clock) { _ in sample() }
    }

    private var steps: some View {
        let names = [L("握姿","Grip","持ち方","握姿"), L("轻摇","Flick","軽く振る","輕搖"),
                     L("试手感","Try it","試す","試手感")]
        return HStack(spacing: 6) {
            ForEach(1...3, id: \.self) { n in
                let color: Color = n < step ? .neon : n == step ? .golden : .lilac
                VStack(alignment: .leading, spacing: 7) {
                    Text((step > n ? "✓  " : "\(n)  ") + names[n-1]).font(.game(14))
                    Rectangle().fill(color).frame(height: 3)
                }.foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.75)
            }
        }
    }

    private var panel: some View {
        VStack(spacing: 13) {
            HStack {
                Text(poseName).font(.game(15)).lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                Text(step == 1 ? String(format: "%.0f%%", fit.meter * 100) :
                    step == 2 ? "\(fit.count) / 3" : String(format: "×%.2f", fit.gain))
                    .font(.system(size: 17, weight: .heavy, design: .monospaced))
            }.foregroundStyle(Color.neon)
            GeometryReader { geo in
                let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                ZStack {
                    ForEach(-2...2, id: \.self) { i in
                        Rectangle().fill(Color.tea.opacity(i == 0 ? 0.75 : 0.26))
                            .frame(height: 2).offset(y: CGFloat(i) * 20)
                    }
                    ForEach(-4...4, id: \.self) { i in
                        Rectangle().fill(Color.tea.opacity(i == 0 ? 0.75 : 0.26))
                            .frame(width: 2).offset(x: CGFloat(i) * 28)
                    }
                    Cut(c: 5).stroke(Color.neon.opacity(0.54), lineWidth: 2)
                        .frame(width: 70, height: 70)
                    PixelsImage(BeastArt.image(game.book.beast), 49)
                        .offset(x: fit.lean.dx * (reduced ? 11 : center.x - 31),
                                y: -fit.lean.dy * (reduced ? 8 : center.y - 25))
                }.frame(width: geo.size.width, height: geo.size.height)
            }.frame(height: 118).background(Cut(c: 4).fill(Color.ink)).accessibilityHidden(true)
            if step < 3 {
                HStack(spacing: 4) {
                    ForEach(0..<24, id: \.self) { i in
                        Rectangle().fill(Double(i) < fit.meter * 24 ? Color.golden : Color.tea)
                            .frame(height: 10)
                    }
                }
            } else { MotionTiers(power: fit.lastPower) }
        }.padding(17).background(Tile())
    }

    private var poseName: String {
        guard let pose = fit.pose else { return L("检测握姿","Finding center","基準を調整中","偵測握姿") }
        switch abs(pose.z) {
        case 0..<0.36: return L("竖持","Upright","縦持ち","直握")
        case 0.9...: return L("近乎平放","Near flat","ほぼ水平","近乎平放")
        default: return L("斜持","Reclined","斜め持ち","斜握")
        }
    }

    private var instruction: (String, String) {
        switch fit.message {
        case .steady:
            return (L("舒服地握稳手机","Find a comfortable grip","楽な角度で静止","舒服地握穩手機"),
                    L("竖持或斜靠都可以，保持片刻。每次开局和恢复时都会按当时的握姿回正。",
                      "Hold still upright or at an angle. Your grip is recentered whenever you start or resume a run.",
                      "縦でも斜めでも、そのまま少し停止。開始時と再開時に持ち方に合わせて中心が決まります。",
                      "直握或斜靠都可以，保持片刻。每次開局和恢復時都會依當時握姿回正。"))
        case .ready:
            return (L("轻快地摇一下","One small flick","小さくひと振り","輕快地搖一下"),
                    L("用舒服的幅度快速摇一下，然后停住。分三次，方向不限。",
                      "Flick gently in any direction, then pause. Repeat three times at a comfortable pace.",
                      "好きな方向に楽な振り幅でサッと振り、止めます。1回ずつ計3回。","用舒服的幅度快速搖一下，然後停住。分三次，方向不限。"))
        case .relax:
            return (L("收到了！放松一下","Got it! Relax","記録完了！ひと息","收到了！放鬆一下"),
                    L("回到原来的握姿，等下一次提示。","Return to your grip and wait for the next cue.",
                      "元の持ち方に戻し、次の合図を待ちます。","回到原本的握姿，等下一次提示。"))
        case .softer:
            return (L("再轻一点","Try a softer flick","もう少し軽く","再輕一點"),
                    L("不用甩动手臂，手腕小幅动作即可。","Keep your arm still and use a small wrist motion.",
                      "腕は動かさず、手首だけで小さく振ります。","不用甩動手臂，手腕小幅動作即可。"))
        case .quicker:
            return (L("稍快一点","A little quicker","もう少し素早く","稍快一點"),
                    L("幅度保持不变，动作短促一些。","Keep the movement small and make it a little quicker.",
                      "振り幅を変えず、少しだけ素早く。","幅度保持不變，動作短促一些。"))
        case .repeatSet:
            return (L("力度相差较多","Inconsistent strength","振り方に差があります","力度相差較多"),
                    L("用相近的力度再试三次。","Try three flicks of similar strength.",
                      "同じくらいの強さで3回振ってみましょう。","用相近的力度再試三次。"))
        case .tryOut:
            return (L("试试三档力度","Try all three moves","3段階を試そう","試試三檔力度"),
                    L("刚才的动作可冲刺。稍轻会轻跃，稍快会猛撞。倾斜试试方向，满意就保存。",
                      "Your usual flick dashes. Go softer to hop or quicker to slam. Tilt to check steering, then save.",
                      "先ほどの動きでダッシュ。軽く振るとジャンプ、速く振ると強打。傾けて方向も確かめたら保存。",
                      "剛才的動作可衝刺。稍輕會輕躍，稍快會猛撞。傾斜試試方向，滿意就儲存。"))
        }
    }

    private func restart() {
        guard !game.active, scene == .active else { return }
        lastFrame = ProcessInfo.processInfo.systemUptime
        missing = false
        fit = MotionFit()
        game.feedback.start()
        game.feedback.calibrate()
    }

    private func sample() {
        guard scene == .active, !game.active, game.feedback.available else { return }
        let feedback = game.feedback
        guard let frame = feedback.reading() else {
            if ProcessInfo.processInfo.systemUptime - lastFrame > 1.8 { missing = true }
            return
        }
        guard frame.time > lastFrame else { return }
        lastFrame = frame.time
        missing = false
        let power = fit.read(frame, gentle: feedback.gentle, oneHand: feedback.oneHand,
                             sensitivity: feedback.sensitivity)
        if power > 0 {
            feedback.dash(power)
            game.sound.play(power >= 0.74 ? .boost : .dash)
        }
    }
}

/// The exact game thresholds, shared by the calibration and training UIs.
struct MotionTiers: View {
    let power: Double
    var body: some View {
        HStack(spacing: 6) {
            ForEach([Flick.hop, .dash, .boost], id: \.rawValue) { tier in
                let selected = power > 0 && Flick(power) == tier
                let color = Color.hex(tier.color)
                Text(tier.name).font(.game(13)).lineLimit(1).minimumScaleFactor(0.64)
                    .frame(maxWidth: .infinity, minHeight: 25)
                    .foregroundStyle(selected ? Color.ink : color)
                    .background(Cut(c: 2).fill(selected ? color : color.opacity(0.12)))
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
