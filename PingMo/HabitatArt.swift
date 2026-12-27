import UIKit

/// A 200 × 176 px apartment drawn in the same palette as the street below.
/// Furnishings are cached separately so pet motion never repaints the room.
enum HabitatArt {
    private static let ink: UInt32 = 0x0c0a2b
    private static let cyan: UInt32 = 0x54f7ff
    private static let cache = NSCache<NSString,UIImage>()
    private static let thumbnails: [UIImage] = (0..<15).map { index in
        var config = CollectionBook.initialRoom
        config[index/3] = index
        let ranges = [(42,10,116,54),(52,66,96,45),(28,108,144,67),(3,50,43,56),(154,49,43,57)]
        let (x,y,w,h) = ranges[index/3]
        let image = room(config)
        guard let cropped = image.cgImage?.cropping(to:CGRect(x:x,y:y,width:w,height:h)) else { return image }
        return UIImage(cgImage:cropped)
    }
    static func thumbnail(_ i:Int) -> UIImage { thumbnails[i] }

    static let displays = [(53,40),(100,40),(147,40),(19,30),(181,30)]
    static func room(_ setup:[Int], decor:RoomDecor = RoomDecor()) -> UIImage {
        let key = (setup+decor.cacheKey).map(String.init).joined(separator:"-") as NSString
        if let cached = cache.object(forKey:key) { return cached }
        let lights = decor.color(.lights)
        let glow = lights ?? cyan
        let bounce = lights.map { Art.mix($0,0x362476,0.72) } ?? 0x493884
        var p = Pixels(200,176)
        p.box(0,0,200,176,ink)
        p.box(3,3,194,93,0x281e55)
        for x in stride(from:4,to:198,by:18) {
            p.box(x,4,1,88,0x433577)
            p.box(x+1,4,1,88,0x161030)
        }
        for y in [14,17,76,82,89] { p.box(0,y,200,2,0x130f35) }
        p.box(0,85,200,1,lights ?? 0x9265eb)
        p.box(0,92,200,2,lights ?? 0x56ddff)
        window(&p,setup[0],decor.color(.sky))
        finish(&p,.sky,decor)
        if let lights {
            p.box(35,6,130,1,lights)
            p.box(36,7,128,1,bounce)
            p.box(39,69,122,1,lights)
            p.box(36,68,128,1,bounce)
        }
        for x in [4,168] {
            p.box(x,6,28,5,bounce)
            p.box(x+3,8,22,2,lights ?? 0xf482d7)
            p.box(x+6,8,16,1,0xffedef)
            p.box(x+2,12,24,3,0x3e2e6f)
            p.box(x+2,18,24,27,ink)
            p.box(x+4,20,20,23,0x3f2c7c)
            p.box(x+5,21,18,21,0x24194d)
        }
        if decor.expansions < 1 {
            p.stamp(10,25,["##.....##","###...###","#########","##.###.##","#########","###.#.###",".#######."],["#":lights ?? 0xff76c8],scale:2)
        }
        if decor.expansions < 2 {
            p.stamp(176,23,["...###.","..###..",".###...","#######","..####.","..###..",".###...",".##...."],["#":glow],scale:2)
        }
        for x in [0,194] {
            p.box(x,0,6,100,ink)
            p.box(x+1,4,3,87,0x5e429c)
            p.box(x+2,16,1,40,lights ?? 0x9989ec)
            for y in [12,49,56,63] { p.box(x,y,6,2,0x24134f) }
        }
        for y in 96..<174 {
            let dy = y-96
            let c = Art.mix(lights == nil ? 0x513780 : bounce,0x231d54,Double(dy)/77)
            p.box(2,y,196,1,c)
            for j in -8...8 {
                let x = 100+j*(110+dy)/8
                if x>2 && x<197 { p[x,y] = 0x241947; p[x+1,y] = 0x583d8b }
            }
        }
        for y in [99,108,119,132,149,170] {
            p.box(2,y,196,1,0x120f35)
            p.box(2,y+1,196,1,0x654297)
        }
        for x in [3,188] {
            for y in stride(from:111,to:172,by:12) {
                p.box(x,y,9,7,0x1e1446)
                p.box(x+2,y+2,5,1,lights ?? 0x7a65c7)
                p.box(x+2,y+4,5,1,lights ?? 0x7a65c7)
            }
        }
        if let lights {
            p.box(15,171,170,1,lights)
            for x in [14,184] { p.box(x,112,1,60,bounce) }
        }
        finish(&p,.lights,decor)
        for (x,y) in displays.prefix(decor.capacity) {
            p.box(x-11,y+10,23,6,ink)
            p.box(x-14,y+12,29,3,lights == nil ? 0x6b43c7 : bounce)
            p.box(x-12,y+11,25,2,glow)
            p.box(x-5,y+13,11,1,0xf6fffc)
            p.box(x-13,y-10,1,20,lights ?? 0x7cc2ef)
            p.box(x+13,y-10,1,20,lights ?? 0x7cc2ef)
            p.box(x-13,y-11,6,1,glow)
            p.box(x+8,y-11,6,1,glow)
            for v in (y-10)..<(y+11) {
                for u in (x-12)...(x+12) {
                    p[u,v] = Art.mix(p[u,v],0x25246f,v%3==0 ? 0.61 : 0.76)
                    if let lights {
                        p[u,v] = Art.mix(p[u,v],lights,Double(v-y+10)*0.014)
                    }
                }
            }
        }
        rug(&p,setup[2]%3,decor.color(.rug))
        finish(&p,.rug,decor)
        sofa(&p,setup[1]%3,decor.color(.sofa))
        finish(&p,.sofa,decor)
        console(&p,setup[3]%3)
        plant(&p,setup[4]%3)
        let result = p.image()
        cache.countLimit = 20
        cache.setObject(result,forKey:key)
        return result
    }

    // Compose the texture on the same grid as the furniture. Clip each zone
    // before placing displays, pets or foreground props so their colors survive.
    private static func finish(_ p:inout Pixels,_ zone:RoomDecor.Zone,_ decor:RoomDecor) {
        guard let finish = decor.finish(zone),finish>0 else { return }
        let rects:[(Int,Int,Int,Int)]
        switch zone {
        case .lights:
            rects = [(6,7,24,4),(170,7,24,4),(35,6,130,2),(37,68,126,2),
                     (6,91,188,3),(14,111,2,60),(184,111,2,60),(15,170,170,2)]
        case .sky: rects = [(39,10,122,55)]
        case .sofa: rects = [(63,73,35,16),(102,73,35,16),(69,92,29,5),(102,92,29,5)]
        case .rug: rects = [(39,114,122,51)]
        }
        for (u,v,w,h) in rects {
            for y in v..<(v+h) {
                for x in u..<(u+w) {
                    if zone == .rug {
                        let dx = x-100,dy = y-139
                        if dx*dx*625 + dy*dy*3721 > 3721*625 { continue }
                    }
                    let src = p[x,y]
                    switch finish {
                    case 1:
                        // Fine diffused light with irregular frosted grains.
                        if (x*71+y*23+x*y*7)%13 < 3 { p[x,y] = Art.mix(src,0xfff9fd,0.23) }
                    case 2:
                        let delta = abs((x%8)-4)
                        if (y+delta).isMultiple(of:5) { p[x,y] = Art.mix(src,0x241034,0.38) }
                        if (y+delta+1).isMultiple(of:5) { p[x,y] = Art.mix(src,0xefdfff,0.13) }
                    default:
                        let stripe = (x+y/2)%23
                        if stripe == 3 || stripe == 5 { p[x,y] = Art.mix(src,0xfff1ec,0.36) }
                        else if stripe == 6 { p[x,y] = Art.mix(src,0x4efff1,0.35) }
                    }
                }
            }
        }
        if decor.sparkles(zone) {
            for (x,y) in glints(zone) {
                p.stamp(x-2,y-2,["..x..","..#..","x###x","..#..","..x.."],["#":0xffffff,"x":0xffc4fd])
            }
        }
    }

    static func glints(_ zone:RoomDecor.Zone) -> [(Int,Int)] {
        switch zone {
        case .lights: return [(20,9),(179,9),(32,93),(167,93),(50,171),(111,171),(151,171)]
        case .sky: return [(52,20),(86,23),(108,17),(129,45),(158,14)]
        case .sofa: return [(69,74),(93,83),(113,75),(133,78)]
        case .rug: return [(53,133),(74,123),(94,147),(138,132),(112,161)]
        }
    }

    private static func window(_ p:inout Pixels,_ variant:Int,_ dye:UInt32?) {
        let shade = dye.map { Art.mix(0x120936,$0,0.18) } ?? [0x151362,0x682178,0x0d1549][variant]
        let horizon:UInt32 = dye ?? [0xf46abb,0xffb043,0x41facc][variant]
        p.box(33,4,134,72,ink)
        p.box(35,7,130,68,0x533b93)
        p.box(37,8,126,64,ink)
        for y in 10..<66 {
            p.box(39,y,122,1,Art.mix(shade,horizon,Double(y-10)/40))
        }
        let sunX = [124,82,117][variant]
        let color:[UInt32] = [0xffecd5,0xffe87d,0xe5fffd]
        p.oval(sunX,26,11,11,color[variant])
        if variant == 0 { p.oval(sunX-4,24,9,9,Art.mix(shade,horizon,0.26)) }
        if variant == 1 {
            for j in [29,32,35] { p.box(sunX-11,j,23,1,dye ?? 0xe55b5a) }
        }
        if variant == 2 {
            for x in 40..<160 {
                let y = Int(21+sin(Double(x)*0.092)*6)
                for j in 0...11 {
                    p[x,y+j] = Art.mix(p[x,y+j],dye ?? 0x39fabc,(1-Double(j)/12)*0.49)
                }
            }
        }
        for i in 0..<42 {
            let x = 41+(i*71)%117, y = 11+(i*13)%27
            p[x,y] = 0xffeffe
            if i%11 == 0 { p.box(x-1,y,3,1,0x95fff2);p.box(x,y-1,1,3,0xcbffff) }
        }
        for layer in 0...1 {
            for i in 0...14 {
                let x = 39+i*8
                let y = 31 + (i*23+i*i*3+layer*19)%16+layer*10
                let color:UInt32 = layer==0 ? (dye.map { Art.mix(0x171044,$0,0.31) } ?? 0x502974) : 0x19164a
                p.box(x,y,8,66-y,color)
                p.box(x+1,y-2,4,2,color)
                if i%3 == 1 { p.box(x+1,y-8,1,8,color); p[x+1,y-8] = 0xff71bc }
                for j in stride(from:y+2,to:64,by:4) {
                    p.box(x+1,j,2,2,(i+j)%3==1 ? 0x77edf8 : 0xff8fb9)
                    p.box(x+5,j,1,2,(i+j)%4==1 ? 0xffbc69 : 0x855adb)
                }
            }
        }
        for x in [73,126] {
            p.box(x,10,3,57,0x0a1232)
            p.box(x,10,1,57,0x6b479e)
        }
        p.box(33,66,134,6,ink)
        p.box(35,67,130,2,0x7957bb)
        p.box(39,69,122,1,0x4beee8)
        p.box(81,6,38,3,0x50266f)
        p.box(82,6,36,1,0xff66bb)
    }

    private static func sofa(_ p:inout Pixels,_ i:Int,_ dye:UInt32?) {
        var c:[UInt32] = [0xdf4c99,0x268eb0,0xf07445]
        var light:[UInt32] = [0xff91bc,0x58eeed,0xffbf71]
        var dark:[UInt32] = [0x8b327b,0x394888,0xb13952]
        if let dye {
            c[i] = Art.mix(dye,0x2e154c,0.18)
            light[i] = Art.mix(dye,0xfff8ff,0.33)
            dark[i] = Art.mix(dye,0x231045,0.52)
        }
        p.oval(100,104,48,6,0x1a123d)
        p.box(59,71,82,32,ink);p.box(62,68,76,36,ink)
        for x in [62,101] {
            p.box(x,73,37,24,dark[i])
            p.box(x+2,70,33,19,light[i]);p.box(x+1,73,35,15,c[i])
            for u in [x+10,x+25] { p.box(u,78,2,3,dark[i]); p.box(u,81,2,1,light[i]) }
            p.box(x,90,37,6,light[i]);p.box(x,92,37,5,c[i])
            p.box(x,98,37,3,dark[i])
        }
        for x in [54,132] {
            p.box(x,85,14,17,ink);p.box(x+2,82,10,23,ink)
            p.box(x+2,85,10,13,c[i]);p.box(x+2,84,10,3,light[i])
            p.box(x+2,96,10,4,dark[i]);p.box(x+4,101,6,1,cyan)
        }
        // Unique cushions keep sofa designs distinct even under the same dye.
        for x in [70,117] {
            switch i {
            case 1:
                p.stamp(x,78,["..########..",".#wwwwwwww#.","#wbbbwwbbbb#","#wbwbwwbwbw#","#wbbwwwwbbb#","#wbwbwwbwbw#","#wbbbwwbbbb#",".#bbbbbbbb#.","..########.."],["#":ink,"w":0xf0ffff,"b":0x32c2de])
            case 2:
                p.oval(x+5,83,6,5,ink)
                p.oval(x+5,83,5,4,0xffe585)
                p.oval(x+5,83,4,3,0xff7454)
                p.box(x+5,80,1,7,0xfff5bc)
                p.box(x+1,83,9,1,0xfff5bc)
            default:
                p.stamp(x,79,["..#########.",".#wwwwwwwww#","#wLLHHHHHHH#","#wLHYYYYHHH#","#wLHYYYYHHH#","#wHHHYYHHHH#",".#HHHHHHH##.","..#######..."],["#":ink,"w":0xfff8d2,"L":0xffeaa2,"H":0xffd059,"Y":0xff705b])
            }
        }
    }

    private static func rug(_ p:inout Pixels,_ i:Int,_ dye:UInt32?) {
        var c:[UInt32] = [0x784ed1,0x313777,0x1b8ca9]
        var l:[UInt32] = [0xb884ff,0xff60bd,0x87fff6]
        if let dye {
            c[i] = Art.mix(dye,0x26153d,0.38)
            l[i] = Art.mix(dye,0xfffdff,0.30)
        }
        for (x,y) in [(72,31),(70,30),(66,28),(63,26),(61,25)] {
            p.oval(100,139,x,y,x==72 ? ink : x==70 || x==63 ? l[i] : c[i])
        }
        switch i {
        case 0:
            p.stamp(78,128,["##.......##","###.....###","###########","##.#####.##","#####.#####",".###.#.###.","..#######.."],["#":dye ?? 0x9660e4],scale:4)
        case 1:
            p.oval(100,139,24,16,dye ?? 0xfa7abd)
            p.oval(100,139,19,13,dye == nil ? 0x9849ce : c[i])
            for x in 64..<138 {
                let y = 139-(x-100)/4
                p.box(x,y,1,3,0xffcb60)
            }
        default:
            for x in 42...158 {
                for y in 116...162 where ((x/8)+(y/6)).isMultiple(of:2) {
                    if p[x,y] & 0xffffff == c[i] { p[x,y] = dye.map { Art.mix(c[i],$0,0.57) } ?? 0x357eb3 }
                }
            }
        }
    }

    private static func console(_ p:inout Pixels,_ i:Int) {
        p.oval(24,102,20,4,0x151039)
        p.box(7,60,34,43,ink)
        p.box(9,62,30,35,0x6150a7)
        p.box(11,64,26,31,0x211443)
        p.box(9,98,30,2,0x362970)
        if i == 0 {
            for x in [17,31] {
                p.oval(x,84,6,6,0x5c458e)
                p.oval(x,84,4,4,0x111035)
                p.oval(x,84,2,2,0xff83d7)
            }
            for x in 0..<8 {
                let height = 2+(x*5)%9
                p.box(13+3*x,76-height,2,height,x.isMultiple(of:2) ? cyan : 0xfe57be)
            }
            p.box(15,56,19,4,ink); p.box(17,57,15,1,0xd98cff)
        } else if i == 1 {
            p.box(5,52,38,14,ink);p.box(7,54,34,8,0xc93279)
            for x in 0..<5 { p.stamp(10+6*x,56,["#.#",".#.","#.#"],["#":0xffffb3]) }
            p.box(12,67,24,14,0x294a87)
            p.stamp(18,69,["..#..#..","...##...",".######.","###..###","########",".#....#.","#.#..#.#"],["#":0x91ffd6])
            p.box(5,84,38,8,ink);p.box(7,85,34,4,0x8960dd)
            p.box(13,80,2,6,ink);p.oval(14,80,2,2,0xff605e)
            p.box(29,85,3,2,0xff7da1);p.box(34,85,3,2,0x78eeff)
        } else {
            p.box(8,62,32,25,0x3282c0);p.box(8,63,32,2,cyan)
            p.box(8,86,32,2,0xd5919a)
            for x in [11,14,35,36] { p.box(x,75+x%6,2,7,0x52fb98) }
            p.stamp(16,69,["...####..#",".##wwHH##H","#wwH#HHHHH",".##HHHH##H","...####..#"],["#":0xc1434d,"w":0xfff0d3,"H":0xffb253])
            p.stamp(25,78,["#..###..","H##HHH#.","HHHH#HH#","H##HHH#.","#..###.."],["#":0xed5f81,"H":0xffd151])
            p.box(13,91,22,2,0xf84b9a)
        }
    }

    private static func plant(_ p:inout Pixels,_ i:Int) {
        p.oval(175,102,18,4,0x161336)
        let c:[UInt32] = [0x3aef9e,0xff80c3,0x38dcde]
        let d:[UInt32] = [0x108489,0xc84891,0x3172c9]
        p.box(173,61,4,26,0x753d74)
        let leaves = i==1 ? [(164,72),(177,76),(170,61),(187,65),(173,67),(176,56)] :
                     (i==0 ? [(164,72),(184,75),(168,62),(183,65),(176,56)] : [(165,70),(184,62),(175,58)])
        for (x,y) in leaves {
            let r = i == 2 ? 5 : 8
            p.oval(x,y+1,r+1,r+2,ink)
            p.oval(x,y+1,r,r,d[i])
            p.oval(x,y-2,r-1,r-2,c[i])
            p.box(x-3,y-5,4,2,0xe7ffc7)
        }
        if i == 2 {
            p.box(170,59,10,23,0x1caabb);p.box(172,58,2,25,0x80fff3)
            p.box(161,71,10,6,0x29c0ce);p.box(180,66,8,6,0x29c0ce)
            p.oval(175,52,4,3,0xf25398)
        }
        p.box(164,84,22,18,ink);p.box(162,81,26,8,ink)
        p.box(166,85,18,14,0xae78d5)
        p.box(166,85,5,14,0xe69cec)
        p.box(164,83,22,4,0xffbbdf)
        p.box(170,92,10,2,0xffd4e1)
    }
}
