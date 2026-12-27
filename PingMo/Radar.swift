import SwiftUI

/// One observation per game radar tick, shared by the map and the telemetry strip.
final class Radar: ObservableObject {
    fileprivate struct Snapshot {
        var me = City.center
        var friends: [CGPoint] = []
        var rivals: [CGPoint] = []
        var loot = false
        var treasure:CGPoint?
        var zone:CGFloat?
        var bots: [CGPoint] = []
        var drops: [CGPoint] = []
        var view = CGSize.zero
        var speed = 0
        var pulse = false
    }
    @Published fileprivate private(set) var snapshot = Snapshot()

    var speed: Int { snapshot.speed }
    var district: String { City.names[City.district(snapshot.me)] }

    func update(me: CGPoint, friends:[CGPoint], rivals:[CGPoint], bots: [CGPoint], drops: [CGPoint],
                view: CGSize, speed: CGFloat, loot:Bool, treasure:CGPoint?, zone:CGFloat?) {
        snapshot = Snapshot(me:me, friends:friends, rivals:rivals, loot:loot, treasure:treasure, zone:zone, bots: bots, drops: drops, view: view,
                            speed: Int(max(0,speed).rounded()),
                            pulse: Int(ProcessInfo.processInfo.systemUptime * 2.5).isMultiple(of: 2))
    }
}

struct MiniMap: View {
    @ObservedObject var radar: Radar
    var details = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Work in a 2× pixel grid. The static plate includes the road network and
    // every building footprint. Only the viewport and the moving markers redraw.
    private static let edge: CGFloat = 14
    private static let span: CGFloat = 168
    private static let ratio = span / City.span

    private static func map(_ p: CGPoint) -> CGPoint {
        CGPoint(x:edge + min(span,max(0,p.x*ratio)).rounded(),
                y:edge + min(span,max(0,(City.span-p.y)*ratio)).rounded())
    }

    private static let plate: UIImage = {
        var p = Pixels(196,196)
        func cut(_ inset: Int, _ step: Int, _ tint: UInt32) {
            let w = 196-inset*2
            p.box(inset,inset+step*2,w,w-step*4,tint)
            p.box(inset+step,inset+step,w-step*2,w-step*2,tint)
            p.box(inset+step*2,inset,w-step*4,w,tint)
        }
        cut(0,6,0x06051f)
        cut(3,5,0x443e87)
        cut(6,4,0x100d30)
        let street = Int(span)/City.side
        for i in 0..<City.side {
            let center = Int(edge)+i*street + street/2
            p.box(14,center-2,168,4,0x21254e)
            p.box(center-2,14,4,168,0x21254e)
            for j in 0..<City.side {
                let crossing = Int(edge)+j*street + street/2
                p.box(center-1,crossing-1,2,2,0x465889)
            }
        }
        let colors: [UInt32] = [0x235178,0x623167,0x394f82,0x573b7e,0x564376,0x245572,0x623659]
        for block in City.blocks {
            let r = block.rect
            let corner = map(CGPoint(x:r.minX,y:r.maxY))
            let w = Int((r.width*ratio).rounded()), h = Int((r.height*ratio).rounded())
            let x = Int(corner.x), y = Int(corner.y)
            let ink = colors[block.theme]
            p.box(x,y,w,h,ink)
            p.box(x,y,w,1,Art.mix(ink,0xa18bff,0.42))
        }
        for i in 0...1 {
            let tone: UInt32 = i == 0 ? 0x36e9ff : 0xf94bc7
            p.box(13,3+i*187,26,3,tone)
            p.box(157,3+i*187,26,3,tone)
            p.box(3+i*187,13,3,24,0x36e9ff)
            p.box(3+i*187,159,3,24,0xf94bc7)
            p.box(3+i*187,93,3,10,0x9085ff)
        }
        p.box(90,3,16,3,0x90faff)
        for x in stride(from:86,to:110,by:9) {
            p.stamp(x,189,["..####",".####.","####.."],["#":0xa897ff])
        }
        return p.image()
    }()

    var body: some View {
        let frame = radar.snapshot
        let bright = frame.pulse || reduceMotion
        let chart = Image(uiImage:Self.plate).interpolation(.none)
        return Canvas { ctx, size in
            ctx.scaleBy(x:size.width/196,y:size.height/196)
            ctx.draw(chart,in:CGRect(x:0,y:0,width:196,height:196))
            if details {
                let labels = [L("商街","Row","街","商街"),L("黑市","Mart","市","黑市"),L("数据","Hub","電","資料"),L("天台","Sky","空","天台"),L("工厂","Mill","工","工廠"),L("樱花","Park","桜","櫻花"),L("核心","Core","炉","核心")]
                for cell in 0..<49 {
                    let p = Streets.center(cell), q = Self.map(p)
                    let index = City.district(p)
                    let tint = index == City.district(frame.me) ? Color.golden:Color.white
                    let tag = Text(labels[index]).font(.game(5.8)).foregroundColor(tint)
                    let chip = CGRect(x:q.x-8,y:q.y+3,width:16,height:8)
                    ctx.fill(Path(chip),with:.color(.black.opacity(0.75)))
                    ctx.draw(tag,at:CGPoint(x:q.x,y:q.y+7))
                }
            }
            let center = Self.map(frame.me)
            let w = max(1,min(Self.span,(frame.view.width*Self.ratio).rounded()))
            let h = max(1,min(Self.span,(frame.view.height*Self.ratio).rounded()))
            let box = CGRect(x:max(Self.edge,min(center.x-w/2,Self.edge+Self.span-w)),
                             y:max(Self.edge,min(center.y-h/2,Self.edge+Self.span-h)),
                             width:w,height:h)
            ctx.fill(Path(box),with:.color(.hex(0x80eaff).opacity(0.17)))
            ctx.stroke(Path(box),with:.color(.hex(0xaffaff).opacity(0.95)),lineWidth:1.7)
            func dot(_ p: CGPoint, _ w: CGFloat, _ h: CGFloat, _ color: UInt32) {
                let rect = CGRect(x:p.x-w/2,y:p.y-h/2,width:w,height:h)
                ctx.fill(Path(rect),with:.color(.hex(color)))
            }
            if let radius = frame.zone {
                let r = min(Self.span*0.55,radius*Self.ratio)
                let circle = CGRect(x:98-r,y:98-r,width:2*r,height:2*r)
                ctx.stroke(Path(ellipseIn:circle),with:.color(.pink),lineWidth:3)
            }
            if frame.loot {
                for gate in Streets.exits {
                    let p = Self.map(gate)
                    dot(p,11,11,0x09272c);dot(p,9,9,0x44ff91);dot(p,4,4,0x093128)
                }
                if let target = frame.treasure {
                    let p = Self.map(target)
                    dot(p,bright ? 24:18,5,0xcf70ff);dot(p,5,bright ? 24:18,0xcf70ff);dot(p,6,6,0xfffaff)
                }
            }
            for item in frame.drops {
                let p = Self.map(item)
                dot(p,3,8,0xffecab)
                dot(p,8,3,0xffecab)
                dot(p,3,3,0xffffff)
            }
            for bot in frame.bots {
                let p = Self.map(bot)
                dot(p,8,8,0x1b092e)
                dot(p,6,6,0xff398e)
                dot(p,2,2,0xff9bc4)
            }
            for rival in frame.rivals {
                let p = Self.map(rival)
                dot(p,13,13,0x190629);dot(p,10,10,0xff4298);dot(p,5,5,0xffebfc)
            }
            for friend in frame.friends {
                let p = Self.map(friend)
                dot(p,10,10,0x090a20)
                dot(p,8,8,0x00f3ff)
                dot(p,4,4,0xcfffff)
            }
            let side: CGFloat = bright ? 13 : 10
            dot(center,side+3,side-2,0x18102b)
            dot(center,side-2,side+3,0x18102b)
            dot(center,side,side-5,0xffde12)
            dot(center,side-5,side,0xffde12)
            dot(center,4,4,0xfffee2)
        }
        .contentShape(Rectangle())
        .accessibilityLabel(L("小地图，当前位于\(radar.district)，有\(frame.bots.count)只其他碰碰兽，\(frame.drops.count)件掉落饰品","Map, \(radar.district), \(frame.bots.count) bots and \(frame.drops.count) drops","マップ、\(radar.district)、NPC \(frame.bots.count)体、落とし物\(frame.drops.count)個","小地圖，目前位於\(radar.district)，有\(frame.bots.count)隻電腦角色，\(frame.drops.count)件掉落飾品"))
    }
}
