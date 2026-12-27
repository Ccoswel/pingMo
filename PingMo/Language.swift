import Foundation

enum Language:Int,CaseIterable {
    case system, zh, en, ja, tw
    var label:String { [L("跟随系统","Device language","システム言語","跟隨系統"),"简体中文","English","日本語","繁體中文"][rawValue] }
    var locale:String { ["en","zh-Hans","en","ja","zh-Hant"][rawValue] }
    static func resolve(_ tag:String) -> Self {
        let s = tag.lowercased().replacingOccurrences(of:"_",with:"-")
        if s.hasPrefix("ja") { return .ja }
        guard s.hasPrefix("zh") || s == "tw" else { return .en }
        return ["hant","tw","hk","mo"].contains(where:s.contains) ? .tw : .zh
    }
    static var selected:Self = {
        #if DEBUG
        if let forced = CommandLine.arguments.first(where:{$0.hasPrefix("-lang=")}) { return resolve(String(forced.dropFirst(6))) }
        #endif
        return Self(rawValue:UserDefaults.standard.integer(forKey:"ui.language")) ?? .system
    }()
    static let device = resolve(Locale.preferredLanguages.first ?? "en")
    static var current:Self { selected == .system ? device : selected }
}

@inline(__always) func L(_ zh:String,_ en:String,_ ja:String,_ tw:String) -> String {
    switch Language.current {
    case .zh: return zh
    case .ja: return ja
    case .tw: return tw
    default: return en
    }
}
