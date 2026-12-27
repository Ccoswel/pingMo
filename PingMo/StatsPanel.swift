import SwiftUI

struct StatsPanel:View {
    let stats:PlayStats
    @State private var enabled = false
    var body:some View {
        let s = stats.sample
        VStack(alignment:.leading,spacing:14) {
            Toggle(L("本机试玩统计","Local play stats","端末内のテスト統計","本機試玩統計"),isOn:Binding(get:{enabled},set:{value in stats.setEnabled(value);enabled = value}))
                .tint(.hex(0x19ada5))
            Text(L("默认关闭。只记录次数、帧耗时和回访日。不记录原始动作、房号或身份信息，不会自动上传。关闭后清空。","Off by default. Only counts, frame timing and return days. No sensor readings, room codes or IDs. Never auto-uploaded. Turning off deletes the report.","初期設定はオフ。回数、フレーム時間、再訪日のみ端末に記録。生の動き、部屋番号、IDは記録せず、自動送信もありません。オフで消去。","預設關閉。僅記錄次數、畫面耗時和回訪日。不記錄原始動作、房號或身分，不會自動上傳。關閉後清空。"))
                .font(.game(14,.medium)).foregroundStyle(Color.lilac).fixedSize(horizontal:false,vertical:true)
            if enabled,let s {
                row(L("训练完成 / 打开","Training done / opened","訓練完了 / 開始","訓練完成 / 開啟"),"\(s.count("training.complete")) / \(s.count("training.open"))")
                row(L("胜利 / 开局","Wins / starts","勝利 / 開始","勝利 / 開局"),"\(s.count("win")) / \(s.count("start"))")
                row(L("挖掘成功 / 开始","Digs found / started","発掘成功 / 開始","挖掘成功 / 開始"),"\(s.count("dig.found")) / \(s.count("dig.start"))")
                row(L("碰撞 / 入库","Hits / saved","衝突 / 取得","碰撞 / 入庫"),"\(s.count("hits")) / \(s.count("banked"))")
                row(L("挑战完成 / 开始","Rush finished / started","挑戦完了 / 開始","挑戰完成 / 開始"),"\(s.count("rush.finish")) / \(s.count("rush.start"))")
                row(L("达星 / 再挑战","Star runs / replays","星獲得 / 再挑戦","達星 / 再挑戰"),"\(s.count("rush.medal")) / \(s.count("rush.replay"))")
                row(L("回收所得 / 家园花费","Salvaged / decor spent","分解獲得 / 部屋消費","回收所得 / 家園花費"),"\(s.count("atelier.parts")) / \(s.count("apartment.parts"))")
                row("FPS  /  >33 ms",String(format:"%.1f / %.1f%%",s.fps,s.slowRate))
                row(L("本机回访 · UTC","Returns · UTC","再訪 · UTC","本機回訪 · UTC"),[1,7].map{"D\($0) "+(s.returns.contains($0) ? "✓":"—")}.joined(separator:"  "))
                ShareLink(item:s.export()) {
                    Text(L("分享统计摘要","Share summary","集計を共有","分享統計摘要")).foregroundStyle(Color.ink).frame(maxWidth:.infinity).frame(height:47).background(Cut().fill(Color.neon))
                }
                Button(L("清空统计并关闭","Delete and disable","消去してオフ","清空統計並關閉")) { stats.setEnabled(false);enabled = false }.foregroundStyle(Color.pink)
            }
        }.font(.game(16)).onAppear { enabled = stats.enabled }
    }
    private func row(_ label:String,_ value:String) -> some View {
        HStack { Text(label);Spacer();Text(value).foregroundStyle(Color.golden) }.font(.game(14))
    }
}
