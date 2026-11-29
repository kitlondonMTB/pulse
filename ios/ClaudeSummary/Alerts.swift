import Foundation
import UserNotifications
import BackgroundTasks

/// Pro: local notifications when Claude needs permission, finishes, or a limit runs low.
enum Alerts {
    static let refreshID = "pulse.refresh"
    private static let d = SharedStore.defaults

    static var enabled: Bool { d.bool(forKey: "alertsOn") && d.bool(forKey: "isProCached") }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Compare new status with what we've already told you about, and notify once per event.
    static func check(_ data: StatusData) {
        guard enabled else { return }
        var seen = Set(d.stringArray(forKey: "alertsSeen") ?? [])

        for s in data.sessions {
            if s.status == .permission {
                let key = "perm-\(s.id)-\(s.taskStarted ?? 0)-\(s.permission ?? "")"
                if !seen.contains(key) {
                    seen.insert(key)
                    post("\(s.name) needs your OK", s.permission ?? "Claude is waiting for permission on your Mac.", key)
                }
            }
            if d.bool(forKey: "alertDone"), s.status == .idle, let end = s.taskEnded, Date().timeIntervalSince1970 - end < 900 {
                let key = "done-\(s.id)-\(end)"
                if !seen.contains(key) {
                    seen.insert(key)
                    let took = s.duration.map { " in " + Fmt.duration($0) } ?? ""
                    post("\(s.name) is done", "Claude finished\(took): \(s.prompt ?? "your request")", key)
                }
            }
        }
        if let f = data.limits.fiveHour, f.left < 20 {
            let key = "limit5-\(Int(f.resetsAt ?? 0))"
            if !seen.contains(key) {
                seen.insert(key)
                post("Only \(Int(f.left))% of your 5-hour limit left", f.resetText ?? "", key)
            }
        }
        d.set(Array(seen.suffix(200)), forKey: "alertsSeen")
    }

    private static func post(_ title: String, _ body: String, _ id: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
    }

    // MARK: Background checks (iOS decides how often; usually every 15+ minutes)

    static func registerBackground() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshID, using: nil) { task in
            schedule()
            let work = Task {
                let (data, source) = await StatusClient.fetch(timeout: 8)
                if source == .live { check(data) }
                task.setTaskCompleted(success: true)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

    static func schedule() {
        guard enabled else { return }
        let req = BGAppRefreshTaskRequest(identifier: refreshID)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }
}

/// Shows alert banners even while Pulse is open.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
