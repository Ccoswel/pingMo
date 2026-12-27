import UIKit

/// The landing deck sits at the same fractional height as the title scene's five critters.
enum NeonHome {
    static func image(_ size: CGSize) -> UIImage {
        let h = max(260, Int((size.height * 220 / max(1, size.width)).rounded()))
        var city = Skyline(h: h, pixels: Pixels(220, h))
        city.sky()
        city.towers()
        city.reflections()
        city.deck()
        return city.pixels.image()
    }

    private struct Skyline {
        let h: Int
        var pixels: Pixels
        var seed: UInt64 = 9873
        let aqua: UInt32 = 0x27f7fc, pink: UInt32 = 0xff268f
        let dark: UInt32 = 0x0b0923
        var pier: Int { h * 63 / 100 }

        mutating func random(_ n: Int) -> Int {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Int((seed >> 32) % UInt64(n))
        }

        func mix(_ a: UInt32, _ b: UInt32, _ n: Int) -> UInt32 {
            let t = UInt32(clamping: min(n, 256)), u = 256 - t
            let rb = ((a & 0xff00ff) * u + (b & 0xff00ff) * t) >> 8
            let g = ((a & 0xff00) * u + (b & 0xff00) * t) >> 8
            return (rb & 0xff00ff) | (g & 0xff00)
        }

        mutating func glow(_ x: Int, _ y: Int, _ rx: Int, _ ry: Int, _ tint: UInt32, _ power: Int) {
            for v in max(-ry, -y)...min(ry, h - y - 1) {
                let height = 256 - v * v * 256 / (ry * ry)
                for u in max(-rx, -x)...min(rx, 219 - x) {
                    let strength = height - u * u * 256 / (rx * rx)
                    if strength > 0 {
                        let alpha = power * strength * strength / 65536
                        pixels[x+u,y+v] = mix(pixels[x+u,y+v], tint, alpha)
                    }
                }
            }
        }

        mutating func sky() {
            let horizon = h * 46 / 100
            let dusk = h * 25 / 100
            for y in 0..<pier {
                let tone = y < dusk
                    ? mix(0x06071c, 0x24215f, y * 256 / dusk)
                    : mix(0x24215f, 0x9745d4, (y - dusk) * 256 / (horizon - dusk))
                pixels.box(0,y,220,1,tone)
            }
            glow(10, h / 3, 84, 83, 0x1649ed, 133)
            glow(205, h / 3, 85, 76, 0x5b33f8, 140)
            let radius = min(h / 11, 44), sun = h * 32 / 100 + radius
            glow(110, sun, 103, 78, 0xff2774, 222)
            glow(110, sun, 65, 59, 0xff773d, 188)
            for _ in 0..<154 {
                let x = random(220), y = random(sun)
                pixels[x,y] = mix(pixels[x,y], 0xa5bbff, 54 + random(170))
            }
            for (x,py) in [(28,13),(51,8),(82,11),(152,7),(183,17),(197,24),(55,29),(147,31),(41,34)] {
                let y = py * h / 100
                glow(x,y,6,6,0x4d7cff,158)
                pixels.box(x-1,y,3,1,0x66dfff)
                pixels.box(x,y-2,1,5,0x66dfff)
                pixels[x,y] = 0xffffff
            }
            for offset in -radius...radius {
                // Striping becomes coarser toward the horizon.
                let t = (offset + radius) * 80 / (2 * radius)
                if [24,30,36,37,43,44,50,51,52,58,59,60,61,67,68,69,70,71].contains(t) { continue }
                let w = Int(sqrt(Double(radius * radius - offset * offset)) + 0.5)
                let c = mix(0xffdf8a, 0xff1c89, t * 5)
                pixels.box(110-w,sun+offset,w*2+1,1,c)
            }
            // Ragged streaks of backlit haze.
            for _ in 0..<26 {
                let x = random(95) + (random(2) == 0 ? -5 : 132)
                let y = sun - 30 + random(70)
                let c = mix(pixels[x,y], 0xff8dbb, 95)
                pixels.box(x,y,random(24)+6,1,c)
                pixels.box(x+4,y-1,random(11),1,c)
            }
        }

        mutating func towers() {
            // Two separate skyline planes leave a low opening around the sun.
            for layer in 0...1 {
                var x = -3
                while x < 220 {
                    let width = 5 + random(10) + 4 * layer
                    let y = h * (46 + layer * 5) / 100 - abs(x - 110) / 3 - random(min(h/20,26))
                    let tint: UInt32 = layer == 0 ? 0x6232a1 : 0x262268
                    let c = mix(tint, 0xff5f9a, max(0,90-abs(x-110)) / (layer+1))
                    pixels.box(x,y,width,pier-y,c)
                    pixels.box(x+1,y-3,width/2,4,c)
                    if random(2) == 0 { pixels.box(x+3,y-11,1,11,c) }
                    for j in stride(from:y+2, to:pier, by:4) {
                        for i in stride(from:x+1, to:x+width-1, by:3) where random(4) == 0 {
                            pixels.box(i,j,2,1,mix(c, 0xff9ac4, random(172)))
                        }
                    }
                    x += width - 1
                }
            }
            tower(39, 35, 18, 0x292879, 0xe86aff)
            tower(163, 32, 21, 0x2d2377, 0x42eaff)
            tower(18, 25, 19, 0x171856, 0x2beaff)
            tower(184, 23, 22, 0x1f1250, 0xff288d)
            cable(-2, h*24/100, 48, h*35/100, 9)
            cable(-2, h*26/100, 48, h*35/100, 12)
            cable(169, h*31/100, 221, h*20/100, 13)
            cable(169, h*31/100, 221, h*22/100, 17)
            tower(-14, 16, 30, 0x0e0c32, pink)
            tower(205, 13, 29, 0x100d34, aqua)
            tower(20, 43, 25, 0x141046, 0x8272ff)
            tower(174, 41, 26, 0x15144b, 0xff549c)
            tower(-10, 37, 32, 0x080c2b, aqua)
            tower(197, 34, 30, 0x0b0c2a, pink)
            sign(x: 10, y:h*29/100, tint:pink, icon:[
                "#.......#", "##.....##", "#.#####.#", "#.......#", "#.#...#.#",
                "#.#...#.#", "#.......#", "#..#.#..#", ".#######."
            ])
            sign(x:191, y:h*26/100, tint:aqua, icon:[
                "....###..", "...###...", "..###....", ".#######.", "...####..",
                "...###...", "..###....", "..##.....", ".#......."
            ])
            for x in [0,184] {
                let y = h * (x == 0 ? 41 : 37) / 100
                let accent = x == 0 ? aqua : pink
                pixels.box(x,y,36,9,dark)
                pixels.box(x,y+1,36,1,accent)
                for u in 1...4 {
                    let shape = ["##..",".##.","..##",".##.","##.."]
                    pixels.stamp(x+u*6, y+3,shape,["#":accent])
                }
            }
            cable(-2,h*8/100,25,h*25/100,7)
            cable(194,h*23/100,221,h*9/100,6)
            pixels.box(0,pier-3,220,3,dark)
            for x in stride(from:1, to:220, by:6) {
                pixels.box(x,pier-2,4,1,random(2) == 0 ? pink : aqua)
            }
        }

        mutating func tower(_ x: Int, _ pct: Int, _ w: Int, _ wall: UInt32, _ tint: UInt32) {
            let y = h * pct / 100
            let right = x > 110
            let edge = right ? x : x+w-1
            let stem = right ? x + 5 : x + w - 6
            let light = mix(wall, tint, 68)
            pixels.box(x,y,w,pier-y,wall)
            pixels.box(x+3,y-5,w-7,5,wall)
            pixels.box(stem-1,y-10,3,7,wall)
            pixels.box(stem,y-22,1,13,wall)
            pixels.box(stem-2,y-13,5,1,light)
            pixels.box(stem-2,y-15,5,1,light)
            glow(stem,y-22,6,6,pink,144)
            pixels.box(stem,y-23,1,2,0xff97bf)
            pixels.box(right ? x : x+w-5, y,5,pier-y,light)
            pixels.box(edge,y,1,pier-y,mix(light,tint,94))
            pixels.box(x,y,w,1,tint)
            pixels.box(x,y+3,w,1,light)
            for j in stride(from:y+6, to:pier-4, by:5) {
                for i in stride(from:x+2, to:x+w-3, by:4) {
                    let color = random(6) == 0 ? tint : mix(wall, tint,random(72))
                    pixels.box(i,j,2,random(2)+1,color)
                }
                if random(7) == 0 { pixels.box(x,j+2,w,2,wall) }
            }
            let inset = right ? x+1 : x+w-4
            pixels.box(inset,y+2,3,39,wall)
            pixels.box(inset+1,y+4,1,28,tint)
            pixels.box(inset+1,y+34,1,4,tint)
            for j in stride(from:y+47, to:pier-15, by:33) {
                pixels.box(x-1,j,w+2,4,wall)
                pixels.box(x-1,j+1,w+2,1,light)
                pixels.box(x+1,j+2,w-4,1,tint)
            }
        }

        mutating func cable(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int, _ sag: Int) {
            var prior = y1
            for x in x1...x2 {
                let d = x2 - x1
                let y = y1 + (x-x1)*(y2-y1)/d + (x-x1)*(x2-x)*4*sag/(d*d)
                pixels.box(x,min(y,prior),1,max(1,abs(y-prior)),dark)
                prior = y
            }
        }

        mutating func sign(x: Int, y: Int, tint: UInt32, icon: [String]) {
            glow(x+7,y+8,23,26,tint,140)
            pixels.box(x-2,y-2,18,23,dark)
            pixels.box(x,y,14,19,tint)
            pixels.box(x+1,y+1,12,17,mix(dark,tint,45))
            pixels.stamp(x+3,y+3,icon,["#":tint])
            pixels.stamp(x+2,y+3,icon,["#":mix(tint,0xffffff,175)])
            pixels.box(x+2,y+14,10,1,tint)
            for dx in [2,5,10] { pixels.box(x+dx,y+16,2,1,tint) }
        }

        mutating func reflections() {
            // Sample the skyline in reverse, with broken horizontal bands on the water.
            for y in pier..<h {
                let d = y-pier
                let shift = random(5)-2
                let fade = 78 + 138*d/(h-pier)
                for x in 0..<220 {
                    let reflected = pixels[(x+shift+220)%220,pier-1-d]
                    pixels[x,y] = mix(reflected,0x070e2d,fade)
                }
                for _ in 0..<6 {
                    let x = random(220)
                    let glare: UInt32 = x < 110 ? 0x19d5ff : 0xff37bc
                    let amount = random(x < 28 || x > 192 ? 100 : 38)
                    pixels.box(x,y,2+random(12),1,mix(pixels[x,y],glare,amount))
                }
            }
            glow(109,pier+7,100,29,0x136dff,120)
            for x in [12,32,163,202] {
                let tone: UInt32 = x == 32 || x == 202 ? pink : aqua
                for _ in 1...43 {
                    let y = pier + random(h-pier)
                    pixels.box(x-4+random(9),y,2+random(9),1,mix(pixels[x,y],tone,random(156)))
                }
            }
        }

        mutating func deck() {
            let top = h * 46 / 100
            let bottom = h * 60 / 100 + 4
            let center = (top + bottom) / 2
            let height = bottom - top
            // Two anti-gravity thrusters under the cantilevered rim.
            for x in [57, 162] {
                glow(x,bottom+21,31,24,0x116ef7,190)
                glow(x,bottom+19,19,13,aqua,172)
                pixels.box(x-11,bottom+8,22,9,dark)
                pixels.box(x-9,bottom+17,18,1,0x38b5fe)
                pixels.box(x-7,bottom+18,14,1,0xd3ffff)
            }
            // The beveled front face has recessed vents and two light tracks.
            for x in 10...209 {
                let dx = min(x-10,209-x)
                let front = bottom - max(0,42-dx)*(bottom-center-5)/42
                pixels.box(x,front,1,15,dark)
                pixels.box(x,front+3,1,9,0x252860)
                pixels.box(x,front+11,1,1,0x453f9c)
                if dx < 32 || (dx > 48 && dx < 88) {
                    pixels.box(x,front+5,1,5,0x0e0b2d)
                    if dx % 9 < 7 {
                        pixels.box(x,front+6,1,2,0xf32394)
                        pixels[x,front+6] = 0xff81cf
                    }
                } else if dx % 4 < 2 {
                    pixels.box(x,front+5,1,5,dark)
                }
                if dx > 89 { pixels[x,front+12] = aqua }
            }
            for y in top...bottom {
                let span = abs(y-center)
                let left = 10 + max(0,span-5)*42 / (height/2-5)
                let inset = min(min(y-top,bottom-y) * 3/2, 110-left)
                for x in left..<(220-left) {
                    let dx = min(x-left,219-left-x)
                    let depth = min(inset, dx*3/4)
                    let c: UInt32
                    switch depth {
                    case 0: c = dark
                    case 1: c = 0xc3ffff
                    case 2: c = aqua
                    case 3: c = 0x166bdd
                    case 4...6: c = 0x242156
                    case 7: c = 0x8c65fe
                    case 8: c = 0x130f43
                    default:
                        let v = y-top
                        let lane = abs(x-110)*128 / (85+v)
                        if lane%22 == 0 || v%12 == 2 { c = 0x262565 }
                        else if lane%22 == 1 || v%12 == 3 { c = 0x554294 }
                        else { c = mix(0x26215f,0x4b3b8b,v*256/height) }
                    }
                    pixels[x,y] = c
                }
            }
            for x in [22, 188] {
                let shape = ["##....##",".##..##.","..####..","...##..."]
                pixels.stamp(x,center-4,shape,["#":pink])
                pixels.stamp(x,center+1,shape,["#":0xff91bc])
            }
            pixels.box(90,bottom+4,40,7,dark)
            for x in stride(from:94, to:128, by:5) {
                pixels.stamp(x,bottom+6,[".###","###."],["#":aqua])
            }
            for x in [42,178] {
                for i in 0..<4 {
                    let u = x + (x < 110 ? 1 : -1) * i * 4
                    pixels.stamp(u-2,bottom-14+i*2,[".##.","##.."],["#":0xffbd5d])
                }
            }
        }
    }
}
