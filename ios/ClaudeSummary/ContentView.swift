import SwiftUI
import Charts

struct ContentView: View {
    @EnvironmentObject var store: Store
    @State private var showPaywall = false
    @State private var pairFailed = false
    var body: some View {
        tabs
            .onOpenURL { url in
                switch url.host {
                case "pro": showPaywall = true
                case "pair": if Pairing.pair(from: url) { store.didPair() } else { pairFailed = true }
                default: break
                }
            }
            .alert("Couldn't pair", isPresented: $pairFailed) { Button("OK", role: .cancel) {} } message: {
                Text("That link isn't a Pulse pairing link. Run install.sh on your Mac again and scan the new code.")
            }
            .alert("Connected to your Mac", isPresented: $store.justPaired) { Button("Great", role: .cancel) {} } message: {
                Text("Pulse will now show what Claude Code is doing.")
            }
            .sheet(isPresented: $showPaywall) { PaywallView(reason: "Unlock every widget size, plus insights, alerts and themes.") }
    }
    var tabs: some View {
        TabView {
            NowView().tabItem { Label("Now", systemImage: "waveform.path.ecg") }
            UsageView().tabItem { Label("Usage", systemImage: "gauge.with.dots.needle.50percent") }
            ActivityView().tabItem { Label("Activity", systemImage: "clock.arrow.circlepath") }
            InsightsView().tabItem { Label("Insights", systemImage: "sparkles") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}

// MARK: - Shared bits

struct ConnectionNote: View {
    @EnvironmentObject var store: Store
    var body: some View {
        switch store.source {
        case .live: EmptyView()
        case .demo:
            note("wand.and.stars", StatusClient.isConfigured ? "Demo data. Turn off demo mode in Settings to see yours." : "Demo data. Run install.sh on your Mac to connect.")
        case .cached:
            note("wifi.exclamationmark", "Can't reach your Mac, so this is the last update. Check you're on the same Wi-Fi.")
        }
    }
    func note(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Page<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 34) { content }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .background(Paper.background.ignoresSafeArea())
            .navigationTitle(title)
            .toolbarTitleDisplayMode(.inlineLarge)
            .refreshable { await store.refresh() }
        }
    }
}

// MARK: - Now

struct NowView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accent) private var accent
    @Environment(\.openURL) private var openURL

    var body: some View {
        let s = store.data.top
        Page(title: "Pulse") {
          if !store.isPaired && !store.demoMode {
            PairView()
          } else {
            Hero(session: s).parallax()

            if s?.status == .permission {
                PermissionNote(session: s!).flowIn()
            }

            if let p = s?.prompt {
                Section2(title: "You asked") {
                    HStack(alignment: .top, spacing: 14) {
                        Capsule().fill(accent).frame(width: 3)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(p).font(.display(.title3, .regular)).italic()
                            if let w = s?.workSummary, !w.isEmpty {
                                Text(w.prefix(1).uppercased() + w.dropFirst() + " so far").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if let steps = s?.steps, !steps.isEmpty {
                Section2(title: "Steps") {
                    StepsTimeline(steps: Array(steps.suffix(6)), running: s?.isRunning == true)
                }
            }

            Section2(title: "Your day") {
                Text(Summary.today(store.data)).font(.display(.body, .regular)).lineSpacing(4)
            }

            if let left = s?.contextLeftPct {
                Section2(title: "This chat", trailing: s?.contextUsed.map { "\(Fmt.tokens($0)) used" }) {
                    UsageBar(label: "Context left", leftPct: Double(left))
                }
            }

            let others = Array(store.data.sessions.dropFirst())
            if !others.isEmpty {
                Section2(title: "Also running") {
                    VStack(spacing: 0) {
                        ForEach(others) { o in
                            HStack(spacing: 12) {
                                StatusOrb(status: o.status, size: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(o.name).font(.subheadline.weight(.semibold))
                                    Text(o.headline).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                ElapsedView(session: o, font: .footnote).foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 12)
                            if o.id != others.last?.id { Divider() }
                        }
                    }
                }
            }

            Button { openURL(URL(string: "claude://")!) } label: {
                Label("Open the Claude app", systemImage: "arrow.up.forward")
                    .font(.subheadline.weight(.semibold))
            }
            .flowIn()

            ConnectionNote()
          }
        }
    }
}

struct Hero: View {
    var session: Session?
    @Environment(\.accent) private var accent
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                StatusOrb(status: session?.status, size: 14)
                Text([session?.name, session?.modelName].compactMap { $0 }.joined(separator: " · ").ifEmpty("Claude Code"))
                    .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            Text((session?.status).headline)
                .font(.system(size: 56, weight: .bold, design: .serif))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .contentTransition(.interpolate)
            Text(session?.activity ?? "Nothing running on your Mac right now.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
            if let s = session, let start = s.startDate {
                Group {
                    if s.isRunning { Text(start, style: .timer) }
                    else if let d = s.duration { Text("Took " + Fmt.duration(d)) }
                }
                .font(.system(size: 40, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.color(s.status))
                .padding(.top, 6)
            }
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct PermissionNote: View {
    var session: Session
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "hand.raised.fill").font(.title2).foregroundStyle(Theme.permission)
            VStack(alignment: .leading, spacing: 4) {
                Text("Approve on your Mac").font(.headline)
                Text(session.permission ?? session.activity ?? "Claude is waiting for permission.").font(.subheadline)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(Theme.permission.opacity(0.12), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct StepsTimeline: View {
    var steps: [String]
    var running: Bool
    @Environment(\.accent) private var accent
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                let last = i == steps.count - 1
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Circle()
                            .fill(last && running ? accent : Color.secondary.opacity(0.5))
                            .frame(width: 9, height: 9)
                            .padding(.top, 5)
                        if !last { Rectangle().fill(Paper.line).frame(width: 1.5).frame(maxHeight: .infinity) }
                    }
                    .frame(width: 10)
                    Text(step)
                        .font(.subheadline)
                        .foregroundStyle(last ? .primary : .secondary)
                        .padding(.bottom, last ? 0 : 14)
                }
                .flowIn(0.5)
            }
        }
    }
}

extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}

// MARK: - Usage

struct UsageView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accent) private var accent
    var body: some View {
        let d = store.data
        Page(title: "Usage") {
            Section2(title: "Limits left") {
                if d.limits.fiveHour == nil && d.limits.sevenDay == nil && d.top?.contextLeftPct == nil {
                    Text("Your plan limits show up after you use Claude Code in Terminal. The desktop app doesn't report them.")
                        .font(.subheadline).foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 8) {
                        if let f = d.limits.fiveHour { Ring(value: f.left, label: "5 hours", caption: f.resetText, color: Theme.limitColor(f.left)) }
                        if let w = d.limits.sevenDay { Ring(value: w.left, label: "This week", caption: w.resetText, color: Theme.limitColor(w.left)) }
                        if d.limits.fiveHour == nil || d.limits.sevenDay == nil, let c = d.top?.contextLeftPct {
                            Ring(value: Double(c), label: "This chat", caption: "Context", color: Theme.limitColor(Double(c)))
                        }
                    }
                }
            }

            Section2(title: "Today") {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        stat(Fmt.tokens(d.today.tokens), "tokens", "number")
                        stat("\(d.today.tasks)", "tasks done", "checkmark")
                        stat("\(d.today.edits)", "file edits", "pencil")
                        stat("\(d.today.commands)", "commands", "terminal")
                        stat(Fmt.duration(d.today.seconds), "Claude time", "timer")
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }

            Section2(title: "Last 7 days", trailing: "Pro") {
                ProGate(reason: "See how much you've used Claude over the last week.") {
                    WeekChart(history: d.history.isEmpty ? StatusData.demo.history : d.history)
                }
            }
            ConnectionNote()
        }
    }

    func stat(_ value: String, _ label: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(accent)
            Text(value).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit()
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(width: 128, alignment: .leading)
        .padding(16)
        .background(Paper.raised, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Paper.line))
        .scrollTransition(axis: .horizontal) { c, phase in
            c.scaleEffect(phase.isIdentity ? 1 : 0.9).opacity(phase.isIdentity ? 1 : 0.6)
                .rotation3DEffect(.degrees(phase.value * -12), axis: (0, 1, 0))
        }
    }
}

struct WeekChart: View {
    var history: [DayTotals]
    @Environment(\.accent) private var accent
    @State private var grow = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Chart(history) { day in
                BarMark(x: .value("Day", day.day ?? Date(), unit: .day),
                        y: .value("Tokens", grow ? day.tokens : 0))
                    .foregroundStyle(accent)
                    .cornerRadius(6)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) } }
            .chartYAxis { AxisMarks { v in AxisGridLine(); AxisValueLabel { if let n = v.as(Int.self) { Text(Fmt.tokens(n)) } } } }
            .frame(height: 180)
            let total = history.reduce(0) { $0 + $1.tokens }
            let tasks = history.reduce(0) { $0 + $1.tasks }
            Text("\(Fmt.tokens(total)) tokens and \(tasks) tasks this week").font(.footnote).foregroundStyle(.secondary)
        }
        .onAppear { withAnimation(.spring(duration: 0.9).delay(0.15)) { grow = true } }
    }
}

// MARK: - Activity

struct ActivityView: View {
    @EnvironmentObject var store: Store
    private let freeCount = 3
    var body: some View {
        let tasks = store.data.tasks
        Page(title: "Activity") {
            if let s = store.data.top, s.isRunning {
                Section2(title: "In progress") {
                    TaskRow(project: s.name, prompt: s.prompt, date: nil, duration: nil, edits: nil, commands: nil, tokens: nil, live: s)
                }
            }
            if tasks.isEmpty {
                Section2(title: "Finished") {
                    Text("Each time Claude finishes something, it shows up here.").font(.subheadline).foregroundStyle(.secondary)
                }
            } else {
                Section2(title: "Latest") {
                    ForEach(tasks.prefix(freeCount)) { t in row(t) }
                }
                if tasks.count > freeCount {
                    Section2(title: "Earlier", trailing: "Pro") {
                        ProGate(reason: "Keep the full log of everything Claude finished for you.") {
                            VStack(alignment: .leading, spacing: 20) {
                                ForEach(tasks.dropFirst(freeCount)) { t in row(t) }
                            }
                        }
                    }
                }
            }
        }
    }
    func row(_ t: TaskRecord) -> some View {
        TaskRow(project: t.project ?? "Claude Code", prompt: t.prompt, date: t.endDate, duration: t.duration,
                edits: t.edits, commands: t.commands, tokens: t.tokens, live: nil)
            .flowIn(0.5)
    }
}

struct TaskRow: View {
    var project: String
    var prompt: String?
    var date: Date?
    var duration: TimeInterval?
    var edits: Int?
    var commands: Int?
    var tokens: Int?
    var live: Session?
    @Environment(\.accent) private var accent
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(project).font(.footnote.weight(.semibold)).foregroundStyle(accent)
                Spacer()
                if let date {
                    Text(Calendar.current.isDateInToday(date) ? date.formatted(date: .omitted, time: .shortened)
                         : date.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Text(prompt ?? "Untitled task").font(.display(.body, .regular)).lineLimit(3)
            HStack(spacing: 14) {
                if let live { ElapsedView(session: live, font: .footnote) }
                else if let duration { Label(Fmt.duration(duration), systemImage: "timer") }
                if let edits, edits > 0 { Label("\(edits)", systemImage: "pencil") }
                if let commands, commands > 0 { Label("\(commands)", systemImage: "terminal") }
                if let tokens, tokens > 0 { Label(Fmt.tokens(tokens), systemImage: "number") }
            }
            .font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Insights (Pro)

struct InsightsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var pro: ProStore
    var body: some View {
        let d = pro.isPro ? store.data : .demo
        let i = Insights(d)
        Page(title: "Insights") {
            ProGate(reason: "Find your rhythm: streaks, busiest days and where your time goes.") {
                VStack(alignment: .leading, spacing: 34) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(i.streak)").font(.system(size: 72, weight: .bold, design: .serif)).contentTransition(.numericText())
                        Text(i.streak == 1 ? "day in a row with Claude" : "days in a row with Claude").font(.title3).foregroundStyle(.secondary)
                    }
                    .parallax(0.3)

                    Section2(title: "This week") {
                        InsightLine(icon: "calendar", title: "Busiest day", value: i.busiestDay)
                        InsightLine(icon: "folder", title: "Top project", value: i.topProject)
                        InsightLine(icon: "timer", title: "Average task", value: i.avgTask)
                        InsightLine(icon: "pencil.and.list.clipboard", title: "Edits per task", value: i.editsPerTask)
                        InsightLine(icon: "clock", title: "Usually finishes around", value: i.peakHour)
                    }
                    Section2(title: "In a sentence") {
                        Text(i.sentence).font(.display(.title3, .regular)).italic().lineSpacing(4)
                    }
                }
            }
        }
    }
}

struct InsightLine: View {
    var icon: String
    var title: String
    var value: String
    @Environment(\.accent) private var accent
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon).foregroundStyle(accent).frame(width: 26)
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold)).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
        .flowIn(0.5)
        .accessibilityElement(children: .combine)
    }
}

struct Insights {
    var streak = 0
    var busiestDay = "–"
    var topProject = "–"
    var avgTask = "–"
    var editsPerTask = "–"
    var peakHour = "–"
    var sentence = ""

    init(_ d: StatusData) {
        let active = d.history.map { $0.tokens > 0 || $0.tasks > 0 }
        for a in active.reversed() { if a { streak += 1 } else { break } }
        if let top = d.history.max(by: { $0.tokens < $1.tokens }), top.tokens > 0, let day = top.day {
            busiestDay = day.formatted(.dateTime.weekday(.wide)) + " · " + Fmt.tokens(top.tokens)
        }
        let byProject = Dictionary(grouping: d.tasks, by: { $0.project ?? "Claude Code" })
        if let p = byProject.max(by: { $0.value.count < $1.value.count }) {
            topProject = "\(p.key) · \(p.value.count) task\(p.value.count == 1 ? "" : "s")"
        }
        if !d.tasks.isEmpty {
            avgTask = Fmt.duration(d.tasks.map(\.duration).reduce(0, +) / Double(d.tasks.count))
            let edits = d.tasks.compactMap(\.edits).reduce(0, +)
            editsPerTask = String(format: "%.1f", Double(edits) / Double(d.tasks.count))
            let hours = d.tasks.map { Calendar.current.component(.hour, from: $0.endDate) }
            if let h = Dictionary(grouping: hours, by: { $0 }).max(by: { $0.value.count < $1.value.count })?.key,
               let date = Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Date()) {
                peakHour = date.formatted(date: .omitted, time: .shortened)
            }
        }
        let week = d.history.reduce(0) { $0 + $1.tokens }
        sentence = d.tasks.isEmpty
            ? "Once Claude finishes a few tasks, you'll see your patterns here."
            : "You've used \(Fmt.tokens(week)) tokens this week, mostly on \(byProject.max(by: { $0.value.count < $1.value.count })?.key ?? "your projects"). A typical task takes \(avgTask)."
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var pro: ProStore
    @AppStorage("customHost", store: SharedStore.defaults) private var customHost = ""
    @AppStorage("theme", store: SharedStore.defaults) private var theme = AppTheme.clay.rawValue
    @AppStorage("alertsOn", store: SharedStore.defaults) private var alertsOn = false
    @AppStorage("alertDone", store: SharedStore.defaults) private var alertDone = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { showPaywall = true } label: {
                        HStack(spacing: 14) {
                            Image(systemName: pro.isPro ? "checkmark.seal.fill" : "sparkles")
                                .font(.title2).foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pro.isPro ? "You have Pulse Pro" : "Pulse Pro").font(.headline).foregroundStyle(.primary)
                                Text(pro.isPro ? "Thanks for supporting Pulse." : "Every widget, insights, alerts and themes")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Toggle("Alerts", isOn: Binding(get: { alertsOn && pro.isPro }, set: { on in
                        guard pro.isPro else { showPaywall = true; return }
                        alertsOn = on
                        if on { Task { _ = await Alerts.requestPermission(); Alerts.schedule() } }
                    }))
                    if alertsOn && pro.isPro {
                        Toggle("Also when a task finishes", isOn: $alertDone)
                    }
                } header: { Text("Alerts") } footer: {
                    Text("Get a notification when Claude needs permission or your 5-hour limit drops below 20%. While Pulse is closed, iOS checks every 15 minutes or so.")
                }

                Section("Theme") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 16) {
                            ForEach(AppTheme.allCases) { t in
                                Button {
                                    if t.isPro && !pro.isPro { showPaywall = true } else { theme = t.rawValue }
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Circle().fill(t.accent).frame(width: 40, height: 40)
                                            if theme == t.rawValue && (!t.isPro || pro.isPro) {
                                                Image(systemName: "checkmark").font(.headline).foregroundStyle(.white)
                                            } else if t.isPro && !pro.isPro {
                                                Image(systemName: "lock.fill").font(.caption).foregroundStyle(.white)
                                            }
                                        }
                                        Text(t.name).font(.caption).foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(t.name + (t.isPro && !pro.isPro ? ", Pro" : ""))
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .scrollIndicators(.hidden)
                }

                Section("Connection") {
                    LabeledContent("Status") {
                        switch store.source {
                        case .live: Label("Connected", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.done)
                        case .cached: Label("Not reachable", systemImage: "wifi.exclamationmark").foregroundStyle(Theme.warn)
                        case .demo: Label("Demo", systemImage: "wand.and.stars").foregroundStyle(.blue)
                        }
                    }
                    LabeledContent("Mac", value: store.isPaired ? StatusClient.host : "Not paired")
                    if store.data.updated > 0 {
                        LabeledContent("Last Claude update") { Text(store.data.updatedDate, style: .relative) }
                    }
                    TextField("Different Mac address (optional)", text: $customHost)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Toggle("Demo mode", isOn: $store.demoMode)
                    if store.isPaired {
                        Button("Unpair this Mac", role: .destructive) { store.unpair() }
                    } else {
                        Text("To connect, run install.sh on your Mac and scan the QR code with your Camera.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }

                Section("Widgets") {
                    Text("Press and hold your Home Screen, tap Edit › Add Widget, and search for Pulse. The small Status widget is free. Medium, large, Lock Screen and the Usage and Summary options come with Pro.")
                    Text("For a tall widget, stack two small ones and set one to Status and the other to Usage or Summary.")
                }
                .font(.subheadline)
            }
            .scrollContentBackground(.hidden)
            .background(Paper.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }
}
