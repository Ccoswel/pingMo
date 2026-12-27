import SwiftUI
import Combine

struct Training: View {
    @ObservedObject var game: Game
    @State private var course = TrainingCourse()
    @State private var demo = false
    @State private var settings = false
    @State private var credited = false
    @State private var lastTick = 0.0
    @State private var visible = false
    @Environment(\.scenePhase) private var scene
    private let timer = Timer.publish(every: 1.0/30, on: .main, in: .common).autoconnect()
    private var done: Bool { course.phase == .complete }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = min(412, geo.size.width - 34)
            let compact = h < 740
            ZStack {
                LinearGradient(colors: [.hex(0x1b1848), .hex(0x0b0b23)], startPoint: .top, endPoint: .bottom)
                VStack(spacing: compact ? 9 : 15) {
                    header
                    if settings {
                        tuning
                    } else {
                        steps
                        TrainingStage(course: course, beast: game.book.beast, demo: demo)
                            .frame(width: w, height: min(w * 0.64, h * 0.315))
                        lesson(compact)
                        Spacer(minLength: 0)
                        controls
                    }
                }.frame(width: w)
                    .padding(.top, h > 770 ? 60 : 29)
                    .padding(.bottom, h > 770 ? 34 : 16)
            }.frame(width: geo.size.width,height: h).foregroundStyle(.white)
        }
        .onAppear {
            visible = true
            start(demonstration: !game.feedback.available)
        }
        .onDisappear {
            visible = false
            if game.page != .game { game.feedback.stop() }
        }
        .onChange(of: scene) { state in
            if state == .active && visible {
                lastTick = 0
                if demo || settings { game.feedback.beginPreview() }
                else if !done { game.feedback.start(); course.calibrate() }
            } else if state != .active { game.feedback.stop() }
        }
        .onReceive(timer) { _ in tick() }
    }

    private var header: some View {
        HStack(spacing: 9) {
            PixelsImage(BeastArt.item(Treasure.milestoneStyle), 34)
            Text(settings ? L("体感调校","Motion setup","操作設定","體感調校") :
                    L("训练场","Training","トレーニング","訓練場"))
                .font(.game(24,.black)).lineLimit(1).minimumScaleFactor(0.72)
            Spacer(minLength: 4)
            Button {
                if settings { closeSettings() }
                else { visible = false; game.dismiss() }
            } label: {
                Text(settings ? L("返回","Back","戻る","返回") :
                        done ? L("首页","Home","ホーム","首頁") : L("跳过","Skip","スキップ","略過"))
                    .font(.game(14)).foregroundStyle(Color.neon)
                    .padding(.horizontal, 14).frame(height: 44)
                    .background(Tile(color: .paper, edge: .tea, size: 4, depth: 3))
            }
        }
    }

    private var steps: some View {
        let labels = [L("倾斜","Tilt","傾ける","傾斜"), L("冲刺","Dash","ダッシュ","衝刺"),
                      L("挖掘","Dig","掘る","挖掘"), L("撤离","Exit","脱出","撤離")]
        return HStack(spacing: 6) {
            ForEach(0..<4, id: \.self) { i in
                let passed = done || course.index > i
                let color = passed ? Color.neon : course.index == i ? Color.golden : Color.lilac
                VStack(spacing: 7) {
                    Text((passed ? "✓ " : "\(i+1) ") + labels[i])
                        .font(.game(13)).lineLimit(1).minimumScaleFactor(0.72)
                        .foregroundStyle(color)
                    Rectangle().fill(i <= course.index ? color : Color.hex(0x403c61)).frame(height: 4)
                }.frame(maxWidth: .infinity)
            }
        }
    }

    private func lesson(_ compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 11) {
            Text(instruction.title)
                .lineLimit(1).minimumScaleFactor(0.64)
                .font(.game(compact ? 21 : 24, .black))
                .foregroundStyle(highlight)
            Text(instruction.body)
                .font(.game(compact ? 14 : 16, .semibold))
                .lineSpacing(2).lineLimit(3).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: compact ? 47 : 57, alignment: .topLeading)
            if course.settling <= 0 && (course.phase == .dash || course.phase == .collision) {
                MotionTiers(power: course.lastStroke)
            } else if !done { gauge }
        }.padding(.horizontal, 17).padding(.vertical, compact ? 12 : 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tile(edge: highlight.opacity(0.76), size: 6, depth: 4))
            .accessibilityElement(children: .combine)
    }

    private var gauge: some View {
        let value = course.settling > 0 ? 1 - course.settling / 0.55 : course.progress
        return VStack(spacing: 7) {
            HStack {
                Text(meterName).lineLimit(1).minimumScaleFactor(0.65)
                Spacer(minLength: 5)
                Text(String(format: "%.0f%%", min(1,max(0,value)) * 100))
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
            }.font(.game(13)).foregroundStyle(highlight)
            HStack(spacing: 3) {
                ForEach(0..<22,id:\.self) { i in
                    Rectangle().fill(Double(i) + 0.5 <= value * 22 ? highlight : Color.hex(0x413858))
                        .frame(height: 8)
                }
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if done {
            GameButton(text: L("出发寻宝","Start a treasure run","宝探しへ","出發尋寶"), icon: .play) {
                visible = false
                game.feedback.endPreview()
                game.mode = .raid
                game.mission = nil
                game.blind = false
                game.enter()
            }
            GameButton(text: demo && game.feedback.available ?
                       L("自己练习","Try it yourself","自分で練習","自己練習") :
                       L("再练一次","Replay","もう一度","再練一次"), primary: false) {
                start(demonstration: !game.feedback.available)
            }
        } else {
            HStack(spacing: 9) {
                Button {
                    if demo { start(demonstration: !game.feedback.available) }
                    else { game.feedback.calibrate(); course.calibrate() }
                } label: {
                    HStack(spacing: 7) {
                        Glyph.exchange.draw(16, light: true)
                        Text(demo ? (game.feedback.available ?
                             L("自己练习","Try it","実践する","自己練習") :
                             L("重播演示","Replay demo","デモ再生","重播示範")) :
                             L("校准握姿","Recenter","再調整","校準握姿"))
                    }.modifier(PracticeKey(bright: false))
                }
                Button {
                    settings = true
                    game.feedback.stop()
                    game.feedback.beginPreview()
                } label: {
                    HStack(spacing: 7) {
                        Glyph.shock.draw(15)
                        Text(L("调校与试听","Tune & feel","調整と振動","調校與試聽"))
                    }.modifier(PracticeKey(bright: true))
                }
            }
            Button {
                if demo && !game.feedback.available { visible = false; game.dismiss() }
                else { start(demonstration: !demo) }
            } label: {
                Text(demo ? (game.feedback.available ?
                    L("退出演示，自己练习","Stop demo and practise","デモを終了して練習","退出示範，自己練習") :
                    L("体感不可用 · 返回首页","Motion unavailable · Home","センサーなし・ホームに戻る","體感無法使用 · 返回首頁")) :
                    L("先看一遍演示","Watch a demo","お手本を見る","先看一次示範"))
                    .font(.game(14)).foregroundStyle(Color.lilac).frame(maxWidth: .infinity).frame(height: 44)
            }
        }
    }

    private var tuning: some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(spacing: 16) {
                    Toggle(L("触感反馈","Haptics","振動","觸感回饋"),isOn:$game.book.haptics)
                        .tint(Color.hex(0x14b9b2)).font(.game(16))
                    MotionOptions(game: game, expanded: true, managesPreview: false)
                    Text(L("实战和练习共用这些设置。双震是停手提示，心跳表示快挖到稀有饰品。",
                           "Training and matches use the same settings. A heartbeat hints at rare loot. Two clear taps mean stop.",
                           "設定は実戦と共通です。鼓動はレアな宝物の合図。はっきり2回振動したら止めます。",
                           "實戰和練習共用這些設定。心跳表示快挖到稀有飾品，感到雙震就停手。"))
                        .font(.game(14,.semibold)).lineSpacing(3).foregroundStyle(Color.lilac)
                        .fixedSize(horizontal:false,vertical:true)
                }.padding(18).background(Tile())
            }
            GameButton(text:L("校准并继续","Recenter & resume","再調整して続ける","校準並繼續"), icon:.play,
                       action: closeSettings)
        }
    }

    private var highlight: Color {
        if course.retryHint > 0 { return .pink }
        if course.phase == .stop || done { return .hex(0xffda54) }
        if course.phase == .gate { return .hex(0x62ff9c) }
        return .neon
    }

    private var meterName: String {
        if course.settling > 0 { return L("校准中","Calibrating","調整中","校準中") }
        switch course.phase {
        case .tilt: return L("移动距离","Distance","移動距離","移動距離")
        case .dash, .collision: return L("动作力度","Motion strength","動きの強さ","動作力度")
        case .dig:
            let layers = [L("泥土","Soil","土","泥土"),L("砂石","Gravel","砂利","砂石"),
                          L("金属","Metal","金属","金屬"),L("水晶","Crystal","水晶","水晶"),
                          L("心跳","Heartbeat","鼓動","心跳")]
            return layers[course.material] + "  ·  " + L("深度","Depth","深さ","深度")
        case .stop: return L("保持静止","Hold still","静止中","保持靜止")
        default: return L("撤离进度","Extraction","脱出進行度","撤離進度")
        }
    }

    private var instruction: (title: String, body: String) {
        if course.settling > 0 {
            return (L("握稳手机","Hold your phone still","スマホを静かに持つ","握穩手機"),
                    L("竖持或斜靠都可以，舒服地握稳片刻。","Hold still for a moment, upright or at a comfortable angle.",
                      "縦でも斜めでも、楽な角度でそのまま少し待ちます。","直握或斜靠都可以，舒服地握穩片刻。"))
        }
        switch course.phase {
        case .tilt:
            return (L("向右倾斜","Tilt right","右に傾ける","向右傾斜"),
                    L("让手机右侧稍微低一点，带碰碰兽进入绿圈。不用划屏。",
                      "Lower the right edge of your phone to move into the green ring. No swiping.",
                      "スマホの右側を少し下げ、緑の輪に入ります。スワイプは不要です。",
                      "讓手機右側稍微低一點，帶碰碰獸進入綠圈。不用滑螢幕。"))
        case .dash:
            if course.retryHint > 0 {
                return (L("这是轻跃","That was a hop","今のはジャンプ","這是輕躍"),
                        L("试试更短促的动作，不用大幅甩动。也可以打开省力模式。",
                          "Try a quicker flick with a small movement, or turn on Gentle motion.",
                          "振り幅は小さいまま、素早く振ってみましょう。省エネ操作も使えます。",
                          "試試更短促的動作，不用大幅甩動。也可以開啟省力模式。"))
            }
            return (L("轻快摇一下","Flick once","素早くひと振り","輕快搖一下"),
                    L("握稳手机，手腕小幅快摇一次冲刺。轻一点会轻跃，再快一点会猛撞。",
                      "One quick flick to dash. Go softer for a hop or quicker for a slam. Keep a firm grip.",
                      "スマホをしっかり持ち、小さく素早く振ってダッシュ。軽く振るとジャンプ、速く振ると強打。",
                      "握穩手機，手腕小幅快搖一次衝刺。輕一點會輕躍，再快一點會猛撞。"))
        case .collision:
            return (L("漂亮的撞击！","Nice hit!","ナイスヒット！","漂亮的撞擊！"),
                    L("相撞越快，反弹和震感越强。","Faster collisions give a stronger bounce and impact.",
                      "ぶつかる速度が速いほど、反発と振動が強くなります。","相撞越快，反彈和震感越強。"))
        case .dig:
            return (course.retryHint > 0 ? L("挖过头了，再试试","Too far! Try again","掘りすぎ！もう一度","挖過頭了，再試試") :
                    L("连续轻摇挖宝","Shake gently to dig","軽く振り続ける","連續輕搖挖寶"),
                    L("练习时自动固定。感到双震或看到黄色提示，立刻停手。",
                      "You're pinned for practice. Stop at two clear taps or when the gauge turns yellow.",
                      "練習中は自動で固定されます。2回の振動か黄色の合図ですぐ止めましょう。",
                      "練習時自動固定。感到雙震或看到黃色提示，立刻停手。"))
        case .stop:
            return (L("停！保持静止","Stop! Hold still","ストップ！そのまま","停！保持靜止"),
                    L("等进度条填满，收起宝藏。","Let the bar fill to collect the treasure.",
                      "ゲージが満ちるまで待つと宝物を獲得できます。","等進度條填滿，收起寶藏。"))
        case .gate:
            return (course.inside ? L("守住出口","Stay in the ring","輪の中で待つ","守住出口") :
                    L("向左倾斜，带宝撤离","Tilt left to escape","左へ傾けて脱出","向左傾斜，帶寶撤離"),
                    L("进入绿圈，保持 3 秒。实战中被撞会中断撤离。",
                      "Stay in the green ring for 3 seconds. In a match, a hit resets the timer.",
                      "緑の輪に3秒間とどまります。実戦では衝突でカウントがリセットされます。",
                      "進入綠圈，保持 3 秒。實戰中被撞會中斷撤離。"))
        case .complete:
            if demo {
                return (L("演示结束","Demo complete","デモ終了","示範結束"),
                        L("亲自完成四关即可获得训练勋章。","Complete the four steps yourself to earn the Training Medal.",
                          "4つの課題を自分でクリアすると訓練メダルを獲得できます。","親自完成四關即可獲得訓練勳章。"))
            }
            return (L("训练通过！","Training complete!","トレーニング完了！","訓練通過！"),
                    L("训练勋章已解锁。实战时减速后点「原地挖宝」，双震停手，带宝撤离。",
                      "Medal unlocked! In a run, slow down and tap Dig. Stop after two taps, then head for an exit.",
                      "訓練メダル獲得！実戦では減速して発掘をタップ。2回の振動で止め、出口へ向かいます。",
                      "訓練勳章已解鎖。實戰時減速後點「原地挖寶」，雙震停手，帶寶撤離。"))
        }
    }

    private func closeSettings() {
        settings = false
        game.feedback.endPreview()
        if demo { game.feedback.beginPreview() }
        else { game.feedback.start() }
        course.calibrate()
        lastTick = 0
    }

    private func start(demonstration: Bool) {
        demo = demonstration
        course = TrainingCourse()
        game.feedback.stop()
        if demo { game.feedback.beginPreview() } else { game.feedback.start() }
        lastTick = 0
    }

    private func tick() {
        guard visible, !settings, !done, scene == .active else { return }
        let t = ProcessInfo.processInfo.systemUptime
        let dt = lastTick > 0 ? t - lastTick : 0
        lastTick = t
        let feedback = game.feedback
        let signal: TrainingCourse.Cue
        if demo {
            signal = course.demonstrate(dt)
        } else {
            let input = feedback.sample()
            signal = course.advance(dt, tilt: input.tilt, impulse: input.impulse, shake: input.shake)
        }
        switch signal {
        case .none: break
        case .calibrated, .aimed: game.touch()
        case .hop:
            feedback.dash(course.lastStroke)
            game.sound.play(.dash)
        case .dash:
            feedback.dash(course.lastStroke)
            game.sound.play(course.lastStroke >= 0.74 ? .boost : .dash)
        case .hit:
            feedback.impact(course.lastStroke)
            game.sound.play(.bonk)
        case .scrape:
            feedback.digPulse(course.depth * 0.91, material: course.material)
            game.sound.play(.dig)
        case .stop:
            feedback.digPulse(1, material: 4)
            game.sound.play(.stop)
        case .retry:
            feedback.brake()
            game.sound.play(.drop)
        case .dug:
            feedback.treasure()
            game.sound.play(.treasure)
        case .gate: feedback.extract(course.progress)
        case .complete:
            // Keep the celebration audible and tactile without sampling
            // motion while the player reads the completion panel.
            feedback.beginPreview()
            feedback.endTracking()
            feedback.success()
            game.sound.play(.win)
            if !demo && !credited {
                credited = true
                game.trained()
            }
        }
    }
}

private struct PracticeKey: ViewModifier {
    let bright: Bool
    func body(content: Content) -> some View {
        content.font(.game(15)).lineLimit(1).minimumScaleFactor(0.66)
            .foregroundStyle(bright ? Color.ink : Color.neon)
            .padding(.horizontal,6).padding(.bottom,3)
            .frame(maxWidth:.infinity).frame(height:50)
            .background(Tile(color: bright ? .golden : .paper, edge: bright ? .hex(0x69cd8b) : .tea,
                             size:5,depth:4))
    }
}
