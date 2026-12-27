import SpriteKit

/// Reusable low-resolution street blocks and hand-pixelled rooftop landmarks.
enum NeonCity {
    private static let colors:[UInt32] = [0x19f5ff,0xff489a,0x71aeff,0xb88aff,0xffac39,0x4cfcc4,0xff6972]
    private static let ink:UInt32 = 0x090d22
    private static let lights:[UInt32] = [0x37f7ff,0xfc48bf,0x86ffe4,0xfed85c]
    private static func street(_ id:Int) -> UIImage {
        var p = Pixels(320,320)
        let hue = colors[id], dim = Art.mix(0x172245,hue,0.08), line = Art.mix(dim,hue,0.52)
        var seed = id*101+14
        func rand(_ n:Int) -> Int {
            seed = (seed*16807)%2147483647
            return seed%n
        }
        p.box(0,0,320,320,0x101129)
        for j in 0..<16 { for i in 0..<16 {
            let x = i*20, y = j*20
            let tile = Art.mix(0x14142c,dim,0.2+Double(rand(7))*0.086)
            p.box(x+1,y+1,19,19,tile)
            p.box(x+1,y+1,19,1,0x282844)
            if rand(4) == 1 {
                p.box(x+3,y+3,4,1,0x394263); p[x+8,y+3] = 0x394263
                p.box(x+15,y+18,3,1,0x111126)
            }
            if rand(10)==0 {
                for k in 0..<4 { p.box(x+5,y+6+k*2,11,1,0x10122a) }
            }
        }}
        // Asphalt, parallel kerb lights and dashed lane paint.
        for k in 0..<320 {
            for t in -53...53 where abs(t) < 47 || abs(t) > 49 {
                let n = abs(t)
                var color:UInt32?
                if n>49 && n<52 { color = k%50 < 40 ? line : 0x0c1126 }
                else if n>51 { color = 0x15132a }
                else if n>43 { color = 0x0b1126 }
                else if n>41 { color = 0x35385f }
                else if n<42 { color = Art.mix(0x15162f,dim,Double((k/12+t/13)%4+4)/12) }
                guard abs(k-160)>53 || n<41, let c = color else { continue }
                p[160+t,k] = c; p[k,160+t] = c
            }
            if abs(k-160) > 72 {
                let c:UInt32 = k%20 < 10 ? 0x656381 : 0x252b49
                p.box(k,159,1,2,c); p.box(159,k,2,1,c)
                if k%24==1 {
                    for t in [108,210] {
                        p.box(k,t,6,2,hue); p.box(t,k,2,6,hue)
                    }
                }
            }
        }
        for t in [95,214] {
            for i in 0..<10 {
                p.box(126+7*i,t,4,11,0x4a5374)
                p.box(t,126+7*i,11,4,0x4a5374)
            }
        }
        // Utility runs connect sidewalk vents, junction boxes and manholes.
        for x in [10,296] { for y in [14,265] {
            p.box(x-3,y-8,16,38,0x141326)
            for i in 0..<4 {
                p.box(x+i*3,y-6,2,34,i == 1 ? line : 0x323957)
                p.box(x-2,y+i*7,15,2,0x0d142b)
            }
        }}
        for _ in 0..<340 {
            let x = rand(320), y = rand(320)
            p.box(x,y,rand(5)+1,1,Art.mix(p[x,y],rand(4)==0 ? hue : 0x050521,0.117))
        }
        for i in [0,1] {
            let x = 131+i*58, y = 24+i*254
            for j in 0..<3 {
                let k = (1-i*2)*j*6
                p.stamp(x-4,y+k,["....#....","...###...","..#####..",".###.###.","###...###"],["#":line])
            }
        }
        // District marker inlaid into the intersection.
        for j in -42...42 { for i in -42...42 {
            let r = hypot(Double(i),Double(j))
            if abs(i)<2 || abs(j)<2 { continue }
            if (r>38 && r<39.3) || (r>33 && r<35 && abs(i)>19) {
                p[i+160,j+160] = r>38 ? line : Art.mix(0x121735,hue,0.29)
            }
        }}
        p.stamp(145,145,["#...#.....#...#",".#...#...#...#.","..#.........#..","...#.......#...","....#######....","...#########...","..###########..","..##..###..##..","..##..###..##..","...####.####...","....#######....",".....#####.....","....##...##....","..###.....###..","..##.......##.."],["#":Art.mix(0x161934,hue,0.16)],scale:2)
        return p.image()
    }
    private static func facade(_ id:Int,_ variant:Int) -> UIImage {
        var p = Pixels(76,80)
        let d:UInt32 = 0x11142b, shade:UInt32 = 0x242044, roof:UInt32 = 0x444474
        let neon = lights[(variant+id)%4], other = lights[(variant+id+1)%4]
        let light = Art.mix(roof,neon,0.45)
        func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ c:UInt32) { p.box(x,y,w,h,c) }
        func panel(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:UInt32) {
            box(x-1,y-2,w+2,h+4,ink);box(x-2,y-1,w+4,h+2,ink)
            box(x,y,w,h,color); box(x+1,y+1,w-2,h-2,d)
        }
        func fan(_ x:Int,_ y:Int,_ r:Int) {
            p.oval(x,y,r+2,r+2,ink); p.oval(x,y,r,r,light); p.oval(x,y,r-1,r-1,d)
            for i in 0..<6 {
                for j in 2..<r-1 {
                    let a = Double(i)*1.047+Double(j)*0.094
                    box(x+Int(cos(a)*Double(j))-1,y+Int(sin(a)*Double(j))-1,3,3,roof)
                }
            }
            p.oval(x,y,2,2,neon)
        }
        func lamps(_ x:Int,_ y:Int,_ w:Int) {
            for m in stride(from:x,to:x+w,by:6) {
                box(m,y,4,3,neon);box(m,y+1,4,1,0xf6ffff)
            }
        }
        func cat(_ x:Int,_ y:Int,_ c:UInt32,_ s:Int) {
            p.stamp(x,y,["##.......##","###.....###","###########","###########","##.#####.##","##.#####.##","#####.#####",".###.#.###.","..#######.."],["#":c],scale:s)
        }
        func label(_ x:Int,_ y:Int,_ rows:[String],_ c:UInt32) { p.stamp(x,y,rows,["#":c],scale:2) }
        // Shared beveled foundation, heavy lower facade, and reflected shop light.
        box(8,5,60,71,ink); box(3,10,70,62,ink);box(5,7,65,67,ink)
        box(6,12,64,57,shade); box(9,7,58,66,shade)
        box(6,14,4,52,light);box(66,14,4,52,0x302151)
        box(10,18,55,48,d)
        for i in 0..<8 { box(12+i*7,56,5,12,i%3==0 ? light : roof) }
        box(10,69,55,3,ink); lamps(11,70,51)
        box(8,9,58,38,roof);box(6,12,64,33,roof)
        box(8,10,57,2,light);box(9,45,57,3,ink)
        for i in 0..<4 { box(12,14+i*7,51,2,shade) }
        switch id {
        case 0: // noodle market
            panel(13,12,48,24,neon)
            p.stamp(26,14,["..#..#..#...",".#..#..#....","..#..#..#...","...........#",".........##.","############",".##########.","..########..","....####....","...######..."],["#":other],scale:2)
            for k in 0..<10 {
                box(8+6*k,39,6,14,k%2==0 ? 0xff487e : 0xffd2ac)
                box(8+6*k,51,6,4,k%2==0 ? 0xa33166 : 0xa6537b)
            }
            box(18,56,38,13,ink); box(20,57,34,8,0xff9950)
            for i in 0...3 { box(21+i*9,56,2,10,0x6b344a) }
            for x in [13,61] { p.oval(x,58,5,7,0xfa2955); box(x-2,54,2,8,0xffdd7d) }
        case 1: // arcade
            panel(11,12,53,31,neon);cat(22,14,other,3)
            panel(9,46,57,12,other)
            label(15,47,[".##..###..###...#..#..#","..#..#.#..#.#..#.#.#..#","..#..###..###..###..##.","..#..#....#.#..#.#..#..",".###.#....#.#..#.#..#.."],neon)
            box(22,61,32,13,ink);box(24,61,28,11,light);box(37,61,2,12,ink)
        case 2: // broadcast tower
            for x in [18,55] {
                box(x-3,5,7,51,ink);box(x-1,3,3,50,roof);box(x-1,0,3,7,other)
                for i in 0..<4 { box(x-6,9+i*6,13,2,neon) }
            }
            p.oval(37,32,18,16,ink);p.oval(37,30,16,13,light)
            p.oval(38,28,14,11,roof);p.oval(38,28,10,7,shade)
            for i in 0...12 { box(36+i,28-i,3,3,0xcbdeff) }
            p.oval(50,15,3,3,other)
            panel(19,49,36,15,light)
            for k in 0..<8 { let t = 2+k*7%10; box(22+4*k,62-t,2,t,neon) }
        case 3: // cooling plant
            for x in [22,52] { for y in [22,51] { fan(x,y,12) } }
            box(3,32,69,6,ink);box(3,33,69,2,neon)
        case 4: // drink dispensers
            fan(21,23,10)
            panel(39,10,23,19,light)
            for i in 0..<4 { box(41,12+i*4,19,2,roof) }
            for k in 0...1 {
                let x = 10+k*29
                panel(x,34,26,32,k == 0 ? neon : other)
                for i in 0..<3 { for j in 0..<4 {
                    box(x+3+j*5,37+i*6,3,4,lights[(i+j+k)%4])
                    box(x+3+j*5,37+i*6,2,1,0xffffff)
                }}
                box(x+4,58,12,5,shade); box(x+19,57,4,3,neon)
            }
        case 5: // sakura biotech greenhouse
            for k in 0...5 {
                box(13+k*9,29,8,36,0x176a83);box(14+k*9,29,2,35,0x57e0d1)
            }
            box(35,26,6,36,0x281631)
            for i in 0...20 {
                let x = 16+(i*27)%43,y = 14+(i*13)%23
                p.oval(x,y+3,10,10,0x7f297b); p.oval(x,y,9,8,0xe03794)
                p.oval(x-1,y-2,8,6,0xff6da9)
                box(x-5,y-5,4,2,0xffc6c3)
            }
            panel(22,54,31,13,neon)
            label(26,56,["..#...#...#.",".###.###.###","..#...#...#.","..#...#...#."],other)
        case 6: // stacked server racks
            for i in 0...2 { panel(12,11+i*18,52,14,light)
                for k in 0..<3 { box(16,14+k*3+i*18,28,1,roof) }
                lamps(47,15+i*18,10)
            }
        default: // late-night bar
            fan(20,20,9);fan(54,20,9)
            panel(8,30,60,22,neon)
            label(14,34,["######...####...######.","##...##.##..##..##...##","######..######..######.","##...##.##..##..##.##..","##...##.##..##..##..##.","######..##..##..##...##"],other)
            box(15,55,46,12,0x752a72)
            for k in 0..<7 { box(18+k*6,57,3,6,neon) }
        }
        return p.image()
    }
    static func install(in scene:SKScene) {
        scene.backgroundColor = UIColor(rgb:0x070a22)
        let roads = (0..<7).map { SKSpriteNode.pixel(street($0),width:City.tile) }
        let buildings = (0..<16).map { SKSpriteNode.pixel(facade($0%8,$0/8),width:140) }
        let root = SKNode(); root.zPosition = -70; scene.addChild(root)
        for y in 0..<7 { for x in 0..<7 {
            let road = roads[City.district(x,y)].copy() as! SKSpriteNode
            let s = City.tile
            road.position = CGPoint(x:CGFloat(x)*s+s/2,y:CGFloat(y)*s+s/2)
            road.size = CGSize(width:s+0.25,height:s+0.25); root.addChild(road)
        }}
        let halo = glow()
        for b in City.blocks {
            let node = buildings[b.kind+b.theme%2*8].copy() as! SKSpriteNode
            let r = b.rect
            node.position = CGPoint(x:r.midX,y:r.midY)
            node.size = CGSize(width:r.width+11,height:r.height+12)
            node.zPosition = 3
            let light = halo.copy() as! SKSpriteNode
            light.size = CGSize(width:r.width*2.05,height:r.height*2)
            light.position = CGPoint(x:r.midX,y:r.midY-12)
            light.color = UIColor(rgb:lights[(b.kind+b.theme%2)%4]);light.colorBlendFactor = 1
            light.zPosition = 2;light.alpha = 0.28;root.addChild(light)
            root.addChild(node)
            let led = SKSpriteNode(color:light.color,size:CGSize(width:16,height:3))
            led.position = CGPoint(x:r.midX,y:r.minY-1);led.zPosition = 4
            let t = Double(b.kind)*0.21+0.6
            led.run(.repeatForever(.sequence([.fadeAlpha(to:0.16,duration:t),.fadeIn(withDuration:0.46)])))
            root.addChild(led)
        }
        let l = City.span
        for i in 0..<4 {
            let edge = SKNode();edge.position = [CGPoint(x:0,y:0),CGPoint(x:l,y:0),CGPoint(x:l,y:l),CGPoint(x:0,y:l)][i]
            edge.zRotation = CGFloat(i)*(.pi/2);edge.zPosition = 5;root.addChild(edge)
            let line = SKSpriteNode(color:UIColor(rgb:0xfe177a),size:CGSize(width:l,height:8))
            line.position.x = l/2;edge.addChild(line)
            var p = Pixels(160,68)
            for k in 0..<16 {
                for j in 0..<6 { p.box(k*10+j,1+j,5,1,0xffbc53) }
                let h = (k*27+i*37)%23
                p.box(k*10,31+h,9,38,0x191541)
                for u in 0..<4 { p.box(k*10+2,33+h+u*5,5,2,(k+u)%3==0 ? 0x7034aa : 0x295791) }
            }
            let strip = SKSpriteNode.pixel(p.image(),width:320)
            for k in 0..<14 {
                let item = strip.copy() as! SKSpriteNode
                item.position = CGPoint(x:k*320+160,y:-72); edge.addChild(item)
            }
        }
    }
    static func glow() -> SKSpriteNode {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size:CGSize(width:96,height:96),format:format).image { ctx in
            let colors = [UIColor.white.cgColor,UIColor.white.withAlphaComponent(0.5).cgColor,UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,0.5,1])!
            let center = CGPoint(x:48,y:48)
            ctx.cgContext.drawRadialGradient(gradient,startCenter:center,startRadius:0,endCenter:center,endRadius:48,options:[])
        }
        let node = SKSpriteNode(texture:SKTexture(image:image));node.blendMode = .add
        return node
    }
}
