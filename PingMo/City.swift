import Foundation
import CoreGraphics

/// The same blueprint drives the sprites, radar, physical walls and both peers.
enum City {
    static let tile: CGFloat = 640
    static let side = 7
    static let span = CGFloat(side)*tile
    static let bounds = CGRect(x:0,y:0,width:span,height:span)
    static let center = CGPoint(x:span/2,y:span/2)
    static var names:[String] { [L("霓虹商街","Neon Row","ネオン街","霓虹商街"),L("地下黑市","Night Market","闇市","地下黑市"),L("数据中心","Data Hub","データ街","資料中心"),L("空中天台","Sky Deck","屋上","空中天台"),L("传送工厂","Foundry","工場","輸送工廠"),L("樱花庭院","Sakura Park","桜庭園","櫻花庭院"),L("能源核心","Reactor","動力炉","能源核心")] }
    static func district(_ x:Int,_ y:Int) -> Int { (x+2*y+5)%7 }
    static func district(_ p:CGPoint) -> Int {
        district(min(6,max(0,Int(p.x/tile))),min(6,max(0,Int(p.y/tile))))
    }
    struct Block {
        let rect:CGRect
        let kind:Int
        let theme:Int
    }
    static let blocks:[Block] = {
        var all:[Block] = []
        for j in 0..<side { for i in 0..<side {
            let d = district(i,j)
            for k in 0..<4 {
                let n = (i*43 + j*19 + k*29 + i*j*5 + k*j*7) % 97
                let kind = (i == 3 && j == 3) ? [5,0,2,4][k] : (n + k + 2*d) % 8
                let widths:[CGFloat] = [134,116,112,148,132,138,106,154]
                let heights:[CGFloat] = [116,134,162,118,134,128,108,132]
                let w = widths[kind], h = heights[kind]
                let x = CGFloat(i)*tile+320+CGFloat(k%2 == 0 ? -1:1)*min(280-w/2,d == 0 ? 158 : 172+CGFloat(n%6)*10)
                let y = CGFloat(j)*tile+320+CGFloat(k<2 ? -1:1)*min(280-h/2,176+CGFloat((n/4)%6)*9)
                all.append(Block(rect:CGRect(x:x-w/2,y:y-h/2,width:w,height:h),kind:kind,theme:d))
            }
        }}
        return all
    }()
    static func nearby(_ p:CGPoint) -> ArraySlice<Block> {
        let x = min(6,max(0,Int(p.x/tile))), y = min(6,max(0,Int(p.y/tile)))
        let first = 4*(y*side+x)
        return blocks[first..<(first+4)]
    }
    static func free(_ p:CGPoint,_ clearance:CGFloat = 36) -> Bool {
        Physics.margin(p,in:bounds,corner:36) > clearance &&
        !nearby(p).contains { Physics.margin(p,in:$0.rect,corner:12) > -clearance }
    }
    static func spawn(near p:CGPoint? = nil, distance:CGFloat = 530) -> CGPoint {
        for _ in 0..<20 {
            let q:CGPoint
            if let p {
                let a = CGFloat.random(in:0...(.pi*2)), r = CGFloat.random(in:distance*0.62...distance)
                q = CGPoint(x:p.x+r*cos(a),y:p.y+r*sin(a))
            } else { q = CGPoint(x:.random(in:64...span-64),y:.random(in:64...span-64)) }
            if free(q) { return q }
        }
        return center
    }
    /// Sliding and rebounding against the nearest point of each rounded facade.
    @discardableResult static func resolve(_ body:inout Physics.Body) -> CGFloat {
        guard !body.pinned else { return 0 }
        var power:CGFloat = 0
        for b in nearby(body.p) {
            let r = b.rect.insetBy(dx:12,dy:12)
            let dx = body.p.x-min(max(body.p.x,r.minX),r.maxX)
            let dy = body.p.y-min(max(body.p.y,r.minY),r.maxY)
            let len = hypot(dx,dy), reach = body.radius+12
            guard len < reach else { continue }
            if len < 0.01 { body.p.y = r.maxY+reach; continue }
            let nx = dx/len, ny = dy/len
            body.p.x += (reach-len)*nx; body.p.y += (reach-len)*ny
            let toward = -(body.v.dx*nx+body.v.dy*ny)
            if toward > 0 {
                let f = toward * (toward > 110 ? 1.71 : 1.08)
                body.v.dx += f*nx; body.v.dy += f*ny
                power = max(power,min(1,toward/500))
            }
        }
        return power
    }
}

enum Flick:Int {
    case hop, dash, boost
    init(_ p:CGFloat) { self = p<0.44 ? .hop : p<0.74 ? .dash : .boost }
    var name:String { [L("轻跃","Hop","ジャンプ","輕躍"),L("冲刺","Dash","ダッシュ","衝刺"),L("猛撞","Slam","強打","猛撞")][rawValue] }
    var color:UInt32 { [0x4affff,0xff65dc,0xd1ff46][rawValue] }
    func velocity(_ v:CGVector) -> CGVector {
        let s = hypot(v.dx,v.dy)
        guard s > 0 else { return .zero }
        let strength = [CGFloat(75),207,395][rawValue]+min(s,1)*197
        return CGVector(dx:strength*v.dx/s,dy:strength*v.dy/s)
    }
}
