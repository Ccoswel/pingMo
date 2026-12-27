#if os(iOS)
import UIKit
#else
import AppKit
typealias UIImage = NSImage
private extension NSImage {
    convenience init(cgImage: CGImage) {
        self.init(cgImage: cgImage, size: .init(width: cgImage.width, height: cgImage.height))
    }
}
#endif

/// Original 1× artwork. Each character in a pattern describes one pixel, top to bottom.
enum BeastArt {
    private static let bodies = (0..<6).map { species in
        (0..<4).map { pose in drawBeast(species, pose: pose) }
    }
    private static let sprites = bodies.map { $0.map { $0.finish() } }
    private static let accessories = Treasure.names.indices.map { drawItem($0).finish() }
    private static let variants: NSCache<NSString,UIImage> = {
        let cache = NSCache<NSString,UIImage>()
        cache.countLimit = 192
        return cache
    }()

    static func image(_ index: Int, frame: Int = 0) -> UIImage {
        sprites[sprites.indices.contains(index) ? index : 0][(0..<4).contains(frame) ? frame : 0]
    }

    static func item(_ index: Int) -> UIImage {
        accessories[accessories.indices.contains(index) ? index : 0]
    }

    static func preview(_ style:Int, frame:Int) -> UIImage {
        guard Treasure.rarity(style) >= 4 else { return item(style) }
        let phase = abs(frame % 6)
        let key = "preview-\(style)-\(phase)" as NSString
        if let cached = variants.object(forKey:key) { return cached }
        var canvas = drawItem(style)
        canvas.detail(seed:style*79,wear:0,phase:phase)
        let image = canvas.finish()
        variants.setObject(image,forKey:key)
        return image
    }

    static func item(_ treasure: Treasure, frame: Int = 0) -> UIImage {
        guard treasure.serial > 0, treasure.isValid else { return item(treasure.style) }
        let wear = Int(treasure.wear * 32)
        let phase = treasure.rarity >= 4 ? abs(frame % 6) : -1
        let key = "\(treasure.id)-\(treasure.style)-\(wear)-\(phase)" as NSString
        if let cached = variants.object(forKey:key) { return cached }
        var canvas = drawItem(treasure.style)
        canvas.detail(seed:treasure.pattern, wear:wear, phase:phase)
        let image = canvas.finish()
        variants.setObject(image,forKey:key)
        return image
    }

    // Six bearing plates, rubber-lined ears, a backlit face and a hazard sash.
    private static func bear(_ pose: Int) -> Canvas {
        var a = Canvas(side:32)
        a.palette["g"] = 0x8da6bd
        a.palette["V"] = 0x4e649c
        a.pair(0,2,[
            "....#####","..#########",".##wWWWWWW##",".#Wg####gW######",
            "##W#KYYK#W##wWww","##W#YYYY#Wwwwwww","##W#KYY#wWgggggg",
            ".##W###WwgVwwwww",".##gWWWwggVwwwww","..#gWWggKKKKKKKK",
            ".##gWgK#########", ".#gwgK##########",".#WggK##########",
            ".#WgK###########",".#WgK###########",".#WgK###########",
            ".#gggK######wwww",".##gVK#####wWWWW",".##gVVKK##wwW###",
            ".#KKggVVV##wgWWW",".#KWwg#VVV##gggg",".#KWWgg####V####",
            ".#KVggg#KYY#KKKK",".##VVV##KYY#VVVV","..######KKK#KKKK",
            "....##WWW#######","....#Wgggg##","....#gVVVV##","....########"
        ])
        a.pair(3,5,[".wwwww","w#####","w#YyY#","w#yYy#","w#YyY#","w#####"])
        a.pair(2,12,["gww","gWg","gWg","gWg","gWg","gWg","gWW",".gg"])
        a.pair(8,14,pose == 0 ? [".TT.","TwwT","TwwT",".TT."] :
            pose == 1 ? ["","","TTTT"] : ["FF..",".FF.","..FF",".FF.","FF.."])
        if pose == 2 {
            a.stamp(11,19,[".wwwwwwww","wwW####Www","wWW#RR#WWw",".WW####WW"])
        } else {
            a.stamp(11,19,[".wwwwwwww","wwW####Www","wW#W##W#Ww",".WW#WW#WW"])
        }
        a.stamp(12,23,["###KK##","##mmTK#","#KTTTK#","##KKKK#"])
        a.stamp(3,23,["YYy#","yy#K","###"])
        if pose == 3 {
            a.pair(7,14,["######",".#TT#.","#T##T#","######"])
            a.stamp(13,23,["FF#FF","FFFFF",".FFF.","..F"])
        }
        return a
    }

    // The five hues for each animal run from a glint through to the darkest fur.
    private static let coats: [[UInt32]] = [
        [0xfffbae, 0xffce5f, 0xff8c30, 0xfc4d37, 0xad2359],
        [0xbafff9, 0x75ffd7, 0x22e6a5, 0x079ab8, 0x4142aa],
        [0xfff1ff, 0xb8e7ff, 0x999fff, 0x8a5aff, 0x5622b2],
        [0xfffbd6, 0xfffc8a, 0xffd739, 0xff912b, 0xdf4626],
        [0xffedef, 0xffb2e5, 0xff76c1, 0xf7368e, 0x983b9c]
    ]

    private static func drawBeast(_ species: Int, pose: Int) -> Canvas {
        if species == 5 { return bear(pose) }
        var art = Canvas(side: 32)
        for (key, value) in zip("ihabc", coats[species]) { art.palette[key] = value }
        switch species {
        case 0:
            // Pointed ears and forehead stripes.
            art.pair(3, 2, [
                "####", "######", "##ha####", "##haaa#######",
                "##hrrbaaaabba", "##hqqraaaabba", "##aqqqaaaaaba",
                "##aqpaaaaaaaa", "##aaaaaaaaaaa"
            ])
        case 1:
            art.pair(3, 3, [
                "....#####", "..#########", ".###ihhha###",
                ".##ihhaaaaa##", "##ihhaaaaaa##", "##hhaaaaaaaa#",
                "##haaaaaaaaaa", "##aaaaaaaaaaa"
            ])
        case 2:
            art.pair(5, 0, [
                "..#####", ".#######", "###ihha##", "##ihhha##",
                "##hrrra##", "##hqqra##", "##hppra##", "##hppra##",
                "##hppra####", ".#aapaaaaaa", ".#aaaaaaaaa"
            ])
        case 3:
            art.stamp(10, 2, [
                ".....####", "....######", "..####hh##", ".###hhaa####",
                "##ihhaaaahh##", "##hhaaaahha##", ".##aaaaaaa##"
            ])
            art.pair(4, 7, [
                "....######aa", "..#####ihhaa", ".###ihhaaaaa", "###hhaaaaaaa"
            ])
        default:
            // Branching gills sit behind a more compact body.
            art.pair(0, 6, [
                "..####..########", ".######.###ihhaa", ".##PP#####ihhaaa",
                "..##RR###ihhaaaa", "...##R##hhaaaaaa", "######hhaaaaaaaa",
                "##PP##haaaaaaaaa", "##PR##aaaaaaaaaa", ".####aaaaaaaaaaa",
                "...##aaaaaaaaaaa", ".##RRaaaaaaaaaaa", "#PRR##aaaaaaaaaa",
                "#PP###aaaaaaaaaa", ".###..aaaaaaaaaa"
            ])
        }
        if species == 4 {
            art.pair(3, 12, [
                ".##haaaaaaaaa", ".##haaaaaaaaa", "##haaaaaaaaaa",
                "##haaaaaaaaaa", "#aaaaaaaaaaaa", "#aaaaaaaaaaaa",
                "##aaaaaaaaaaa", "##aaaaaaaaaoo", "##aaaaaaaoooo",
                "##baaaaoooooo", "##bbaaooooooo", ".##bbbooooooo",
                ".##cbbsoooooo", "..##cbbsooooo", "...##ccbsssss",
                "....###cccccc", "......#######", "........#####"
            ])
        } else {
            art.pair(0, 11, [
                "...##hhaaaaaaaaa", "..##ihhaaaaaaaaa", "..##ihhaaaaaaaaa",
                ".##hhaaaaaaaaaaa", ".##hhaaaaaaaaaaa", ".##haaaaaaaaaaaa",
                ".##haaaaaaaaaaaa", ".##aaaaaaaaaaaaa", ".##aaaaaaaaaaooo",
                ".##baaaaaaaooooo", ".##baaaaaooooooo", ".##bbaaaaooooooo",
                ".##cbbaboooooooo", "..##cbbbsooooooo", "..##ccbbsooooooo",
                "...##ccbbsssssss", "....###ccccccccc", "......##########",
                ".........#######"
            ])
            art.stamp(26, 11, [
                "b", ".b", ".b", ".bb", ".bb", ".bb", ".bb", ".bb", "bbb", "bbb"
            ])
        }
        // Tiny feet. Chick has orange talons, others have paw pads.
        art.pair(5, 26, species == 3 ? [
            ".######", "##YYYY##", "##YyYY##", "##yyyy##", ".######"
        ] : [
            ".######", "##haaa##", "##haab##", "##aabc##", ".######"
        ])
        // Species-specific markings and arms.
        switch species {
        case 0:
            art.pair(3, 14, ["bba", "bb", "", "", "bb", "bbb"])
            art.pair(4, 21, ["ccb", "chaac", ".caaac", "..cccc"])
            art.pair(11, 16, ["..ooo", ".oooo", "ooooo", "ooooo"])
        case 1:
            art.pair(7, 19, ["......ooo", "....ooooo", "..ooooooo"])
            art.pair(4, 21, ["cba", "chaac", "caaabc", ".cccc"])
            art.pair(13, 14, ["c", "c"])
            art.pair(4, 16, ["bb", ".b", "...b"])
        case 2:
            art.pair(5, 21, ["ccb", "chaaac", ".caaac", "..ccc"])
            art.pair(12, 17, [".ooo", "oooo", "oooo"])
            art.stamp(10, 9, [".hhhh", "hhh", "hh"])
        case 3:
            art.pair(2, 20, ["#cc", "#hhaa", "#haaac", "#aaabc", ".#bbc", "..cc"])
        default:
            art.pair(6, 21, ["cb", "chaac", ".caabc", "..ccc"])
            art.pair(12, 11, ["h", "..h"])
        }
        let frog = species == 1
        let eyeY = frog ? 7 : (species == 2 ? 14 : 13)
        let eyeX = frog ? 7 : 8
        switch pose {
        case 1:
            art.pair(eyeX - 1, eyeY + 2, [".####", "######", "##..##"])
        case 2:
            art.pair(eyeX - 1, eyeY, ["##", "####", ".#####", ".#####", "####", "##"])
        default:
            art.pair(eyeX, eyeY, [".##.", "####", "####", "####", "####", ".##."])
            for x in [eyeX, 32 - eyeX - 4] {
                art.stamp(x + 1, eyeY + 1, ["ww", "w"])
                art.stamp(x + 2, eyeY + 4, ["v"])
            }
        }
        art.pair(species == 4 ? 6 : 5, frog ? 13 : eyeY + 5, [".ppp", "pPPp", ".pp"])
        if pose == 2 {
            art.stamp(13, 17, [".####", "######", "##RR##", ".####"])
        } else {
            switch species {
            case 0: art.stamp(12, 17, ["...##", "#..##..#", ".##..##"])
            case 1: art.stamp(11, 16, ["#........#", "##......##", ".########"])
            case 2: art.stamp(13, 17, [".PPPP", "..##", ".#..#"])
            case 3: art.stamp(12, 16, ["..####", ".#YYYY#","##yyyy##", "..####"])
            default: art.stamp(13, 17, ["#....#", ".####"])
            }
        }
        // Neon equipment stays on the body, leaving the head slot for loot.
        switch species {
        case 0:
            art.stamp(2, 2, [
                ".######", ".#TTtt###", ".#mt##KK##", ".#mt##ttK##",
                ".#mt#TCttK#", ".#mt#CCttt#", ".#mt#Cttt##", ".#mt######",
                "##Kt##", "#KKK##"
            ])
            art.stamp(0, 11, [
                "..#####", ".#KTTK##", "#Ktmmmt#", "#tmmmmK#", "#tmmttK#",
                "#tmTCTK#", "#tmTCTK#", "#tmtttK#", "#Kmmmm##", ".#KKK##",
                "..#######..###", "......####KmmK#", "..........####"
            ])
            art.stamp(21, 4, ["...FFF", "..FF.F", ".F...F", ".....F", ".....F", ".....F"])
            art.stamp(25, 9, [
                "####", "#KtK#", ".#tK##", ".#tFt##", ".#tFFK#", ".#tFFK#",
                ".#tFFK#", ".#tFFK#", ".#tFK##", "..###"
            ])
            art.stamp(23, 19, [".wwFF", "...FF", "FF"])
            art.stamp(19, 23, ["....#t#", "..##tT#", ".#tTK#", "#tTK#"])
        case 1:
            art.pair(2, 6, [
                "....########", "..##mmTmmmmm##", ".#KTTTmmmmmmmK",
                "##tTTKKKKKKKKK", "#KtTKKKKKKKKKK", "#KtKKKKKKKKKKK",
                ".#tKKKKKKKKK##", "..#tttttttt##", "...########"
            ])
            let led = pose == 0 ? ["CCC", "CCC", "CCC", "CCC"] :
                pose == 1 ? ["", "mmmmm"] : ["CC", ".CC", ".CC", "CC"]
            art.pair(7, 9, led)
            art.pair(9, 21, ["#tK", "#Kt##", ".#Ktt##", "..###Tm", ".....##"])
        case 2:
            art.stamp(17, 1, [
                "..#######", ".#TKttKK##", ".#tFFfttK#", ".#tFffttK#",
                ".#tFffttK#", ".#tFffttK#", ".#tFffttK#", ".#tttttK##",
                ".##TTTTT#", "..#######"
            ])
            art.stamp(4, 4, ["##mmm##", "#tTTtt##", "#######"])
            art.stamp(3, 15, ["CCC", ".CC", "CC"])
            art.pair(8, 22, ["###.....", "tKt###..", "tKTTtK##", "#KKKKKtF", ".#######"])
        case 3:
            art.stamp(7, 2, [
                "..#######", "..#Tmmm#", ".#Tmmm#", "#Tmmm####", "#TTTmmmm#",
                "####mm##", "..#mm#", ".#mm#", ".###"
            ])
            art.pair(2, 12, ["..##tK", ".#tKtK", ".#tFK", ".#tFK", ".#tFK", ".#t#"])
            art.pair(9, 21, ["##", "#f##", "##ff###", "..#fFKK", "...####"])
        default:
            art.pair(0, 8, ["...CC", "....T", "", "", "..CC", "..TT", "", "", "", ".CT", ".T"])
            art.stamp(17, 11, [
                "..#######", ".#mmtttmm#", "#mT.....tm#", "#m.......m#",
                "#t.......m#", "#t.......m#", "#t.......m#", "#t.......m#",
                ".#ttttttt#", "..#######"
            ])
            art.stamp(12, 22, [".######", "#TmmttK#", "#mtwwKm#", "#tKwwtm#", ".#Kttm#", "..####"])
        }
        if pose == 3 {
            switch species {
            case 0:
                // Momo winks at the camera.
                art.stamp(20,13,["aaaa","aaaa","####","####","aaaa","aaaa"])
                art.stamp(13,19,[".####.",".#RR#.","..##.."])
            case 1:
                art.pair(6,9,["KTKTK","TTTTT","KTTTK","KKTKK"])
            case 2:
                art.pair(7,14,["aaaaaa","aa##aa","a####a","##aa##","aaaaaa","aaaaaa"])
                art.stamp(14,19,["#ww#",".##"])
            case 3:
                art.stamp(12,18,["#rrrrrr#",".#PppP#","..####"])
            case 4:
                art.stamp(12,17,["#oooooo#",".######.","..#PP#..","...##..."])
                art.stamp(21,13,["FF","wFF","FF"])
            default: break
            }
        }
        return art
    }

    private static func drawItem(_ index: Int) -> Canvas {
        var art = Canvas(side: 18)
        switch index {
        case 0:
            art.pair(0, 1, [
                "........#", ".......##", "##.....#L", "###...##L",
                "#LH#.##LG", "#LHH##HGG", "#LHGHGGGG", "#LHGGGGyy",
                ".#HGGGyRR", ".#HGGGyRP", ".#Gyyyyyy", ".#LHHHHHH",
                ".#Gyyyyyy", "..#######"
            ])
        case 1:
            art.stamp(0, 2, [
                "..........#######", ".........##HHggg##", "........##HgggggD#",
                "#######.#ggggDDD##", "#LLggg###ggDDgd##", "#Hggggg##DDddd##",
                "##ggDDgg#D#####", ".##gggDD#d#", "..###ddd#g#",
                "....#####g#", ".......#gD#", ".......#gD#", ".......#gD#", ".......#D##", ".......###"
            ])
        case 2:
            art.pair(0, 3, [
                ".####", "##PP###", "#PwwPP##", "#PPRRRR##",
                "#PRRRR#PP", "#PRrrr#PR", "#PRRRR#Rr", "#RRRRR###",
                "##RRr##RP", ".####RPRr", "....#Rrr#", "....####"
            ])
        case 3:
            art.pair(0, 2, [
                "....#####", "...#WBBB#", "..#WBBb#W", ".#WBBb#WW",
                "#WBBb#WBB", "#WWW#WWWW", "##BB#BBBB", ".#bBb#BBB",
                "..#bb#BBB", "...#bb#BB", "....#b#BB", ".....#b#B", "......#b#",
                ".......##", "........#"
            ])
        case 4:
            art.pair(0, 0, [
                "........#", ".......#L", ".......#L", "......#LH", "......#LH",
                ".######HG", "#LLLHHHGG", "#HHHHGGGG", ".#GGGGGGG", "..#GGGGGG",
                "...#GGGGG", "...#GGGGG", "...#GGGGy", "..#HGGyy#", "..#GGy##",
                "..#y##", "..##"
            ])
        case 5:
            art.stamp(0, 0, [
                ".........######", ".......###VVvv##", "......##Vvvv###",
                "......#VvvvV#", ".....#VvvvVv#", ".....#VvvVVV#", "....#VvvvvVV#",
                "....#VvvvVnV##", "....#VVVVVnnn#", "...#rrRRRRrrr#",
                "...#rRR#HH#Rr##", ".###rrr#GG#rr###", "##VvvVVVVVVVnnn##",
                "#VvvVVVVVVVnnnnnn#", "##VVVVVnnnnnnnnn##", ".###nnnnnnnnn###",
                "...###########"
            ])
        case 6:
            art.pair(0, 1, [
                "......###", "....##PPR", "...#PPRRR", "..#PPRRRw", ".#PwwRRww",
                ".#PwwRRww", "#PRRRRRRw", "#RRRRRRRR", "#RwwwRRRR",
                "#rwwwRrrr", ".#rrr####", "..###oLoo", "....#oLoo",
                "....#osss", ".....####"
            ])
        case 7:
            art.pair(0, 0, [
                "......##", ".....#ww#", ".....#wpp", ".....#ppP", ".####pppP",
                "#wwppppPP", "#wppppPPR", ".#ppPPPRG", "#pppPRRHL",
                "#ppPPPRGG", ".###PPRRR", "...#ppPRP", "..#pppPPP",
                "..#wpppP#", "..#wppP#", "...#pPP#", "....###"
            ])
        case 8: // Arc band
            art.pair(0,3,[
                ".#######","##Tmmmmm#","#TC####m#","#T##...##",
                "#t#######","#t#tTTTTT","#t#Kttttt","#t#KKTmmT",
                "#t#KKtTTC","##tKKKttt",".##tttttt","..#######"
            ])
        case 9: // Dual radio antenna
            art.pair(0,1,[
                "..##",".#TT#","#TwTm#","#TmmT#",".#tm#","..##K#","...#K#","...#b#",
                "....#b#","....#K#","....#K###","...##K#P#","..#KKK#P#","..#WKKKKK",
                "..#KKtmmt","...######"
            ])
        case 10: // Cassette
            art.pair(0,3,[
                ".########","#FFFFFFff","#F#######","#F#KwwwKK",
                "#F#w##wKT","#F#w##wKT","#F#KwwwKK","#F#######",
                "#fff####K","#ff#Kmtmm","#rr#KKKKK",".########"
            ])
        case 11: // Turbine ears
            art.pair(0,2,[
                "##","#C##","#CmK##","#TmKtK##","#TmKKKtK#","#TmKFfKK#",
                "#TmKFFFt#",".#mKFPFF#",".#mKfttKK",".#tKKKtTT",
                "..#KttTTt","..#KKtttK","...######"
            ])
        case 12: // Lightning bolt
            art.stamp(1,0,[
                ".......######","......#LHHHG#",".....#LHHHG#","....#LHHHG#",
                "...#LHHHG#","..#LHHHH######",".#LHHHHHHHHHG#",
                "#LHHHHHHHHGG#","#####LGGGGG#","....#LGGGG#","...#LGGGG#",
                "...#LGGG#","..#LGGG#","..#LGG#","..#LG#","..#G#","..##"
            ])
        case 13: // Wrapped candy
            art.pair(0,4,[
                ".#....###","#F#..#wwp","#FF##wwpp","#fF#wwppV","#ff#WppVV",
                "#Pp#ppVVF","#FP#pVVFF","#ff##VFFf","##...#Fff","......###"
            ])
        case 14: // Triple neon rainbow
            art.pair(0,2,[
                "......###","....##FFF","...#FFFff","..#FFf###",".#FFf#GGH",
                ".#Ff#GHHH","#FFf#HH##","#Ff#GH#mT","#Ff#GH#TC","#Ff#HG#T#",
                "###HHG#m#","#ww###Tm#","#wwww###",".#WWWWW#","..#####"
            ])
        case 15: // Flying saucer
            art.pair(0,1,[
                ".......##",".....##WC","....#WWCC","...#WwwTT","...#WwwTT",
                "..##WTTmm",".#VV#mmmm","#VFFVV###","#VwVFFVVV","#nVVVVVFF",
                ".##tGKtmK","...######",".....#TTm","....#mTTT","...#mTCTT","...######"
            ])
        case 16: // Dawn wings
            art.pair(0,0,[
                ".#",".##","#w#","#wW#","#wwW##","#WwwWW##",".#WwwWW##",
                "#w#WwWWW#","#ww#WWWW#",".#wwW##GG","..#WW#GLH",".#wwW#HLL",
                "..#WW#GLH","...#WW#GG","....#Ww##",".....##.."
            ])
        case 17: // Brass top hat
            art.pair(0,1,[
                "...######","..#HHHHHH","..#KKnVVV","..#KKnVVV","..#KKnVVV",
                "...#KVVVV","...#KVVVV","...#K####","..##GGyGG","..#G##GKG",
                "..#GLGGyG",".##G##GKG","#VV##G###","#nnnVVVVV",".########"
            ])
        case 18: // Jellyfish
            art.pair(1,0,[
                ".....###","...##WWC","..#WCCCC",".#WwwTTT",".#WwTTTT","#WTTmmmT",
                "#WmtTTmt","#Wmmmmmm","#mtmmmtt",".#tKttKK","..#V#KFF","..#F##FF",
                ".#f#.#F#",".#F#..#F","..#F#.#f","..#F#.#F","..##...#"
            ])
        case 19: // Dragon horns
            art.pair(0,0,[
                "...#","..#F#",".#FF#",".#Pf#","#FPf#..##","#frr#.#LG",
                "#frr##LHH","#rVn#YHGR",".#nVn#YGR",".#nVn#RGG","..#nnn#RG",
                "..#Vnnn#R","...#Vnnn#","....#VVn#",".....####"
            ])
        case 20: // Planet and orbit
            art.stamp(0,0,[
                "..........T",".........TCT","......#####T....##","....##WwVFF##.##TH",
                "...#WwwVFFFf##THH#","..#WwVVVFFf#THH##","..#WVVVVV#THH##f#",
                "..#VVVV#THH##ffn#","..#VV#THH##FFfnn#",".###THH##VFFFfnn#",
                "##THH##nVVVffnn#","#TH##nnnnnnnnn#","####.##nnnnn##",".......#####",
                "...H","..HLH","...H"
            ])
        case 21: // Shrine fox
            art.pair(0,1,[
                "##","#w##","#wwW##","#wRRWW###","#wRrWwwww","#wRRWwwwR",
                "#WwWwwRRw",".#wwwwRww",".#R#wwwwW","#wR###wWW","#WwwWwwWR",
                ".#WwwwwwW","..#WWWw##","...#WWwww","....##WWW","......###"
            ])
        case 22: // Eclipse
            art.pair(0,0,[
                ".......#",".......##","..#...#fF",".#F###Fff","..#FFFnKK","..#Ffn###",
                ".#ffn####",".#Fn####t","#wFfffTVT",".#Fn####t",".#ffn####","..#Ffn###",
                "..#FFFnKK",".#F###Fff","..#...#fF",".......##",".......#"
            ])
            art.stamp(1,8,["TTTCwwwwwCCTTTT"])
        case 23: // Aurora season crown
            art.pair(0,0,[
                "........#","..C....#w",".CTC..#wT","..C...#Tm",
                "##...#Tmt","#w#..#tKt","#WT##KmTm","#WTT#KTCw",
                "#WmTtKTCw",".#mmtKtTC",".#ttKKKtt",".#KKVffVV",
                ".#mTTVFFT",".#tKKKfKK","..#GGHGGG","...######"
            ])
        case 24: // Sakura lantern
            art.pair(0,0,[
                ".....####","....#GLHH","...##rrrr","..#pRPppw",".#pRPpwww",
                ".#PRPwwFw","#pRpwFFpF","#PRpwwFHw","#PRpwwFFp",".#RppwwFw",
                ".#RPPpwww","..#rRPPpp","...##rrrr","....#GLHH",".....####",
                ".......#P","......#PP","......#rR"
            ])
        case 25: // Compass medal, given for completing practice.
            art.pair(0,0,[
                ".######",".#Wmbb#",".#WmTb#","..#mmTb#","..#TmmT##","...##T###",
                "....##LHH","...#LHGGG","..#LHGGLH","..#HGGLHH","..#GGLHww",
                "..#GGLHww","..#HGGLHH","..#yGGGLH","...#yGGGG","....##yyy","......###"
            ])
        default: // Renewable neon shards
            art.stamp(0,0,[
                "..........###",".........#WTT#","........#WwTT#",".......#WwTm#",
                ".###..#WwTmm#",".#Wm###CTmm#..##",".#CTm##CmmT###GF#",
                ".#CTmm#Cmt##LHG#","..#Cmm#mt##LHG#","..#Cmm#tt#HHGG#",
                "...#mmt##HGGy#","...#tmt#HGGy#","....#tt#GGy#",
                "..#############",".#mTTCwwTTmmmt#",".#ttttmmtttttt#","..############"
            ])
        }
        return art
    }

    fileprivate struct Canvas {
        let side: Int
        var pixels: [UInt8]
        var palette: [Character: UInt32] = [
            "#": 0x16103c, "w": 0xffffff, "v": 0x507aeb,
            "o": 0xfff3cb, "s": 0xffc490, "p": 0xff96ad,
            "P": 0xff5688, "q": 0xff947b, "R": 0xff215d, "r": 0xb71772,
            "H": 0xffe66c, "L": 0xfff9bc, "G": 0xffc02b,
            "Y": 0xffae34, "y": 0xe47321,
            "g": 0x68ff70, "d": 0x00dd9a, "D": 0x00a49b,
            "W": 0xc6fcff, "B": 0x24faff, "b": 0x4978ed,
            "V": 0xa65bff, "n": 0x5b2bba,
            "K": 0x363477, "t": 0x176eb9, "m": 0x09e4ef, "T": 0x46ffea,
            "C": 0xcdfff8, "F": 0xff6ee9, "f": 0xec1a93
        ]

        init(side: Int) {
            self.side = side
            pixels = .init(repeating: 0, count: side * side * 4)
        }

        mutating func stamp(_ x: Int, _ y: Int, _ rows: [String]) {
            paint(x, y, rows, mirrored: false)
        }

        mutating func pair(_ x: Int, _ y: Int, _ rows: [String]) {
            paint(x, y, rows, mirrored: true)
        }

        private mutating func paint(_ x: Int, _ y: Int, _ rows: [String], mirrored: Bool) {
            for (dy, row) in rows.enumerated() {
                for (dx, key) in row.enumerated() where key != "." {
                    let px = x + dx
                    let py = y + dy
                    assert((0..<side).contains(px) && (0..<side).contains(py))
                    assert(!mirrored || px < side / 2)
                    set(px, py, key)
                    if mirrored {
                        // Top-left light catches one side of the coat.
                        let reflected: Character = (key == "h" || key == "i") ? "a" : key
                        set(side - 1 - px, py, reflected)
                    }
                }
            }
        }

        private mutating func set(_ x: Int, _ y: Int, _ key: Character) {
            guard let rgb = palette[key] else { assertionFailure("Unknown swatch"); return }
            let offset = 4 * (side * y + x)
            pixels[offset] = UInt8(truncatingIfNeeded: rgb >> 16)
            pixels[offset + 1] = UInt8(truncatingIfNeeded: rgb >> 8)
            pixels[offset + 2] = UInt8(truncatingIfNeeded: rgb)
            pixels[offset + 3] = 255
        }

        mutating func detail(seed: Int, wear: Int, phase: Int) {
            // The pattern follows the UUID rather than the local edition number.
            let hues: [UInt32] = [0x48ffe5,0xff699e,0x92ff4b,0xffc154,0xbe8aff,0x3db2ff]
            let accent = hues[seed % hues.count]
            let direction = seed.isMultiple(of:2) ? 1 : -1
            for i in 0..<(side*side) {
                let start = i*4, x = i%side, y = i/side
                guard pixels[start+3] > 0, pixels[start] > 30 || pixels[start+1] > 30 else { continue }
                let stripe = (x + direction*y + seed + 20) % (4 + seed%5)
                let glint = phase >= 0 && abs((x+y+seed)%24 - phase*4) < 2
                let scuff = ((seed + i*391) * (i+701)) % 377 < wear
                let shade: UInt32 = glint ? 0xffffff : scuff ? 0x2b2442 : accent
                let strength = glint ? 165 : scuff ? 154 : stripe == 0 ? 82 + seed%42 : 11 + seed%17
                for channel in 0...2 {
                    let value = Int((shade >> (16-8*channel)) & 255)
                    pixels[start+channel] = UInt8((value*strength + Int(pixels[start+channel])*(256-strength))/256)
                }
            }
        }

        func finish() -> UIImage {
            let provider = CGDataProvider(data: Data(pixels) as CFData)!
            let image = CGImage(width: side, height: side, bitsPerComponent: 8,
                                bitsPerPixel: 32, bytesPerRow: side * 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                provider: provider, decode: nil, shouldInterpolate: false,
                                intent: .defaultIntent)!
            return UIImage(cgImage: image)
        }
    }
}

extension Treasure {
    var image: UIImage { BeastArt.item(self) }
    var frames: [UIImage] {
        rarity >= 4 ? (0..<6).map { BeastArt.item(self,frame:$0) } : [image]
    }
}

// Each pose is painted on an unmodified copy of the original 32-pixel character.
// The 48-pixel transparent accent layer has an empty central lane for equipment.
extension BeastArt {
    private static let expressions = NSCache<NSNumber, UIImage>()
    private static let accents = NSCache<NSNumber, UIImage>()

    static func expression(_ index:Int, _ mood:BeastMood, frame:Int = 0) -> UIImage {
        let i = bodies.indices.contains(index) ? index : 0
        let f = frame & 3
        let key = NSNumber(value:mood.tile(i,f))
        if let body = expressions.object(forKey:key) { return body }
        var a = bodies[i][0]
        a.face(i,mood,f)
        a.gesture(i,mood,f)
        if mood == .dig { a.excavate(i,f) }
        let image = a.finish()
        expressions.setObject(image, forKey:key)
        return image
    }

    static func accent(_ index:Int, _ mood:BeastMood, frame:Int = 0) -> UIImage {
        let i = bodies.indices.contains(index) ? index : 0
        let f = frame & 3
        let key = NSNumber(value:mood.tile(i,f))
        if let image = accents.object(forKey:key) { return image }
        var a = Canvas(side:48)
        a.particle(i,mood,f)
        let image = a.finish()
        accents.setObject(image, forKey:key)
        return image
    }
}

private extension BeastArt.Canvas {
    mutating func erase(_ x:Int,_ y:Int,_ w:Int,_ h:Int) {
        for j in y..<(y+h) {
            for i in x..<(x+w) {
                let p = 4 * (side*j+i)
                pixels[p] = 0
                pixels[p+1] = 0
                pixels[p+2] = 0
                pixels[p+3] = 0
            }
        }
    }

    /// Hand-drawn faces. Poko's visor and Bolt's display speak in tiny LED glyphs.
    mutating func face(_ i:Int,_ mood:BeastMood,_ f:Int) {
        let digital = i == 1 || i == 5
        let happy = mood == .victory || mood == .surprise
        let blink = (mood == .rest && f != 0) || (mood == .idle && f == 3)
        if digital {
            let bg = i == 1 ? "K" : "#"
            let clear = String(repeating:bg,count:6)
            let y = i == 1 ? 9 : 14
            pair(7,y,Array(repeating:clear,count:4))
            let led:[String]
            switch mood {
            case _ where blink: led = ["","","mTTTTm"]
            case .idle,.rest: led = [".TTT",".CwwC",".CwwC",".TTT"]
            case .surprise: led = ["..HH..","HHwwHH",".HwwH.","..HH.."]
            case .victory: led = f == 1 || f == 2 ? ["FF..FF","FFFFFF",".FFFF.","..FF.."] : ["..CC..",".CTTC.","TT..TT"]
            case .charge: led = ["mm","TTmm","..TTTT","...CCC"]
            case .dash: led = ["CCC","..CCC","..CCC","CCC"]
            case .impact: led = ["FF..FF",".FFFF.",".FFFF.","FF..FF"]
            case .recover: led = ["mCCCC.",".m..C.",".mmCC.",".CCC.."]
            case .danger: led = ["..GG..","..GG..","......","..ww.."]
            case .dig: led = ["","m....m",".T..T.","..CC.."]
            }
            pair(7 + (mood == .idle && f == 1 ? 1 : 0),y,led)
            if i == 5 {
                if happy { stamp(13,20,["######","#PPPP#",".####."]) }
                else if mood == .impact || mood == .danger { stamp(13,20,[".####.",".#RR#.",".####."]) }
            } else if happy {
                stamp(10,16,[".##########.",".#wwwwwwww#.","..##rrrr##..","...#pPPp#...","....####...."])
            } else if mood == .impact || mood == .danger {
                stamp(10,16,["aaaa####aaaa","aaa##RR##aaa","aaaa####aaaa","aaaaaooaaaaa"])
            }
            return
        }
        let y = i == 2 ? 14 : 13
        let eyes:[String]
        switch mood {
        case _ where blink: eyes = ["aaaa","aaaa","aaaa","####","a##a","aaaa"]
        case .idle,.rest:
            eyes = f == 1 ? ["a##a","####","##ww","##w#","#v##","a##a"] :
                ["a##a","#ww#","#w##","####","##v#","a##a"]
        case .surprise:
            eyes = f == 0 || f == 3 ? ["a##a","#ww#","#ww#","####","#v##","a##a"] :
                ["a##a","##H#","#HwH","##H#","#v##","a##a"]
        case .victory:
            eyes = ["aaaa","a##a","####","####","#aa#","aaaa"]
        case .charge:
            eyes = ["aaaa","#aaa","###a","####","a###","aa##"]
        case .dash:
            eyes = ["aaaa","##aa","####","#ww#","a###","aa##"]
        case .impact:
            eyes = ["##aa","###a","a###","a###","###a","##aa"]
        case .recover:
            eyes = ["a###","##a#","#a##","#aaa","###a","a##a"]
        case .danger:
            eyes = ["a##a","#ww#","#ww#","#ww#","####","a##a"]
        case .dig:
            eyes = ["aaaa","aaaa","a##a","####","#ww#","a##a"]
        }
        pair(8,y,eyes)
        if i == 3 {
            if happy || mood == .danger || mood == .impact {
                stamp(12,16,["..####..",".#YYYY#.","#YYyyYY#",".#PppP#.","..#rr#..","...##..."])
            } else if mood == .dash || mood == .dig {
                stamp(12,16,["..####..",".#YYYY#.","##yyyy##","..#yy#..","...##..."])
            }
        } else if happy {
            stamp(13,17,[".####.","#wwww#","#rPPr#",".#pp#.","..##.."])
        } else if mood == .danger || mood == .impact || mood == .recover {
            stamp(12,17,["oo####oo","o##RR##o","oo####oo","ooo##ooo"])
        } else if mood == .dash || mood == .charge {
            stamp(13,18,["oo##oo",".####."])
        } else if mood == .rest {
            stamp(13,18,["oo##oo","o#pp#o","oo##oo"])
        }
    }

    mutating func gesture(_ i:Int,_ mood:BeastMood,_ f:Int) {
        let lift = [0,1,2,1][f]
        let cheer = mood == .victory || mood == .surprise
        let sprint = mood == .dash || mood == .charge
        let startle = mood == .impact || mood == .danger
        let moving = sprint || mood == .dig || mood == .recover
        // Alternate tucked feet, with the outer sole exposed for a single frame.
        if moving || cheer || startle {
            let left = f.isMultiple(of:2)
            let foot = left ? 5:19
            erase(foot-1,28,10,4)
            if i == 5 {
                stamp(foot,26,[".######.","##wWWW##","#ggVVV##","########"])
            } else if i == 3 {
                stamp(foot,26,[".######.","##YYYY##","#yyYyy##","########"])
            } else {
                stamp(foot,26,[".######.","##haaa##","#haPPab#","##abbbc#",".######."])
            }
        }
        switch i {
        case 0:
            // Momo taps the headset. The ear meter follows a four-beat rhythm.
            stamp(2,14,["KKKK","KKKK","KKKK","KKKK","KKKK"])
            for n in 0..<3 {
                let h = [2,4,3,1][(f+n)%4]
                for bar in 0..<h { stamp(2+n,18-bar,[n == 1 ? "w" : "m"]) }
            }
            if cheer || (mood == .idle && f == 2) {
                stamp(23,18-lift,["..####..",".#ihha#.","#hPaaPa#","#aaPPaa#","#baPPab#",".#baab#.","..#bb#..","...##..."])
                if f == 2 || mood == .victory { stamp(20,13,["aaaa","aaaa","####","####","aaaa","aaaa"]) }
            } else if sprint || startle {
                stamp(21,19+f%2,["..###..",".#haa##","##haaab#","#baaabb#",".######"])
            } else if mood == .dig {
                stamp(11,22+lift,[".#####.","#haaaab#","#aaPPbb#",".######"])
            }
        case 1:
            // Poko inflates the throat pouch and spreads webbed toes before launch.
            let low = mood == .charge || mood == .dig
            let n = low ? 2 : lift
            for j in 0...n { stamp(13,20+j,["oowwoo"]) }
            if cheer || startle || moving {
                pair(1,21-lift,["..###..",".#hhha#","#ihhaa#","#aabbc#",".#bb##.","..##..."])
                pair(4+f%2,26,[".######.","#haaaah#","#aaabaa#",".##a##..","..###..."])
            }
            stamp(14,24,[f.isMultiple(of:2) ? "TTTT" : "wmmw"])
        case 2:
            // Zip folds the uncovered ear sideways and sets the LED strip racing.
            erase(3,0,13,8)
            let offset = sprint ? [1,2,3,2][f] : lift
            let earX = 5-offset
            stamp(earX,0,["..#####.",".#######","###ihha##","##hrrra##","##hqqra##","##hppra###"])
            stamp(earX+1,6,["##hppra####","##haaaaaa###","..#aaaaaaa##"])
            stamp(earX,4,["##mmm###","#tTTTTt#","######.."])
            stamp(20,3+f,["wFF","ffF"])
            if moving || cheer || startle {
                pair(3,20+f%2,[".#####.","#ihhaa#","#haabb#",".#bbc#.","..###.."])
                stamp(14,19,["#ww#",".##."])
            }
        case 3:
            // Pip flaps in a high, level and tucked pose instead of sliding a wing.
            if f == 1 || (cheer && f == 2) {
                pair(0,16,[".####..","#ihhh#.","#ihhaa#","#haaab#","#aaabb#",".#aabb#","..#abc#","...###."])
            } else if (moving && f == 2) || startle || f == 3 {
                pair(0,20,[".######.","#ihhaaa#","#haaabb#",".#abbbc#","..#####."])
            } else {
                pair(2,21,["#hhaa#","#haaab#",".#aabb#","..#bbc#","...###."])
            }
            stamp(9,4+f%2,["Tm","mT"])
            if f == 2 && !startle { stamp(14,19,["#PP#",".##."]) }
        case 4:
            // Lulu's external gills fan out in sequence. A glint crosses the lens.
            pair(0,6,["..####..",".##PP##.","..#PRR##","...####.","........","..###..."])
            let tip = f == 2 ? "C":"m"
            pair(0,7+f%2,[".."+tip+"T","...mT"])
            pair(0,12,[".TTT",".TPP",".##."])
            pair(0,17,[".mT#",".TT#",".##."])
            stamp(19+f,12,["ww","w"])
            if cheer || mood == .dig || startle {
                pair(7,21-lift,["..####..",".#ihha#.","#hhaaab#","#aaaabb#",".#bbbc#.","..####.."])
            }
        default:
            // Bolt's chest gauge energizes. Pneumatic fists lock or lift in salute.
            stamp(13,23,["######","#KKKK#","#KKKK#","######"])
            stamp(14,24,[String(repeating:startle ? "R" : "T",count:f+1)])
            stamp(14,25,[String(repeating:cheer ? "F" : "m",count:f+1)])
            stamp(5,6,["YyY","yYy"])
            stamp(5+f%2,6+f/2,["w"])
            if cheer || moving || startle {
                pair(0,19-lift,[".######.","##wWWW##","#WgWggV#","#gVYYVg#","#VVyyVV#",".#VVVV#.","..####.."])
            }
            if mood == .victory { stamp(13,23,["FF##FF","FFFFFF",".FFFF.","..FF.."]) }
        }
    }

    /// The lower part of each pose is redrawn by hand. The face and both
    /// equipment anchors stay still as the hands reach down to the ground.
    mutating func excavate(_ i:Int,_ f:Int) {
        let drop = [0,2,5,2][f]
        let left = [1,4,1,0][f], right = [1,0,1,4][f]
        switch i {
        case 0:
            // Alternate two little paw scoops in front of the headphones.
            let paw = ["..####..",".#ihaa#.","#haaaab#","#aPaPab#","#aPPPPb#",".#bbbb#.","..####.."]
            stamp(5,20+left,paw);stamp(19,20+right,paw)
        case 1:
            // Push out a wide fan of webbed fingers.
            let finger = ["..#####..",".#ihhaa#.","#hhaaaab#","#aabbaab#","#ab#ab#a#",".##.##.#."]
            pair(3,20+drop,finger)
            stamp(13,20,["#wwww#","othhto",".####."])
        case 2:
            // Zip scratches with the long silver tips of both gloves.
            let glove = ["..####..",".#iiha#.","#ihhaab#","#haaabb#","#abbbbb#",".#KKTK#.",".#C#C#C."]
            stamp(5,19+right,glove);stamp(19,19+left,glove)
            stamp(20,6-f,["CwC"])
        case 3:
            // A peck with the visor almost touching the earth.
            if drop > 0 {
                stamp(11,16,["aaaa##aaaa","aaaahhaaaa","aaahhhaaaa","aahhhhaaaa","aahhhhaaaa"])
            }
            stamp(12,16+drop,["..####..",".#YYYY#.","#YHHYYY#","#YYYYyy#",".#yyyy#.","..#yy#..","...##..."])
        case 4:
            // The two hands aim a beam from the chest lens.
            stamp(12,21,[".######.","#KmmmmK#","#mCwwCm#","#KTwwTK#",".##TT##."])
            for j in 0..<(1+drop) { stamp(15,26+j,[j.isMultiple(of:2) ? "ww":"TT"]) }
            if f == 2 { stamp(13,29,["T.wC.T",".TwwT.","..TT.."]) }
        default:
            // A telescoping impact driver, amber stripes alternating on contact.
            for j in 0..<(1+drop) { stamp(6,20+j,[j.isMultiple(of:2) ? "#KYYYK#":"#VWWWV#"]) }
            stamp(5,20+drop,[".#######.","#wWWgggg#","#gVVYVVV#",".##yyy##.","...#Y#...","....#...."])
        }
    }

    mutating func particle(_ i:Int,_ mood:BeastMood,_ f:Int) {
        let flare:[UInt32] = [0x42e5ff,0x77ffac,0xbb83ff,0xffdc42,0xff7ecc,0xff9a36]
        palette["X"] = flare[i]
        let star = ["..X..",".XwX.","XwwwX",".XwX.","..X.."]
        let bubble = ["..XXX.",".Xww.X","Xw...X","X....X",".X..X.","..XX.."]
        let bolt = ["...XX","..XwX",".XwX.","XwwXX","..XwX","..XX.",".X..."]
        let mark:[[String]] = [
            ["..XXXX","..XwwX","..X..X","..X...","XXX...","XwX...",".X...."],
            bubble,
            bolt,
            ["....XX","...XwX","..XwX.",".XwwX.",".XwX..","XX...."],
            [".XX.XX.","XwwXwwX","XwXXXXw",".XXXXX.","..XXX..","...X..."],
            [".X.X.",".XwX.","XXwXX","XwwwX",".XXX.","..X.."]
        ]
        switch mood {
        case .idle:
            if f == 2 { stamp(40,10,mark[i]) }
        case .rest:
            let y = 13-2*f
            stamp(39,y,["wwww","..w.",".w..","wwww"])
            if f > 1 { stamp(43,y-5,["XXX",".X.","XXX"]) }
        case .surprise,.victory:
            stamp(39+f%2,13-f*3,mark[i])
            stamp(1,22-f*4,star)
            if f >= 1 { stamp(39,34-2*f,star) }
            if mood == .victory {
                stamp(5+f,3+f,["FF","FF"])
                stamp(1,31-f,["HH","HH"])
                stamp(31+f,41,["TT","TT"])
            }
        case .charge:
            let x = [0,2,3,4][f]
            pair(x,16,["X...",".X..","..w."])
            pair(x,26,["..w.",".X..","X..."])
        case .dash:
            let offset = [0,2,1,3][f]
            stamp(offset,15,["XXXXw","....X"])
            stamp(3-offset,21,["XXXXXww","...XXXX"])
            stamp(offset,28,["XXXww"])
            stamp(1,32-f,["XX.XX"])
        case .impact:
            let x = [5,3,1,0][f]
            pair(x,23-f,["..H..","..w..","HwwwH","..w..","..H.."])
            pair(x+1,14-f*2,["ww","XwX",".XX"])
            pair(x,28+f,[".XX","XX."])
        case .recover:
            stamp(4+f,5+f,star)
            stamp(38-f,12-f*2,star)
        case .danger:
            stamp(39,10+f*2,["..C..",".CwC.",".CwT.","CwwTT","CwTTT",".Tmm."])
            if f < 3 { stamp(4,7,["RRR","RwR","RRR",".R.","...",".R."]) }
        case .dig:
            let x = [7,4,2,0][f]
            let y = [36,32,33,37][f]
            pair(x,y,["..G.",".yHY","..yy"])
            pair(x+4,40,["XX.X"])
        }
    }
}
