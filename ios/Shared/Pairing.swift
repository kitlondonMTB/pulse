import Foundation
import SwiftUI

/// Settings shared by the app and its widgets (App Group).
enum SharedStore {
    static let groupID = "group.com.kitlondon.pulse"
    static let defaults = UserDefaults(suiteName: groupID) ?? .standard
}

/// Connection to the user's Mac, set by scanning the QR code from install.sh.
/// Link format: pulsemonitor://pair?host=Name.local&ip=192.168.1.20&port=47830&key=SECRET
enum Pairing {
    static let scheme = "pulsemonitor"
    private static var d: UserDefaults { SharedStore.defaults }

    static var host: String? { d.string(forKey: "pairHost") }
    static var ip: String? { d.string(forKey: "pairIP") }
    static var port: Int { d.integer(forKey: "pairPort") == 0 ? 47830 : d.integer(forKey: "pairPort") }
    static var key: String? { d.string(forKey: "pairKey") }
    static var isPaired: Bool { key?.isEmpty == false && (host != nil || ip != nil) }

    /// Addresses to try, best first.
    static var addresses: [String] {
        let custom = d.string(forKey: "customHost") ?? ""
        return ([custom] + [host, ip].compactMap { $0 }).filter { !$0.isEmpty }
    }

    @discardableResult
    static func pair(from url: URL) -> Bool {
        guard url.scheme == scheme, url.host == "pair",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let key = items.first(where: { $0.name == "key" })?.value, key.count >= 16 else { return false }
        let value = { (n: String) in items.first(where: { $0.name == n })?.value }
        guard value("host") != nil || value("ip") != nil else { return false }
        d.set(value("host"), forKey: "pairHost")
        d.set(value("ip"), forKey: "pairIP")
        d.set(Int(value("port") ?? "") ?? 47830, forKey: "pairPort")
        d.set(key, forKey: "pairKey")
        d.removeObject(forKey: "lastStatus")
        return true
    }

    static func unpair() {
        ["pairHost", "pairIP", "pairPort", "pairKey", "lastStatus"].forEach { d.removeObject(forKey: $0) }
    }
}

// MARK: - Themes (Pro), shared so widgets match the app

enum AppTheme: String, CaseIterable, Identifiable {
    case clay, ocean, forest, plum, graphite
    var id: String { rawValue }
    var name: String {
        switch self {
        case .clay: return "Clay"
        case .ocean: return "Ocean"
        case .forest: return "Forest"
        case .plum: return "Plum"
        case .graphite: return "Graphite"
        }
    }
    var accent: Color {
        switch self {
        case .clay: return Theme.clay
        case .ocean: return Color(red: 0.16, green: 0.47, blue: 0.71)
        case .forest: return Color(red: 0.23, green: 0.52, blue: 0.36)
        case .plum: return Color(red: 0.55, green: 0.30, blue: 0.60)
        case .graphite: return Color(red: 0.38, green: 0.38, blue: 0.40)
        }
    }
    var isPro: Bool { self != .clay }

    /// The accent the user picked, or Clay if Pro isn't unlocked.
    static func current(isPro: Bool) -> Color {
        let t = AppTheme(rawValue: SharedStore.defaults.string(forKey: "theme") ?? "") ?? .clay
        return (t.isPro && !isPro) ? Theme.clay : t.accent
    }
}
