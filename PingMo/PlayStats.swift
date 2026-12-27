import Foundation

/// Bounded counters only. No sample values, room codes, timestamps, network calls
/// or persistent user identifiers. Dates in the local file never leave the device.
struct PlaySample:Codable {
    var counts:[String:Int] = [:]
    var dayZero:Int
    var returns:Set<Int> = []
    var frames = 0, lateFrames = 0, playMilliseconds = 0
    var fps:Double { playMilliseconds>0 ? min(60,Double(frames)*1000/Double(playMilliseconds)):0 }
    var slowRate:Double { frames>0 ? Double(lateFrames)*100/Double(frames):0 }
    func count(_ event:String) -> Int { counts[event,default:0] }
    func export() -> String {
        let value:[String:Any] = [
            "schema":1,"version":Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "dev",
            "events":counts,"frameCount":frames,"over33ms":lateFrames,"playMilliseconds":playMilliseconds,
            "returnDays":returns.sorted()
        ]
        guard let data = try? JSONSerialization.data(withJSONObject:value,options:[.prettyPrinted,.sortedKeys]) else { return "{}" }
        return String(decoding:data,as:UTF8.self)
    }
}

final class PlayStats {
    private let store:UserDefaults
    private let key = "play.sample.1"
    private(set) var sample:PlaySample?
    private var frameCarry = 0.0
    var enabled:Bool { sample != nil }
    init(_ store:UserDefaults = .standard) {
        self.store = store
        if let data = store.data(forKey:key) { sample = try? JSONDecoder().decode(PlaySample.self,from:data) }
    }
    static func day(_ date:Date) -> Int { Int(floor(date.timeIntervalSince1970/86400)) }
    func setEnabled(_ enabled:Bool,date:Date = Date()) {
        guard enabled != self.enabled else { return }
        frameCarry = 0
        sample = enabled ? PlaySample(dayZero:Self.day(date)):nil
        if enabled { visit(date) } else { store.removeObject(forKey:key) }
    }
    func visit(_ date:Date = Date()) {
        guard let d = sample?.dayZero else { return }
        let delta = Self.day(date)-d
        if (0...30).contains(delta) { sample?.returns.insert(delta) }
        log("foreground");save()
    }
    func log(_ event:String,by amount:Int = 1) {
        guard enabled,amount>0 else { return }
        sample?.counts[event,default:0] += amount
    }
    func frame(_ dt:Double) {
        guard enabled,dt>0,dt<=2 else { return }
        sample?.frames += 1
        if dt>1.0/30 { sample?.lateFrames += 1 }
        frameCarry += dt*1000
        sample?.playMilliseconds += Int(frameCarry)
        frameCarry -= floor(frameCarry)
    }
    func save() {
        if let sample,let data = try? JSONEncoder().encode(sample) { store.set(data,forKey:key) }
    }
}
