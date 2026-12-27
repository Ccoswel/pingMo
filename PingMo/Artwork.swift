import UIKit

// Small integer canvases keep every terrain detail on the same pixel grid.
struct Pixels {
    let w, h: Int
    var data: [UInt32]
    init(_ width:Int, _ height:Int) {
        w = width; h = height
        data = .init(repeating: 0, count: width * height)
    }
    subscript(x: Int, y: Int) -> UInt32 {
        get { x >= 0 && y >= 0 && x < w && y < h ? data[y*w+x] : 0 }
        set { if x >= 0 && y >= 0 && x < w && y < h { data[y*w+x] = newValue | 0xff000000 } }
    }
    mutating func box(_ x:Int, _ y:Int, _ width:Int, _ height:Int, _ color:UInt32) {
        for j in y..<(y+max(0,height)) { for i in x..<(x+max(0,width)) { self[i,j] = color } }
    }
    mutating func oval(_ x:Int, _ y:Int, _ rw:Int, _ rh:Int, _ color:UInt32) {
        for j in -rh...rh {
            let dx = Int((Double(rw)+0.3)*sqrt(max(0,1-pow(Double(j)/(Double(rh)+0.36),2))))
            box(x-dx,y+j,dx*2+1,1,color)
        }
    }
    mutating func stamp(_ x:Int, _ y:Int, _ rows:[String], _ colors:[Character:UInt32], scale:Int = 1) {
        for (j,row) in rows.enumerated() { for (i,c) in row.enumerated() {
            if let color = colors[c] { box(x+i*scale,y+j*scale,scale,scale,color) }
        }}
    }
    func image() -> UIImage {
        let bytes = data.withUnsafeBytes { Data($0) }
        let cg = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w*4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: [.byteOrder32Little, CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)],
            provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        return UIImage(cgImage: cg)
    }
    mutating func outlined(_ c:UInt32, _ width:Int, dy:Int = 0) {
        let src = data
        for y in 0..<h { for x in 0..<w where src[y*w+x] != 0 {
            for k in -width...width {
                let m = width >= 2 && abs(k) == width ? width-1 : width
                box(x-m,y+k+dy,2*m+1,1,c)
            }
        }}
        for i in data.indices where src[i] != 0 { data[i] = src[i] }
    }
}

enum Art {
    static let ink: UInt32 = 0x100c2a
    static let logo = wordmark(subtitle:true)
    static let international = wordmark(subtitle:false)
    private static func wordmark(subtitle:Bool) -> UIImage {
        var pic = Pixels(146, 67)
        // 碰 碰 兽
        for (x,y) in [(8,6),(53,3)] {
            func b(_ i:Int,_ j:Int,_ w:Int,_ h:Int) { pic.box(x+i,y+j,w,h,0xffda3f) }
            b(0,3,16,5); b(5,8,5,4); b(3,11,6,3); b(2,14,5,3); b(0,17,5,5)
            b(4,15,12,5); b(3,19,5,17); b(11,19,5,15); b(5,28,10,5)
            b(19,0,5,4); b(21,3,5,4); b(32,0,5,4); b(30,3,5,4)
            b(17,7,22,5); b(22,11,5,22); b(29,11,5,22)
            b(17,16,3,6); b(18,21,3,5); b(37,16,3,6); b(36,21,3,5)
            b(17,31,23,5)
        }
        let x = 98, y = 6
        func b(_ i:Int,_ j:Int,_ w:Int,_ h:Int) { pic.box(x+i,y+j,w,h,0xffda3f) }
        b(7,0,7,3); b(10,2,6,3); b(26,0,7,3); b(24,2,6,3)
        b(3,5,34,4); b(3,9,5,9); b(32,9,5,9); b(17,8,6,10)
        b(6,11,27,2); b(3,15,34,4); b(0,21,40,4)
        b(4,27,32,4); b(4,31,6,6); b(30,31,6,6); b(7,34,26,3)
        let base = pic
        for j in 0..<44 { for i in 0..<145 where base[i,j] != 0 {
            pic[i,j] = base[i,j-1] == 0 ? 0xffffff : (base[i,j+1] == 0 ? 0x009bd8 : j < 21 ? 0xfefff3 : (j < 26 ? 0x98ffff : 0x38f7ff))
        }}
        pic.outlined(ink, 2)
        pic.outlined(0xfb238b, 1, dy: 2)
        pic.outlined(ink, 1)
        var eng = Pixels(100,23)
        let font = [
            [".....",".....","####.","##.##","##.##","####.","##...","##..."],
            ["##","..","##","##","##","##","##"],
            [".....",".....","####.","##.##","##.##","##.##","##.##"],
            [".....",".....",".####","##.##","##.##",".####","...##",".###."],
            ["##...##","###.###","#######","##.#.##","##...##","##...##","##...##"],
            [".....",".....",".###.","##.##","##.##","##.##",".###."],
            ["##","##","##","##","##","..","##"]
        ]
        var u = 10
        for (i,letter) in font.enumerated() {
            eng.stamp(u,3,letter,["#":i == 6 ? 0xbfff34 : 0xff7ccc], scale:2)
            u += 2 + 2*letter[0].count
        }
        eng.outlined(ink, 2)
        eng.outlined(ink,1,dy:1)
        var title = Pixels(212,subtitle ? 93:51)
        for j in 0..<23 { for i in 0..<100 where eng[i,j] != 0 {
            let color:UInt32
            switch eng[i,j]&0xffffff {
            case 0xff7ccc: color = j<9 ? 0xffffff : (j<13 ? 0x76fcff : 0x17dafc)
            case ink: color = ink
            default: color = 0xe8ff44
            }
            title.box(2*i+(22-j)/2+5,2*j,2,2,color)
        }}
        title.outlined(0xff198b,2,dy:3)
        title.outlined(ink,1)
        if !subtitle { return title.image() }
        for j in 0..<47 { for i in 0..<146 where pic[i,j] != 0 {
            let color = pic[i,j]&0xffffff
            title[i+33,j+46] = (color == 0x38f7ff || color == 0x009bd8 || color == 0x98ffff) ? (j < 26 ? 0xffb8f4 : 0xff6dd6) : color
        }}
        return title.image()
    }
    static func mix(_ a:UInt32, _ b:UInt32, _ f:Double) -> UInt32 {
        var c:UInt32 = 0
        for k in [0,8,16] {
            let i = Double((a>>k)&255), j = Double((b>>k)&255)
            c |= UInt32(i + (j-i)*min(1,max(0,f)))<<k
        }
        return c
    }
}
