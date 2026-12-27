import AppKit
import CoreText
import ImageIO
import SpriteKit

// macOS, no simulator. Pass a directory to also export a 240-frame board and GIF.
@main enum PersonalityCheck {
    static func main() throws {
        let originalLanguage = Language.selected
        defer { Language.selected = originalLanguage }
        for language in [Language.zh,.en,.ja,.tw] {
            Language.selected = language
            for mood in BeastMood.allCases {
                let lines = (0..<6).map { Personality.line($0,mood) }
                precondition(!lines.contains("") && Set(lines).count == 6)
            }
        }
        var cacheSlots = Set<Int>()
        for i in 0..<6 {
            for pose in 0..<4 {
                precondition(BeastArt.image(i,frame:pose).size == CGSize(width:32,height:32))
            }
            for mood in BeastMood.allCases {
                var frames = Set<Data>()
                for f in 0..<4 {
                    precondition(cacheSlots.insert(mood.tile(i,f)).inserted)
                    let base = BeastArt.expression(i,mood,frame:f)
                    let mark = BeastArt.accent(i,mood,frame:f)
                    let body = pixels(base,32)
                    let fx = pixels(mark,48)
                    let coverage = stride(from:3,to:body.count,by:4).filter { body[$0] > 0 }.count
                    precondition((450...900).contains(coverage))
                    precondition(body[3] == 0 && body[31*4+3] == 0)
                    precondition(fx[3] == 0 && fx[47*4+3] == 0)
                    let visible = stride(from:3,to:fx.count,by:4).filter { fx[$0] > 0 }.count
                    precondition((visible > 0) == (mood != .idle || f == 2))
                    precondition(visible < 140)
                    frames.insert(body + fx)
                    precondition(pixels(BeastArt.expression(i,mood,frame:f+4),32) == body)
                }
                precondition(frames.count == 4,"Duplicate poses for \(i), \(mood)")
                let samples = (0..<500).map { mood.frame(at:Double($0)/100,species:i) }
                precondition(Set(samples) == Set(0...3))
                let reduced = samples.map { mood.frame(at:Double($0),species:i,reduced:true) }
                precondition(Set(reduced).count == 1)
                let cards = (0..<60).map { mood.portrait(at:Double($0)*0.08,species:i,reduced:false) }
                precondition(cards.allSatisfy { (0...3).contains($0.frame) })
                if mood != .idle {
                    precondition(Set(cards.filter { $0.mood == mood }.map(\.frame)) == Set(0...3))
                }
                if mood == .impact { precondition(cards.contains { $0.mood == .recover }) }
                if mood == .charge { precondition(cards.contains { $0.mood == .dash }) }
                for t in [Double.infinity,Double.nan,-1,0,0.55,1.5] {
                    let still = mood.portrait(at:t,species:i,reduced:true)
                    precondition(still.mood == mood && still.frame == reduced[0])
                    precondition((0...3).contains(mood.frame(at:t,species:i)))
                }
            }
            trySprite(i)
            var actor = BeastPerformance(i)
            func pose(_ t:Double,_ speed:CGFloat=0,home:Bool=false,hit:Bool=false,boost:Bool=false,
                      dig:Bool=false,danger:Bool=false,reduce:Bool=false) -> BeastMood {
                actor.sample(t,speed:speed,home:home,digging:dig,impact:hit,dashing:boost,
                             danger:danger,reduce:reduce).mood
            }
            precondition(pose(0) == .idle)
            precondition(pose(0.1,boost:true) == .charge)
            precondition(pose(0.22,boost:true) == .dash)
            precondition(pose(0.23,hit:true,boost:true) == .impact)
            precondition(pose(0.25) == .impact)
            precondition(pose(0.40) == .recover)
            precondition(pose(0.62,400) == .dash)
            precondition(pose(0.70,400,home:true) == .idle)
            precondition(pose(0.71,400,danger:true) == .danger)
            precondition(pose(0.72,dig:true,danger:true) == .dig)
            actor.play(.surprise,at:1)
            precondition(pose(1.1,dig:true) == .surprise)
            precondition(pose(1.87) == .idle)
            actor.play(.victory,at:2)
            precondition(pose(3,reduce:true) == .victory)
            precondition(pose(3.8) == .idle)
            precondition((50...160).contains { pose(Double($0)/10) == .rest })
            precondition(pose(0) == .idle)
            actor.play(.surprise,at:1)
            precondition(pose(1,hit:true) == .impact)
            precondition(pose(1.16) == .surprise)
            precondition(pose(1.28,danger:true) == .danger)
            precondition(pose(1.50,hit:true) == .impact)
            precondition(pose(1.70) == .recover)
            precondition(pose(1.95) == .idle)
            precondition(pose(.nan) == .idle)
        }
        precondition(BeastPerformance(-1).species == 0 && BeastPerformance(6).species == 0)
        precondition(cacheSlots == Set(0..<240))
        print("Personality OK · 6 actors × 10 reactions × 4 frames, 4 languages, transitions, SpriteKit texture sharing, reduced motion")
        if CommandLine.arguments.count > 1 {
            try Board.export(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true))
        }
    }

    /// Exercise the actual nodes with no SKView, render loop or iOS simulator.
    static func trySprite(_ index:Int) {
        let face = SKSpriteNode(color:.clear,size:CGSize(width:64,height:64))
        let other = SKSpriteNode(color:.clear,size:CGSize(width:64,height:64))
        let one = Personality(index,face:face),two = Personality(index,face:other)
        let mark = face.children[0] as! SKSpriteNode
        precondition(mark.size.width == 96 && mark.isHidden)
        func paint(_ person:Personality,_ time:Double,dx:CGFloat = 400,dy:CGFloat = 0,reduced:Bool = false) {
            person.update(time,velocity:CGVector(dx:dx,dy:dy),home:false,digging:false,
                          impact:false,dashing:false,reduce:reduced)
        }
        paint(one,0);paint(two,0)
        precondition(face.texture != nil && face.texture === other.texture)
        precondition(face.texture?.filteringMode == .nearest)
        precondition(!mark.isHidden && mark.texture?.filteringMode == .nearest)
        precondition(mark.texture === (other.children[0] as! SKSpriteNode).texture)
        paint(one,0.1,dx:40,dy:400)
        precondition(abs(mark.zRotation - .pi/2)<0.001)
        paint(one,0.2,dx:403,dy:400)
        precondition(abs(mark.zRotation - .pi/2)<0.001)
        paint(one,0.3,dx:400,dy:100)
        precondition(abs(mark.zRotation)<0.001)
        paint(one,0.4,reduced:true)
        precondition(mark.isHidden)
        for k in 0..<360 { paint(one,0.5+Double(k)/120) }
        precondition(face.children.count == 1 && !mark.isHidden && !mark.hasActions())
        paint(one,4,dx:0,dy:0,reduced:true)
        precondition(mark.isHidden)
    }

    static func pixels(_ image:NSImage,_ side:Int) -> Data {
        let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil)!
        precondition(cg.width == side && cg.height == side && cg.bitsPerPixel == 32)
        precondition(cg.bytesPerRow == side*4)
        return cg.dataProvider!.data! as Data
    }
}

private struct Board {
    let context:CGContext
    let width:Int
    let height:Int
    static let names = ["Momo","Poko","Zip","Pip","Lulu","Bolt"]
    static let animal = ["橘猫","青蛙","兔子","小鸡","水螈","机械熊"]
    static let hues = [0xffaf5c,0x4afbb9,0xb497ff,0xffdc62,0xff88db,0x8beaff]
    static let labels = ["待机","惊喜","蓄力","冲刺","碰撞","回弹","危险","胜利","挖掘","休息"]
    static let eng = ["Idle","Treasure","Charge","Dash","Impact","Recover","Danger","Victory","Dig","Rest"]
    init(_ width:Int,_ height:Int) {
        self.width = width; self.height = height
        context = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                            space:CGColorSpace(name:CGColorSpace.sRGB)!,
                            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .none
        rect(0,0,width,height,0x101127)
    }
    func color(_ rgb:Int) -> NSColor {
        NSColor(srgbRed:CGFloat(rgb >> 16)/255,green:CGFloat((rgb>>8)&255)/255,
                blue:CGFloat(rgb & 255)/255,alpha:1)
    }
    func rect(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ rgb:Int) {
        context.setFillColor(color(rgb).cgColor)
        context.fill(CGRect(x:x,y:height-y-h,width:w,height:h))
    }
    func text(_ s:String,_ x:Int,_ y:Int,_ size:Int,_ rgb:Int,center:Bool=false) {
        let label = NSAttributedString(string:s,attributes:[
            .font:NSFont.systemFont(ofSize:CGFloat(size),weight:.bold),
            .foregroundColor:color(rgb)
        ])
        let line = CTLineCreateWithAttributedString(label)
        let shift = center ? Int(CTLineGetTypographicBounds(line,nil,nil,nil)/2):0
        context.textPosition = CGPoint(x:x-shift,y:height-y)
        CTLineDraw(line,context)
    }
    func pose(_ i:Int,_ mood:BeastMood,_ f:Int,_ x:Int,_ y:Int,_ scale:Int) {
        let base = BeastArt.expression(i,mood,frame:f)
        let mark = BeastArt.accent(i,mood,frame:f)
        rect(x+13*scale,y+39*scale,22*scale,2*scale,0x0b0f21)
        for (image,inset) in [(base,8),(mark,0)] {
            let cg = image.cgImage(forProposedRect:nil,context:nil,hints:nil)!
            let side = cg.width*scale
            context.draw(cg,in:CGRect(x:x+inset*scale,y:height-y-inset*scale-side,width:side,height:side))
        }
    }
    static func sheet() -> CGImage {
        let b = Board(2560,1240)
        b.text("pingMo!",34,62,45,0x7ffff4)
        b.text("碰碰兽",240,60,32,0xf5f6ff)
        b.text("角色动作原画  /  0.5.0",2180,57,28,0xa4accf)
        b.rect(32,90,2496,2,0x343752)
        for i in 0..<6 {
            let x = 162+396*i
            b.rect(x+4,116,6,31,hues[i])
            b.text(names[i],x+26,141,27,hues[i])
            b.text(animal[i],x+125,140,19,0xe1e5ff)
            for f in 0..<4 {
                b.text("0\(f+1)",x+52+96*f,178,17,0x959fc2,center:true)
            }
        }
        for mood in BeastMood.allCases {
            let m = mood.rawValue, y = 190 + m*102
            b.text(labels[m],34,y+44,25,0xf8f6ff)
            b.text(eng[m],34,y+70,17,0xb3bdde)
            for i in 0..<6 {
                let x = 162+396*i
                b.rect(x,y,392,98,m.isMultiple(of:2) ? 0x222748:0x1b1e3a)
                for f in 0..<4 { b.pose(i,mood,f,x+4+96*f,y+1,2) }
            }
        }
        return b.context.makeImage()!
    }
    static func export(_ directory:URL) throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let png = directory.appendingPathComponent("Beast-Motion.png")
        let image = NSBitmapImageRep(cgImage:sheet())
        try image.representation(using:.png,properties:[:])!.write(to:png,options:.atomic)
        let gif = directory.appendingPathComponent("Beast-Motion.gif")
        let dest = CGImageDestinationCreateWithURL(gif as CFURL,"com.compuserve.gif" as CFString,40,nil)!
        CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        let timings = [0.3,0.19,0.09,0.09,0.09,0.11,0.17,0.16,0.13,0.30]
        for mood in BeastMood.allCases {
            for f in 0..<4 {
                autoreleasepool {
                    let b = Board(1240,336), m = mood.rawValue
                    b.text("pingMo!",34,48,34,0x7ffff4)
                    b.text("碰碰兽",188,46,24,0xeff5ff)
                    b.text("\(labels[m])   /   \(eng[m])",1110,44,22,0xf4ecff,center:true)
                    for index in 0..<10 {
                        b.rect(34+118*index,68,110,4,index == m ? 0x49ffe2 : 0x333957)
                    }
                    for i in 0..<6 {
                        let x = 24+i*200
                        b.rect(x,90,192,224,0x202440)
                        b.pose(i,mood,f,x,86,4)
                        b.text(names[i],x+96,294,22,hues[i],center:true)
                    }
                    let options = [kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:timings[m]]]
                    CGImageDestinationAddImage(dest,b.context.makeImage()!,options as CFDictionary)
                }
            }
        }
        precondition(CGImageDestinationFinalize(dest))
        print("Exported \(png.lastPathComponent), \(gif.lastPathComponent)")
    }
}
