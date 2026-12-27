import UIKit

/// Rooftop arcade. Two world points per pixel, with the same borders as RushRound.
enum RushArt {
    private static let arenas = RushCourse.allCases.map(draw)
    private static let tokens = RushCourse.allCases.map { icon($0,lit:true) }
    private static let dim = RushCourse.allCases.map { icon($0,lit:false) }
    static func floor(_ c:RushCourse) -> UIImage { arenas[c.rawValue] }
    static func pin(_ c:RushCourse,lit:Bool = true) -> UIImage { (lit ? tokens:dim)[c.rawValue] }

    private static func draw(_ course:RushCourse) -> UIImage {
        let tint = course.color, line:UInt32 = 0x535785
        let sky:[UInt32] = [0x633586,0x872352,0x945239]
        let glow:[UInt32] = [0xb744c1,0xff5f99,0xff9c68]
        let k = course.rawValue
        var p = Pixels(180,242)
        for y in 0..<242 {
            let c = Art.mix(0x151132,sky[k],1-abs(Double(y)-20)/42)
            p.box(0,y,180,1,c)
        }
        let sun = [132,53,99][k]
        for j in -14...13 {
            let w = Int(sqrt(Double(196-j*j)))
            if j<3 || j%3 != 0 { p.box(sun-w,j+19,w*2,1,Art.mix(0xffe496,glow[k],Double(j+14)/25)) }
        }
        for x in stride(from:0,to:180,by:4) {
            p[x,1+(x*17+x*x/3)%16] = 0xffd6f0
            let y = 22+(x*13+x*x/3)%12
            p.box(x,y,5,72,0x493269)
        }
        let lamps:[UInt32] = [0xff70a4,0x6cfaee,0xffca4f]
        for i in 0..<24 {
            let x = i*8-3, y = 10+(i*79+i*i*7+k*11)%25, lamp = lamps[(i+k)%3]
            let wall:UInt32 = i%2 == 0 ? 0x182044:0x261737
            p.box(x,y,8,43,wall);p.box(x,y,8,1,0x673f75)
            if i%3 == 0 {
                p.box(x+2,y-3,3,4,wall);p.box(x+3,y-7,1,5,wall);p[x+3,y-7] = 0xff5882
            }
            for v in stride(from:y+2,to:66,by:3) {
                if (v+i)%3 != 1 { p.box(x+1,v,2,1,lamp) }
                p.box(x+5,v,2,1,(i+v)%4 == 0 ? 0x916dfd:0x423566)
            }
        }
        for y in stride(from:55,to:241,by:20) {
            p.box(0,y,180,19,0x101129);p.box(0,y+1,180,1,line)
            for x in [0,173] {
                p.box(x,y+4,8,8,0x31235e);p.box(x+1,y+5,6,5,0x0b0e21)
                p.box(x+2,y+6,2,3,tint);p.box(x+6,y+6,1,3,0x5850a5)
                for j in 0..<3 { p.box(x+2,y+13+j*2,4,1,line) }
            }
        }
        // Outer deck, guard rail, inlaid light strips and expansion joints.
        func rim(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ c:Int,_ color:UInt32) {
            for i in 0..<h {
                let inset = max(0,c-min(i,h-1-i))
                p.box(x+inset,y+i,w-inset*2,1,color)
            }
        }
        rim(5,23,170,216,9,0x070821)
        rim(6,24,168,212,9,line)
        rim(7,25,166,209,8,0x161031)
        rim(9,26,162,206,8,0x544775)
        rim(10,27,160,204,7,0x171631)
        rim(11,28,158,202,6,tint)
        rim(12,29,156,200,6,0x0f102c)
        for i in 0..<18 {
            for x in [7,170] {
                p.box(x,36+i*11,3,9,0x211c40)
                p.box(x,36+i*11,2,6,i%3 == 0 ? glow[k]:line)
            }
        }
        for x in [22,113] {
            for y in [25,231] {
                p.box(x,y,45,3,0x11122e)
                for i in 0..<8 {
                    p.box(x+i*5,y+1,4,1,i%3 == 0 ? 0xffbc63:tint)
                }
            }
        }
        let mid = Art.mix(0x101632,tint,0.085)
        for y in 33..<225 {
            for x in 16..<164 {
                let q = Double((x-90)*(x-90)+(y-129)*(y-129))
                var c = Art.mix(0x12102d,mid,1-q/17000)
                if (x/18+y/24)%2 == 1 { c = Art.mix(c,0x7258c9,0.045) }
                if x%18 == 0 || (y-9)%24 == 0 { c = Art.mix(c,tint,0.075) }
                if x%18 == 0 && (y-9)%24 == 0 { c = Art.mix(c,tint,0.29) }
                if (2450..<2540).contains(q) || (2850..<2900).contains(q) || abs(y-129)==1 {
                    c = Art.mix(c,tint,0.12)
                }
                p[x,y] = c
            }
        }
        for dx in [-1,1] {
            let x = 90+dx*68
            for y in [47,87,168,208] {
                for j in 0..<4 {
                    p.box(x+dx*(3-j),y+j,2,1,0x565286)
                    p.box(x+dx*(3-j),y+7-j,2,1,0x565286)
                }
            }
            for i in 0..<6 {
                p.box(90+dx*Int(30+i*5),38,3,1,0x505981)
                p.box(90+dx*Int(30+i*5),219,3,1,0x505981)
            }
        }
        for i in 0..<9 {
            let x = 86+i
            p.box(x,129-abs(i-4),1,1,line);p.box(x,129+abs(i-4),1,1,line)
        }
        return p.image()
    }

    private static func icon(_ course:RushCourse,lit:Bool) -> UIImage {
        var p = Pixels(41,41)
        let bumper = course == .rebound
        let hot:UInt32 = lit ? (bumper ? 0xffdb3f:course.color) : bumper ? 0xfe589a:0x697da8
        let dark = Art.mix(hot,0x171431,0.56)
        // Segmented pixel ring, lit back plate and beveled rim.
        for y in -19...19 {
            for x in -19...19 {
                let d = x*x+y*y
                guard d<=19*19 else { continue }
                var c:UInt32 = 0x080c22
                if d<=17*17 { c = dark }
                if d<=16*16 { c = hot }
                if d<=14*14 { c = 0x181a43 }
                if d<=12*12 {
                    if bumper { c = Art.mix(0x19143c,dark,Double(y+12)/25) }
                    else { continue }
                }
                if d>=15*15 && d<17*17 && y < -11 { c = 0xffffea }
                if (abs(y)<2 || abs(x)<2) && d>=16*16 { c = 0x161435 }
                p[x+20,y+20] = c
            }
        }
        if lit || bumper {
            let sprite:[String]
            switch course {
            case .relay:sprite = ["....ww....","....ww....","...wyyw...","..wyyyyw..","wwyyyyyyww","wwyyyyyyww","..wyyyyw..","...wyyw...","....ww....","....ww...."]
            case .rebound:sprite = [".....yyy..","....yyy...","...yyy....","..yyyy....",".yyyyyyyy.","....yyyy..","....yyy...","...yy.....","..yy......","..y......."]
            case .precision:sprite = ["..........","..yy..yy..","..yy..yy..","..yy..yy..","..yy..yy..","..yy..yy..","..yy..yy..","..yy..yy..","..yy..yy..",".........."]
            }
            p.stamp(15,15,sprite,["y":hot,"w":0xfffde3])
        }
        if lit {
            for i in 0..<4 {
                for j in 0...2 {
                    let x = [20+j,20,20-j,20][i],y = [20,20+j,20,20-j][i]
                    p[x,0] = hot;p[x,40] = hot;p[0,y] = hot;p[40,y] = hot
                }
            }
        }
        return p.image()
    }
}
