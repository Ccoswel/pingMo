# pingMo！碰碰兽

一款靠倾斜和轻摇 iPhone 操作的赛博朋克像素游戏。撞落对手的饰品，靠掌心的两下振动判断挖宝时机，再带着战利品冲向出口。

**0.5.0 · iPhone · iOS 16+ · SwiftUI · SpriteKit · Core Motion · Core Haptics**

[English quick start](#english) · [构建与检查](#build) · [联机中继](Server/README.md) · [MIT](LICENSE)

<p>
  <img src="Preview/0.5/zh-Hans/07-Camp.png" width="214" alt="霓虹营地">
  <img src="Preview/0.5/zh-Hans/08-Buddies.png" width="214" alt="伙伴档案">
  <img src="Preview/0.5/zh-Hans/09-Rush.png" width="214" alt="30 秒挑战">
</p>

<a id="english"></a>
## English quick start

Tilt to steer, flick to dash and feel for two quick taps to stop digging. Escape with your loot or take on three 30-second challenges. Run solo or play with 2–8 people on the same Wi-Fi. Bots fill out the 24-beast city. English, Japanese, Simplified Chinese and Traditional Chinese are included.

1. Clone this repository on a Mac with Xcode 16 or later. Open `PingMo.xcodeproj` and select the **PingMo** scheme. The iOS app has no third-party dependencies.
2. Run on an iPhone simulator to explore the menus and training demo. For real motion and haptics, create the local signing file described [below](#build) and run on an iPhone.
3. Open **Settings → Grip & flick setup**, then try **Rush 30 → Relay**. The playfield ignores taps and swipes for movement.
4. Run `Tests/run-checks.sh` on macOS for the Swift checks. The optional [private relay](Server/README.md) uses Node.js 22 or later. No hosted matchmaking service or live purchases are enabled.

The [MIT license](LICENSE) covers the project's code and original assets, including artwork, music and sound effects. Commercial use and modification are permitted under its terms. Trademark rights in the pingMo! and 碰碰兽 names and branding are reserved. Third-party dependencies retain their own licenses.

## 0.5.0 试玩路线

从首页「30 秒挑战」开始。这里不会磨损或消耗饰品，六只伙伴分别记录成绩。倾斜 iPhone 决定方向，快速反向倾斜可急刹。轻摇跳跃，短促快摇冲刺。中途切到后台会暂停，回来后需点「校准并继续」。中途退出不记成绩。

| 项目 | 玩法 | 一星 / 二星 / 三星 |
| --- | --- | --- |
| [追光](Preview/0.5/Rush/Relay.png) | 穿亮环，沿点线找下一环。高速通过加分 | 40 / 140 / 285 |
| [弹球](Preview/0.5/Rush/Pinball.png) | 撞击不同弹簧保持连击，金色目标双倍 | 50 / 170 / 345 |
| [定点](Preview/0.5/Rush/Brake.png) | 在目标内停稳半秒，靠近圆心加分 | 30 / 95 / 190 |

- 三项挑战各有 6 份纪录，共 54 星。「挑战自己的影子」默认关闭。打开后追平或刷新有分纪录，本机才会保存本局角色路线。关闭并确认会删除路线，保留星星和得分。
- 每次达星给当前伙伴 2 点亲密度，每颗新星再加 2 点。每项每天首次达星另加 3 点，按开局时的 UTC 日期计算，伙伴之间共用每日奖励。常规胜局加 6 点，参与过碰撞、计分或带回藏品的败局加 2 点，首次完成任务再加 3 点。提前退出和断线不加。
- 「伙伴」可查看[六只伙伴的动作](Preview/0.5/Beast-Motion.gif)。达到 10、30、65、110 点分别升到 2 至 5 级。3 级解锁角色配色的搭档轨迹，5 级有金色档案边框。切换到未达到 3 级的角色时，搭档轨迹回退到原色。
- 「设置 → 握姿与轻摇校准」按平时握法静止片刻，做三次舒适的短摇，在试手感步骤确认后保存。只保存倍率。可在「训练 → 调校与试听」试 15 种触感。换手时可重新校准，觉得费力可以开启单手或省力模式。

## 游戏概览

碰碰大陆每局共 24 只碰碰兽，可单人进入或与 2 至 8 名玩家同场，空位由电脑补足。界面和权限说明支持 English、日本語、繁體中文、简体中文。应用内的语言可以在设置切换，系统权限弹窗由 iOS 控制。对局和训练均无需账号。手动调节倾斜、摇动、触感强度，或开启省力模式。初次试玩先到「训练」练习倾斜进圈、加速碰撞、双震停手和撤离，完成后获得永久训练勋章。无传感器的演示不发奖。

- [英文模拟器预览](Preview/0.5/en) · [日本語](Preview/0.5/ja) · [繁體中文](Preview/0.5/zh-Hant) · [简体中文](Preview/0.5/zh-Hans)
- 「七区探险」按区解锁任务，完成目标后必须撤离才能领取一次性奖励。黄箭头指向特定目标，绿箭头指向撤离点。原有寻宝、混战和生存都可从「自由模式」直接开始。
- 「公寓」能切换窗景和家具，和 6 个伙伴打招呼，展台从 3 格升级至 5 格，分别需要 54 和 105 材料。四个区域可独立染色，12 种配色搭配 4 种纹理。可先预览，确认兑换才会扣材料，已解锁的同区样式可免费换回。前往「赛季 → 街区套装」领取图鉴收集奖励。三次成功盲挖、七区通关各有一种永久冲刺轨迹。极光只开放预览。
- 开启「设置 → 试玩统计」才能开始记录。关闭即清空，分享摘要由用户主动触发。回访记录以首次启用当天为第 0 天，按 UTC 计算。

## 第一局怎么走

1. 先点「换装」，选一只喜欢的碰碰兽。橘猫均衡，青蛙反弹强，兔子起步快，小鸡易转向，水螈适合漂移，机械熊适合正撞。在图鉴中能试戴，已有的饰品才能装备。所有出战饰品耗尽时自动借用双叶芽。换装工坊分出战、勋章、轨迹三个位置。只有出战位的自有装备可能被撞落，勋章和轨迹永久保留。
2. 点「自由模式」，按日常握姿握稳手机，点「握稳出发」。黄色箭头标记你。轻轻倾斜来移动，快速反向倾斜急刹，短促轻摇可以小跳闪避，快摇可冲刺，连续三次快摇触发短时超频。无需大幅甩动。更换握姿后点「暂停 → 校准并继续」。
3. 在「寻宝撤离」中，先停稳点右下角「原地挖宝」。连续轻摇，进黄区或感到两下清晰短震时，立即停手约 0.3 秒。泥土、砂石、金属、水晶和靠近稀有宝藏时的心跳有不同触感。罕见宝藏更容易挖过头，持续猛摇可能挖坏。出发前可选盲挖，隐藏进度条并提高高品质掉率。
4. 也可以撞击其他角色或撞碎街边补给箱。靠近掉落物就能拾取。新存档前三局单人寻宝有保护，永久勋章和星冠不掉落。其余情况下佩戴的普通装备也会被撞落，没捡回来就会失去。被对手弹出平台会坠落。
5. 收获越多，起步越慢。跟随绿色箭头，到绿色出口停留 3 秒，完成撤离。被撞或离开出口会中断。成功可带出全部战利品。超时、坠落、断线或提前结束只保留安全格中的一件。安全格自动保护最高品质的收获，同品质保留先获得的一件，无法代替拾回原有的佩戴物。

游戏画布不接收触控移动。点击、拖动和长按都不能模拟体感。点左上角小地图可查看街区全图，对局继续。右上角设置中可分别开关音乐、音效、触感并调节体感灵敏度。音乐和音效跟随 iPhone 静音模式。

<p>
  <img src="Preview/0.5/zh-Hans/01-Titan.png" width="214" alt="跟随视角与地图">
  <img src="Preview/0.5/zh-Hans/02-Dig.png" width="214" alt="原地挖掘">
  <img src="Preview/0.5/zh-Hans/04-Habitat.png" width="214" alt="我的公寓">
</p>

## 玩法和街区

| 模式 | 时长 | 玩法 |
| --- | --- | --- |
| 寻宝撤离 | 150 秒 | 可以随时带着收获去出口。每人独立结算，已离场的玩家可以观战 |
| 双人组队 | 150 秒 | 2、4、6 或 8 名真人，按房间顺序每两人一队。青色队友互不撞击，各有收获且同在一个出口时撤离速度翻倍 |
| 自由混战 | 90 秒 | 主动撞击得分，重击与击落有额外分数，坠落后重生。最高分获胜，允许并列 |
| 末圈生存 | 120 秒 | 红圈收缩，圈外连续 3 秒或坠落会被淘汰。最后一只获胜，超时按距圈心远近判定 |

混战和生存会锁定佩戴物，无挖掘和饰品掉落。暂停或结算时可查看同场玩家成绩。赛季按本机自然月计分，段位由积分决定。成功撤离或赢得比赛可获 12 至 20 分，提前离场或断线不计分。100 分自动发放「极光星冠」，每个存档限发一件。

城市边长 4480 点，含 49 个街区、196 栋有实体碰撞的楼宇、14 个出口和 56 个补给箱。霓虹商街补给充足，地下黑市提高稀有率与掉落风险，数据中心有电磁干扰，空中天台有横风，传送工厂有横向传送带，樱花庭院能挖到限定「千瓣花灯」，能源核心会释放冲击波。紫星标记限时宝藏区。注意停电、雨夜和黄昏变化。每区的原创配乐随位置切换，高速碰撞时会叠加战斗节奏。

## 探险和回访

| 起点 | 目标 | 首次撤离奖励 |
| --- | --- | --- |
| 霓虹商街 | 拿到 1 件战利品 | 5 材料 |
| 地下黑市 | 追击金环信使，碰撞 2 次 | 6 材料 |
| 数据中心 | 在紫星圈内分 3 层挖宝，每次听到或感到双击都停手，换层后再轻摇 | 7 材料 |
| 空中天台 | 主动撞击 3 次 | 8 材料 |
| 传送工厂 | 冲刺撞破补给箱 | 9 材料 |
| 樱花庭院 | 完成 2 层挖掘 | 10 材料 |
| 能源核心 | 伏特王亮红线后会冲锋。躲开引它撞墙，或主动冲撞，破 4 层甲 | 16 材料 |
| 每日藏宝图 | 依日期产生的指定地点挖掘 3 层 | 每天 6 材料 |
| 每周巨兽 | 迎战 6 层甲的伏特王，双冲、预判、绕行三种打法每周轮换 | 每周 18 材料 |

每日任务在 00:00 UTC 切换，每周任务于周一 00:00 UTC 切换，以开局时的日期为准。任务目标和地点按种子计算，战利品和普通对手仍有随机性。每月赛季采用设备本地公历。时间与成绩都在本机计算。

## 饰品档案

26 款图鉴，包含两件永久纪念品，六种品质。基础抽取权重按普通、精良、稀有、史诗、传说、唯一依次为 55%、28%、12%、4%、0.9%、0.1%。库存、特殊街区、盲挖和事件会影响实得概率。饰品只改变外观。工坊支持试戴、筛选、排序和查阅档案。

每件藏品的 UUID、图案、磨损、碰撞次数和最近 16 位匿名持有人记录随跨设备拾取保留。显示的序号和发行上限按本机存档管理。普通至稀有的本地临时战利品未入库时会释放暂留编号，真正入库、转手、消耗和更高品质的编号不会重发。重复且未装备的普通战利品可确认回收。基础库存耗尽后用霓虹碎片补充，碎片折算 3 材料。拿回自己曾经持有的藏品时可复用旧序号。首次运行从旧背包迁移到 book.v4，保留旧版存档。若以前戴着永久纪念品，会移到勋章位，出战位优先补低品级的重复款。旧版没有记录的取得时间显示为未知。存档存在设备本地，删除应用会清除本地记录。

## 联机

- 0.5.0 使用联机协议 4，房主、队友和自选中继都要使用匹配版本。同一 Wi-Fi 内的 iPhone 安装同版游戏并允许访问本地网络。一人点「联机大厅 → 附近联机 → 创建房间」，其余玩家搜索、核对房间名、加入并确认准备。房主选择模式后开始对局。切换模式需重新准备。
- 在线房间支持六位好友码或快速匹配。可在高级设置填写可信的同一个中继地址。快速匹配采用自由混战，匹配到其他玩家后自动开局。仓库中提供了[中继服务和运行说明](Server/README.md)。应用没有预置公网服务。
- 房主统一模拟移动、物理、地面拾取归属、撤离和胜负。其他设备发送归一化的动作输入，传感器原始数据不离开手机。联机会交换角色、佩戴饰品档案和对局信息。请只加入可信房间。任一玩家暂停会暂停全场，全部恢复后继续。房主退出会终止对局，其他玩家离开不影响剩余玩家。
- 短暂断线后可自动恢复。局域网需要原房主仍在线，中继在识别到断线后暂留席位约 11 秒。原进程退出、房主主动结束或中继重启均不可恢复。房主校验战利品归属、挖掘强度和时间序列。尚无云账号、全服限量、服务端权威排位或房主迁移。

<p>
  <img src="Preview/0.5/LAN/Duos.png" width="214" alt="同队出发">
  <img src="Preview/0.5/LAN/Host.png" width="214" alt="英文房主结算">
  <img src="Preview/0.5/LAN/Guest.png" width="214" alt="日文队友结算">
</p>

上图展示同队出发和撤离。[英日联机双方结算](Preview/0.5/LAN)和[挑战画面](Preview/0.5/Rush)采用模拟器固定输入，方便复查掉落、拾取、共同撤离和计分。

<a id="build"></a>
## 构建与检查

在装有 Xcode 16 或更高版本的 Mac 上执行以下命令。应用端无需安装第三方依赖。

```sh
git clone https://github.com/Ccoswel/pingMo.git
cd pingMo
open PingMo.xcodeproj
```

选择 PingMo 方案和 iPhone 模拟器，按 ⌘R。模拟器可浏览界面和训练演示，真实体感与触觉需要 iPhone。

**真机签名 / Device signing**

在项目根目录新建 `Local.xcconfig`，将下列示例换成你自己的唯一 Bundle ID 与开发团队 ID。该文件已加入 Git 忽略列表。Use your own unique bundle ID and Apple team ID in a local `Local.xcconfig` file next to `Signing.xcconfig`.

```xcconfig
PINGMO_BUNDLE_ID = com.example.yourname.pingmo
DEVELOPMENT_TEAM = YOUR_TEAM_ID
```

在 Xcode 中登录自己的 Apple 账户，选择已连接的 iPhone 运行。更换 Bundle ID 会使用独立的本机存档。

- 在项目根目录运行 `Tests/run-checks.sh`，覆盖物理、城市、四种模式、动作、音频、旧版迁移、发行数量、随机分布、七区、每日地图、奖励防重、三种每周巨兽行为、角色反应、挑战计分、回放删除、统计开关和八客户端 Bonjour 通信。联机检查需要允许本地网络。
- 在 Xcode 选择 iOS 17 或更高版本的 iPhone 模拟器，按 ⌘U 验证工坊、菜单、禁用触控移动、挖掘、暂停、撤离、重玩和街区地图。真机发布构建不包含模拟器测试入口。
- 双设备中继联调可以在模拟器使用调试启动参数。房主使用 `-relay=ws://127.0.0.1:8787 -mode=1 -autoStart -qaPair`，另一台使用 `-relay=ws://127.0.0.1:8787 -code=六位房间码`。这会在测试存档模拟掉落、转手与同队撤离，请用专门的测试模拟器。
- 中继测试见 [Server/README.md](Server/README.md)。传感器方向、握持舒适度、触感差异和静音开关需要在真机体验。

## 开发用模拟器

安装 Debug 构建后可运行 `Tests/capture-previews.sh 模拟器UDID en`。改用 ja、zh-Hant 或 zh-Hans 生成对应预览。加速测试可用启动参数 `-lang=en -chapter=2 -questFixture`。数字 0 至 6 为七个城区，7 是每日地图，8 是每周首领。测试会模拟目标和撤离并改写模拟器存档，请使用独立测试设备。仅有 Debug 模拟器构建支持这些关卡入口。

## 授权

本仓库的代码与原创素材（包括角色、美术、音乐、音效）均按 [MIT 许可证](LICENSE) 授权，可修改、分发和商用。分发副本或实质性部分时须保留版权及许可声明。pingMo！、碰碰兽等名称及品牌标识涉及的商标权由权利人保留。第三方依赖沿用各自的许可条款。
