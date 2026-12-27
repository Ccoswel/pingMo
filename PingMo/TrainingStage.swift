import SwiftUI

/// The dojo uses a fixed pixel grid. Movement is projected onto the lower
/// platform so the skyline stays still even when the handset is tilted.
struct TrainingStage: View {
    let course: TrainingCourse
    let beast: Int
    let demo: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let offset = reduced ? 0.0 : sin(course.clock * 4)
            let digging = course.phase == .dig && course.strength > 0.14
            let jump = reduced ? 0 : (digging ? abs(sin(course.clock * 16)) * -5 : course.hop * 18)
            let x = w * course.x, y = h * course.y
            let size = min(w * 0.196, h * 0.312)
            let done = course.phase == .complete
            let bump = course.phase == .collision && (0.14...0.3).contains(course.age)
            ZStack {
                art(Self.backdrop, w, h).position(x: w/2, y: h/2)
                if course.phase == .tilt || course.phase == .gate {
                    let left = course.phase == .gate
                    let target = w * course.targetX
                    PixelsImage(Self.landing, size * 1.49)
                        .shadow(color: .green.opacity(0.42), radius: 8)
                        .position(x: target, y: h * 0.63 + size * 0.32)
                    PixelsImage(Self.flag, size * 0.73)
                        .position(x: target, y: h * 0.63 - size * 0.39 + offset * 3)
                    if !course.inside {
                        PixelsImage(Self.chevrons, size * 0.65)
                            .scaleEffect(x: left ? -1 : 1, y: 1)
                            .position(x: (x + target) * 0.5 + offset * (left ? -3 : 3), y: h * 0.64)
                    }
                }
                if course.phase == .dash || course.phase == .collision {
                    let rebound = reduced || course.phase != .collision ? 0 : min(1, max(0, (course.age-0.14)*3.8))
                    face((beast+1)%6, size*0.91, bump ? .impact : .idle, course.age-0.14)
                        .opacity(1 - rebound).position(x: w * (0.27 - rebound * 0.22), y: h * 0.63)
                    if course.phase == .dash {
                        PixelsImage(Self.bolt, size * 0.43)
                            .position(x: w * 0.458, y: h * 0.62 + 3 * offset)
                    }
                }
                if course.phase == .dig || course.phase == .stop {
                    let ground = course.phase == .stop
                    PixelsImage(Self.seam, w * 0.42).position(x: x, y: h * 0.82)
                    if digging {
                        ForEach(0..<8, id: \.self) { i in
                            let spin = reduced ? 0.5 : (course.clock * 2 + Double(i)/8).truncatingRemainder(dividingBy: 1)
                            let side = i%2 == 0 ? -1.0 : 1.0
                            Rectangle().fill(i%3 == 0 ? Color.golden : Color.hex(0xff9661))
                                .frame(width: 5, height: 5)
                                .position(x: x + side * size * (0.33 + spin * 0.55),
                                          y: h*0.79 - sin(spin * .pi) * h * 0.21)
                        }
                    }
                    PixelsImage(ground ? Self.pause : Self.pick, size*0.89)
                        .rotationEffect(.degrees(ground || reduced ? 0 : sin(course.clock*7)*9))
                        .position(x: w*0.287,y: h*0.60)
                }
                PixelsImage(Self.shadow, size*0.91).opacity(0.73)
                    .position(x: x, y: y + size*0.39)
                trainee(size)
                    .rotationEffect(.degrees(digging && !reduced ? cos(course.clock*14)*6 : 0))
                    .position(x: x, y: y - jump - abs(offset) * 1.8)
                if bump {
                    PixelsImage(Self.hit, size * 0.84).position(x: w * 0.35, y: h*0.54)
                }
                if done {
                    PixelsImage(BeastArt.item(Treasure.milestoneStyle),size*1.18)
                        .shadow(color: Color.golden.opacity(0.62), radius: 12)
                        .position(x: w*0.639, y: h*0.54+offset*5)
                    ForEach(0..<8,id: \.self) { i in
                        let a = Double(i) * .pi / 4 + (reduced ? 0 : course.clock * 0.32)
                        PixelsImage(Self.spark, i%2 == 0 ? 14 : 10)
                            .position(x: w*0.639 + cos(a)*size*0.89, y: h*0.54 + sin(a)*size*0.85)
                    }
                }
                HStack(spacing: 5) {
                    Rectangle().fill(demo ? Color.golden : Color.neon).frame(width: 6, height: 6)
                    Text(demo ? L("演示","DEMO","デモ","示範") : L("体感","LIVE","実践","體感"))
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                }.foregroundStyle(.white).padding(.horizontal, 10).frame(height: 23)
                    .background(Cut(c: 2).fill(Color.ink.opacity(0.89)))
                    .frame(maxWidth:.infinity, maxHeight:.infinity, alignment:.topLeading)
                    .padding(12)
            }.frame(width: w, height: h)
        }.clipShape(Cut(c: 6))
            .overlay(Cut(c: 6).stroke(Color.hex(0x8279dd), lineWidth: 2))
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    @ViewBuilder
    private func trainee(_ size: CGFloat) -> some View {
        switch course.phase {
        case .complete:
            BeastReaction(beast, .victory, size: size)
        case .stop:
            face(beast, size, .surprise, course.age)
        case .dig where course.strength >= 0.14:
            face(beast, size, .dig, course.age)
        case .collision where course.age < 0.14:
            face(beast, size, .dash, course.age)
        case .collision where course.age < 0.30:
            face(beast, size, .impact, course.age-0.14)
        case .collision:
            face(beast, size, .recover, course.age-0.30)
        default:
            face(beast, size, course.hopping ? .charge : .idle, course.clock)
        }
    }

    private func face(_ i: Int, _ size: CGFloat, _ mood: BeastMood, _ time: Double) -> some View {
        let frame = mood.frame(at: time, species: i, reduced: reduced)
        return PixelsImage(BeastArt.expression(i, mood, frame: frame), size)
    }

    private func art(_ image: UIImage, _ w: CGFloat, _ h: CGFloat) -> some View {
        Image(uiImage: image).interpolation(.none).resizable().frame(width: w, height: h)
    }

    private static let backdrop: UIImage = {
        var p = Pixels(180, 114)
        for y in 0..<52 {
            p.box(0,y,180,1,Art.mix(0x171f52,0xbd4398,Double(y)/56))
        }
        for i in 0..<41 {
            let x = (i*137+13)%180, y = (i*37+11)%35
            p[x,y] = i%4 == 0 ? 0xffffcf : 0x817bd8
            if i%11 == 0 { p.box(x,y-1,1,3,0xefd2ff); p.box(x-1,y,3,1,0xefd2ff) }
        }
        p.oval(129,22,16,16,0xff84b1)
        p.oval(129,21,14,14,0xffdda7)
        for k in 0..<5 {
            let half = 14-k
            p.box(129-half,21+k*3,2*half+1,1+k/3,0xec67a1)
        }
        for i in 0..<21 {
            let x = 9*i, y = 19+(i*31)%19
            p.box(x,y,9,52-y,0x462b74)
            p.box(x+1,y+1,7,1,0xb457bd)
            for j in 0..<4 { p.box(x+3,y+4+j*3,4,1,j%3 == 0 ? 0xffae9d : 0x716bbb) }
        }
        for i in 0..<12 {
            let x = 16*i-5, y = 31+(i*19)%12
            let hue:UInt32 = i%3 == 1 ? 0x4fe9fe : 0xfb68c9
            p.box(x,y,15,55-y,0x14153b)
            p.box(x+1,y+1,13,2,0x372663)
            p.box(x+4,y-3,8,3,0x211f4b)
            if i%2 == 1 { p.box(x+8,y-12,1,12,0x28204b);p.box(x+8,y-12,1,2,hue) }
            for j in 0..<3 { for k in 0..<4 {
                if (i*13+j*7+k)%3 == 1 { p.box(x+2+3*k,y+5+j*4,2,2,hue) }
            }}
        }
        p.box(0,50,180,64,0x0d1430)
        for i in 0..<15 {
            p.box(12*i,51,9,1,i%4==0 ? 0xf95fcd : 0x6e6aba)
            p.box(12*i+3,55,6,1,0x31e7f8)
        }
        // Anti-slip training mat with perspective lanes and bevelled rim.
        for y in 57..<108 {
            let value = Art.mix(0x223863,0x302153,Double(y-57)/51)
            p.box(0,y,180,1,value)
            for lane in -5...5 {
                let x = 90+Int(Double(lane)*(16+Double(y-57)*0.3))
                p[x,y] = 0x474573
            }
        }
        for y in [58,66,77,91,107] { p.box(0,y,180,1,0x454579) }
        p.box(0,108,180,1,0x7056c8)
        for x in stride(from: 2, to: 180, by: 12) {
            p.box(x,111,7,1,0x4df6ed)
            p.box(x,100,6,1,0x675994)
        }
        for side in [0,174] {
            p.box(side,56,6,52,0x18173c)
            for i in 0..<5 {
                for y in 0..<4 { p.box(side+1+y/2,60+i*10+y,2,1,0xff5bb2) }
            }
        }
        return p.image()
    }()

    private static func icon(_ art: [String], tint: UInt32 = 0x48ffc4) -> UIImage {
        var p = Pixels((art.map(\.count).max() ?? 10)+4,art.count+4)
        p.stamp(2,2,art,["#":tint,"w":0xfffeeb,"y":0xffc544,"d":0x454687,"p":0xff4f9e])
        p.outlined(0x0d1336,1)
        return p.image()
    }

    private static let shadow: UIImage = {
        var p = Pixels(32,9)
        p.oval(16,4,15,4,0x0b0d28)
        return p.image()
    }()
    private static let landing: UIImage = {
        var p = Pixels(48,22)
        p.oval(24,11,23,10,0x0a6048);p.oval(24,10,22,9,0x58ff91)
        p.oval(24,10,20,8,0x094e4d);p.oval(24,10,16,6,0x0e7365)
        p.box(20,18,9,2,0xdeffbd);p.box(2,9,2,3,0xdeffbd);p.box(44,9,2,3,0xdeffbd)
        return p.image()
    }()
    private static let flag = icon([
        ".......ww.......","......w##w......",".....w####w.....","....w######w....","...w########w...",
        "..w##########w..",".w############w.","wwwww######wwwww","....w######w....","....w######w....",
        "....wwwwwwww....","................",".....######....."
    ],tint: 0x50ff86)
    private static let chevrons = icon(["##....##....",".##....##...","..##....##..","...##....##.",
                                       "..##....##..",".##....##...","##....##...."],tint: 0xdeff42)
    private static let bolt = icon(["....###","...###.","..###..",".######","..####.","...##..","..##...",".##....","#......"],tint:0xe2ff4b)
    private static let pause = icon(["###..###","###..###","###..###","###..###","###..###","###..###","###..###","###..###"],tint:0xffdb56)
    private static let spark = icon(["..#..","..#..","##w##","..#..","..#.."],tint:0xffed66)
    private static let hit = icon(["...y....y...",".y.yy..yy.y.","..yyywwyyy..","..yywwwwyy..",
                                   "yyywwwwwwyyy","..yywwwwyy..","..yyywwyyy..",".y.yy..yy.y.","...y....y..."])
    private static let pick = icon(["......wwwww...",".....w###www..","....w#####ww..","....d##yy##ww.",
                                    ".....dyydd##w.",".....yyyddd#w.","....yyy.....w.","...yyy........",
                                    "..yyy.........",".yyy..........",".yy..........."],tint:0x85f2ff)
    private static let seam = icon(["...y...........y.......","..yyy..yy..d..yyy..yy..","yyyyyyyyyyyyyyyyyyyyyyy",
                                     ".ddddddddddddddddddddd.","..ddddddddddddddddddd.."])
}
