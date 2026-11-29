import Foundation

/// Fetches status from the Mac over Wi-Fi and keeps the last good copy.
enum StatusClient {
    enum Source: Equatable { case live, cached, demo }

    private static let cacheKey = "lastStatus"
    static var isConfigured: Bool { Pairing.isPaired }
    static var demoMode: Bool { SharedStore.defaults.bool(forKey: "demoMode") }

    /// The address that last worked, for display.
    static var host: String { SharedStore.defaults.string(forKey: "lastGoodHost") ?? Pairing.addresses.first ?? "Not paired" }

    static func fetch(timeout: TimeInterval = 6) async -> (StatusData, Source) {
        if demoMode || !isConfigured { return (.demo, .demo) }
        let key = Pairing.key ?? ""
        var addresses = Pairing.addresses
        if let good = SharedStore.defaults.string(forKey: "lastGoodHost"), let i = addresses.firstIndex(of: good) {
            addresses.insert(addresses.remove(at: i), at: 0)
        }
        for address in addresses {
            guard let url = URL(string: "http://\(address):\(Pairing.port)/status") else { continue }
            var req = URLRequest(url: url)
            req.timeoutInterval = timeout / Double(max(1, addresses.count))
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  (resp as? HTTPURLResponse)?.statusCode == 200,
                  let status = try? JSONDecoder().decode(StatusData.self, from: data) else { continue }
            SharedStore.defaults.set(data, forKey: cacheKey)
            SharedStore.defaults.set(address, forKey: "lastGoodHost")
            return (status, .live)
        }
        // Mac not reachable: fall back to the last good update.
        if let d = SharedStore.defaults.data(forKey: cacheKey),
           let s = try? JSONDecoder().decode(StatusData.self, from: d) {
            return (s, .cached)
        }
        return (StatusData(), .cached)
    }
}

// MARK: - Plain-English summary

enum Summary {
    static func today(_ d: StatusData) -> String {
        let t = d.today
        let todaysTasks = d.tasks.filter { Calendar.current.isDateInToday($0.endDate) }
        let projects = Array(Set(todaysTasks.compactMap(\.project) + d.sessions.compactMap(\.project))).sorted()
        var parts: [String] = []
        if t.tasks > 0 {
            var s = "Today you've finished \(t.tasks) task\(t.tasks == 1 ? "" : "s")"
            if !projects.isEmpty {
                s += projects.count == 1 ? " in \(projects[0])" : " across \(projects.count) projects"
            }
            parts.append(s + ".")
            var work: [String] = []
            if t.edits > 0 { work.append("\(t.edits) file edit\(t.edits == 1 ? "" : "s")") }
            if t.commands > 0 { work.append("\(t.commands) command\(t.commands == 1 ? "" : "s")") }
            if t.seconds > 0 { work.append(Fmt.duration(t.seconds) + " of Claude time") }
            if !work.isEmpty { parts.append("Claude made " + Fmt.list(work) + ".") }
        } else if t.tokens == 0 && d.sessions.isEmpty {
            parts.append("Nothing yet today. Start Claude Code on your Mac and it'll show up here.")
        }
        if t.tokens > 0 { parts.append("You've used \(Fmt.tokens(t.tokens)) tokens.") }
        if let s = d.top {
            switch s.status {
            case .permission: parts.append("Right now Claude needs your OK in \(s.name).")
            case .working: parts.append("Right now it's working in \(s.name).")
            case .waiting: parts.append("Claude is waiting for your reply in \(s.name).")
            case .idle: break
            }
        }
        if let f = d.limits.fiveHour, f.left < 25 {
            parts.append("Heads up: only \(Int(f.left))% of your 5-hour limit is left.")
        }
        return parts.joined(separator: " ")
    }

    static func session(_ s: Session?) -> String {
        guard let s else { return "Nothing running right now." }
        let ask = s.prompt.map { "“\($0)”" } ?? "No request yet"
        if let w = s.workSummary, !w.isEmpty { return "\(ask) — \(w) so far." }
        return ask
    }
}

enum Fmt {
    static func tokens(_ n: Int) -> String {
        let d = Double(n)
        if d >= 1e6 { return String(format: d >= 1e7 ? "%.0fM" : "%.1fM", d / 1e6) }
        if d >= 1e3 { return String(format: d >= 1e4 ? "%.0fk" : "%.1fk", d / 1e3) }
        return "\(n)"
    }
    static func duration(_ t: TimeInterval) -> String {
        let s = max(0, Int(t)), h = s / 3600, m = (s % 3600) / 60
        if h > 0 { return "\(h)h \(m)m" }
        if m > 0 { return "\(m)m \(s % 60)s" }
        return "\(s)s"
    }
    static func list(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) and \(items[1])"
        default: return items.dropLast().joined(separator: ", ") + ", and " + items.last!
        }
    }
}

// MARK: - Demo data (used until the Mac is set up)

extension StatusData {
    /// Fixed once per launch so demo timers keep counting instead of resetting.
    private static let demoClock = Date().timeIntervalSince1970

    static var demo: StatusData {
        let t = demoClock
        var d = StatusData()
        d.updated = t - 15
        d.activeCount = 2
        d.today = { var x = DayTotals(); x.input = 182_400; x.output = 46_300; x.tasks = 6; x.edits = 31; x.commands = 18; x.seconds = 4_310; return x }()
        d.limits = Limits(fiveHour: .init(used: 38, resetsAt: t + 2.2 * 3600), sevenDay: .init(used: 61, resetsAt: t + 3 * 86400))
        d.sessions = [
            Session(id: "a1", project: "claude wiget", status: .permission, activity: "Running: Install widget hooks",
                    permission: "Run: ./install.sh", prompt: "Make an iPhone app and widget that shows a summary of my Claude info",
                    workSummary: "6 edits, 4 commands, 3 reads",
                    steps: ["Reading settings.json", "Writing Models.swift", "Writing ContentView.swift", "Running: Build the app"],
                    taskStarted: t - 554, taskEnded: nil, updated: t - 15, model: "claude-opus-5-5",
                    contextUsed: 58_000, contextMax: 200_000, contextLeftPct: 71, tokensOut: 21_400, tokensIn: 75_000),
            Session(id: "b2", project: "Island", status: .working, activity: "Editing NotchView.swift", permission: nil,
                    prompt: "Fix the notch animation", workSummary: "2 edits", steps: ["Editing NotchView.swift"],
                    taskStarted: t - 95, taskEnded: nil, updated: t - 30, model: "claude-sonnet-5-5",
                    contextUsed: 24_000, contextMax: 200_000, contextLeftPct: 88, tokensOut: 3_000, tokensIn: 20_000),
        ]
        let cal = Calendar.current
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let tokens = [120_000, 340_000, 90_000, 410_000, 260_000, 150_000, 228_700]
        d.history = (0..<7).map { i in
            var x = DayTotals()
            x.date = f.string(from: cal.date(byAdding: .day, value: i - 6, to: Date())!)
            x.output = tokens[i] / 5; x.input = tokens[i] - x.output
            x.tasks = [3, 9, 2, 11, 7, 4, 6][i]
            return x
        }
        d.tasks = [
            TaskRecord(project: "Island", prompt: "Add the weather to the lock screen card", started: t - 4000, ended: t - 3420, edits: 5, commands: 3, reads: 4, tokens: 41_000),
            TaskRecord(project: "claude wiget", prompt: "Make a Scriptable widget showing my Claude usage", started: t - 7600, ended: t - 6800, edits: 4, commands: 6, reads: 3, tokens: 88_000),
            TaskRecord(project: "Island", prompt: "Why does pairing fail on hotel Wi-Fi?", started: t - 12000, ended: t - 11700, edits: 0, commands: 2, reads: 6, tokens: 22_000),
        ]
        return d
    }
}
