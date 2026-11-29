import SwiftUI
import WidgetKit
import UserNotifications

@main
struct ClaudeSummaryApp: App {
    @StateObject private var store = Store()
    @StateObject private var pro = ProStore()
    @AppStorage("theme", store: SharedStore.defaults) private var theme = AppTheme.clay.rawValue
    @Environment(\.scenePhase) private var phase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        Alerts.registerBackground()
    }

    private var accent: Color {
        let t = AppTheme(rawValue: theme) ?? .clay
        return (t.isPro && !pro.isPro) ? Theme.clay : t.accent
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(pro)
                .environment(\.accent, accent)
                .tint(accent)
                .onChange(of: phase) { _, p in
                    if p == .active { store.start() } else { store.stop(); Alerts.schedule() }
                }
                .onChange(of: pro.isPro) { _, _ in WidgetCenter.shared.reloadAllTimelines() }
        }
    }
}

@MainActor
final class Store: ObservableObject {
    @Published var data = StatusData()
    @Published var source: StatusClient.Source = .cached
    @Published var lastFetch: Date?
    @AppStorage("demoMode", store: SharedStore.defaults) var demoMode = false
    @Published var isPaired = Pairing.isPaired
    @Published var justPaired = false
    private var timer: Task<Void, Never>?
    private var lastSignature = ""

    func start() {
        timer?.cancel()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
    func stop() { timer?.cancel(); timer = nil }

    func didPair() {
        demoMode = false
        isPaired = Pairing.isPaired
        justPaired = true
        Task { await refresh() }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func unpair() {
        Pairing.unpair()
        isPaired = false
        data = StatusData()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func refresh() async {
        let (d, s) = await StatusClient.fetch()
        withAnimation(.smooth) { data = d; source = s }
        lastFetch = Date()
        if s == .live { Alerts.check(d) }
        // Nudge the widgets whenever something meaningful changes
        let sig = d.sessions.map { "\($0.id)\($0.status.rawValue)\($0.activity ?? "")" }.joined()
            + "\(d.today.tasks)\(Int(d.limits.fiveHour?.used ?? 0))"
        if sig != lastSignature {
            lastSignature = sig
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
