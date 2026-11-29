import Foundation

struct StatusData: Codable, Equatable {
    var updated: Double = 0
    var serverTime: Double?
    var sessions: [Session] = []
    var activeCount: Int = 0
    var today: DayTotals = .init()
    var limits: Limits = .init()
    var history: [DayTotals] = []
    var tasks: [TaskRecord] = []

    enum CodingKeys: String, CodingKey {
        case updated, sessions, today, limits, history, tasks
        case serverTime = "server_time", activeCount = "active_count"
    }

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        updated = (try? c.decode(Double.self, forKey: .updated)) ?? 0
        serverTime = try? c.decode(Double.self, forKey: .serverTime)
        sessions = (try? c.decode([Session].self, forKey: .sessions)) ?? []
        activeCount = (try? c.decode(Int.self, forKey: .activeCount)) ?? 0
        today = (try? c.decode(DayTotals.self, forKey: .today)) ?? .init()
        limits = (try? c.decode(Limits.self, forKey: .limits)) ?? .init()
        history = (try? c.decode([DayTotals].self, forKey: .history)) ?? []
        tasks = (try? c.decode([TaskRecord].self, forKey: .tasks)) ?? []
    }

    var top: Session? { sessions.first }
    var updatedDate: Date { Date(timeIntervalSince1970: updated) }
    var needsPermission: Bool { sessions.contains { $0.status == .permission } }
}

enum SessionStatus: String, Codable {
    case working, permission, waiting, idle
    init(from decoder: Decoder) throws {
        self = SessionStatus(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .idle
    }
}

struct Session: Codable, Equatable, Identifiable {
    var id: String
    var project: String?
    var status: SessionStatus
    var activity: String?
    var permission: String?
    var prompt: String?
    var workSummary: String?
    var steps: [String]?
    var taskStarted: Double?
    var taskEnded: Double?
    var updated: Double?
    var model: String?
    var contextUsed: Int?
    var contextMax: Int?
    var contextLeftPct: Int?
    var tokensOut: Int?
    var tokensIn: Int?

    enum CodingKeys: String, CodingKey {
        case id, project, status, activity, permission, prompt, steps, updated, model
        case workSummary = "work_summary", taskStarted = "task_started", taskEnded = "task_ended"
        case contextUsed = "context_used", contextMax = "context_max", contextLeftPct = "context_left_pct"
        case tokensOut = "tokens_out", tokensIn = "tokens_in"
    }

    var name: String { (project?.isEmpty == false ? project : nil) ?? "Claude Code" }
    var startDate: Date? { taskStarted.map { Date(timeIntervalSince1970: $0) } }
    var isRunning: Bool { (status == .working || status == .permission) && taskEnded == nil }
    var duration: TimeInterval? {
        guard let s = taskStarted else { return nil }
        return (taskEnded ?? Date().timeIntervalSince1970) - s
    }
    var headline: String {
        status == .permission ? (permission ?? activity ?? "Waiting for approval") : (activity ?? "Ready")
    }
    var modelName: String? {
        guard let m = model else { return nil }
        if !m.hasPrefix("claude-") { return m }
        // claude-opus-5-5 -> Opus 5.5
        let parts = m.dropFirst(7).split(separator: "-")
        guard let fam = parts.first else { return m }
        let ver = parts.dropFirst().prefix(2).joined(separator: ".")
        return fam.prefix(1).uppercased() + fam.dropFirst() + (ver.isEmpty ? "" : " " + ver)
    }
}

struct DayTotals: Codable, Equatable, Identifiable {
    var date: String?
    var input: Int = 0
    var output: Int = 0
    var cache: Int = 0
    var tasks: Int = 0
    var edits: Int = 0
    var commands: Int = 0
    var seconds: Double = 0

    var id: String { date ?? "today" }
    var tokens: Int { input + output }

    enum CodingKeys: String, CodingKey { case date, input = "in", output = "out", cache, tasks, edits, commands, seconds }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try? c.decode(String.self, forKey: .date)
        input = (try? c.decode(Int.self, forKey: .input)) ?? 0
        output = (try? c.decode(Int.self, forKey: .output)) ?? 0
        cache = (try? c.decode(Int.self, forKey: .cache)) ?? 0
        tasks = (try? c.decode(Int.self, forKey: .tasks)) ?? 0
        edits = (try? c.decode(Int.self, forKey: .edits)) ?? 0
        commands = (try? c.decode(Int.self, forKey: .commands)) ?? 0
        seconds = (try? c.decode(Double.self, forKey: .seconds)) ?? 0
    }
    var day: Date? {
        guard let date else { return nil }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return f.date(from: date)
    }
}

struct Limits: Codable, Equatable {
    struct Window: Codable, Equatable {
        var used: Double
        var resetsAt: Double?
        enum CodingKeys: String, CodingKey { case used, resetsAt = "resets_at" }
        var left: Double { max(0, 100 - used) }
        var resetDate: Date? {
            guard let r = resetsAt else { return nil }
            return Date(timeIntervalSince1970: r > 1e12 ? r / 1000 : r)
        }
    }
    var fiveHour: Window?
    var sevenDay: Window?
    enum CodingKeys: String, CodingKey { case fiveHour = "five_hour", sevenDay = "seven_day" }
}

struct TaskRecord: Codable, Equatable, Identifiable {
    var project: String?
    var prompt: String?
    var started: Double
    var ended: Double
    var edits: Int?
    var commands: Int?
    var reads: Int?
    var tokens: Int?
    var id: Double { started }
    var duration: TimeInterval { ended - started }
    var endDate: Date { Date(timeIntervalSince1970: ended) }
}
