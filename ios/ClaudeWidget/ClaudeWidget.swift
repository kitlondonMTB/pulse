import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Configuration

enum WidgetShow: String, AppEnum {
    case status, usage, summary
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static var caseDisplayRepresentations: [WidgetShow: DisplayRepresentation] = [
        .status: "Status", .usage: "Usage", .summary: "Summary",
    ]
}

struct ClaudeWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Claude"
    static var description = IntentDescription("Choose what a small widget shows. Stack two small widgets for a tall one.")
    @Parameter(title: "Show", default: .status) var show: WidgetShow
}

struct RefreshIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Claude"
    func perform() async throws -> some IntentResult { .result() }
}

// MARK: - Timeline

struct Entry: TimelineEntry {
    var date: Date
    var data: StatusData
    var source: StatusClient.Source
    var show: WidgetShow = .status
    var pro = true
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, data: .demo, source: .demo) }

    func snapshot(for config: ClaudeWidgetIntent, in context: Context) async -> Entry {
        if context.isPreview { return Entry(date: .now, data: .demo, source: .demo, show: config.show) }
        let (d, s) = await StatusClient.fetch(timeout: 4)
        return Entry(date: .now, data: d, source: s, show: config.show, pro: await ProProduct.isEntitled())
    }

    func timeline(for config: ClaudeWidgetIntent, in context: Context) async -> Timeline<Entry> {
        let (d, s) = await StatusClient.fetch(timeout: 6)
        let busy = d.sessions.contains { $0.status == .working || $0.status == .permission }
        let next = Date().addingTimeInterval(busy ? 120 : 600)
        let pro = await ProProduct.isEntitled()
        return Timeline(entries: [Entry(date: .now, data: d, source: s, show: config.show, pro: pro)], policy: .after(next))
    }
}

// MARK: - Views

struct Header: View {
    var entry: Entry
    var showCount = false
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "waveform.path.ecg").foregroundStyle(AppTheme.current(isPro: entry.pro))
            Text("Pulse").fontWeight(.bold)
            Spacer(minLength: 0)
            if showCount && entry.data.activeCount > 1 {
                Text("\(entry.data.activeCount) active").foregroundStyle(.secondary)
            }
            if entry.source == .cached {
                Image(systemName: "wifi.slash").foregroundStyle(.secondary)
            }
            Button(intent: RefreshIntent()) {
                Image(systemName: "arrow.clockwise").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .font(.caption)
    }
}

struct LimitOrContext: View {
    var data: StatusData
    var body: some View {
        if let f = data.limits.fiveHour {
            UsageBar(label: "5-hr left", leftPct: f.left, compact: true)
        } else if let c = data.top?.contextLeftPct {
            UsageBar(label: "Context left", leftPct: Double(c), compact: true)
        } else {
            HStack {
                Text("Today").foregroundStyle(.secondary)
                Spacer()
                Text("\(Fmt.tokens(data.today.tokens)) tokens").fontWeight(.semibold)
            }
            .font(.caption2)
        }
    }
}

struct SmallStatus: View {
    var entry: Entry
    var body: some View {
        let s = entry.data.top
        VStack(alignment: .leading, spacing: 5) {
            Header(entry: entry)
            StatusPill(status: s?.status, compact: true)
            if s?.status == .permission {
                Text("Approve on your Mac").font(.caption2.weight(.bold)).foregroundStyle(Theme.permission)
            } else {
                Text(s?.name ?? "Claude Code").font(.caption2.weight(.medium)).foregroundStyle(.secondary).lineLimit(1)
            }
            Text(s?.headline ?? "Idle on your Mac").font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            ElapsedView(session: s, font: .caption2).foregroundStyle(.secondary)
            LimitOrContext(data: entry.data)
        }
    }
}

struct SmallUsage: View {
    var entry: Entry
    var body: some View {
        let d = entry.data
        VStack(alignment: .leading, spacing: 6) {
            Text("USAGE").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            if let f = d.limits.fiveHour { UsageBar(label: "5-hr left", leftPct: f.left, compact: true) }
            if let w = d.limits.sevenDay { UsageBar(label: "Weekly left", leftPct: w.left, compact: true) }
            if let c = d.top?.contextLeftPct { UsageBar(label: "Context left", leftPct: Double(c), compact: true) }
            Spacer(minLength: 0)
            HStack {
                VStack(alignment: .leading) {
                    Text(Fmt.tokens(d.today.tokens)).font(.headline).monospacedDigit()
                    Text("tokens today").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("\(d.today.tasks)").font(.headline).monospacedDigit()
                    Text("tasks").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct SmallSummary: View {
    var entry: Entry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SUMMARY").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            Text(Summary.today(entry.data)).font(.caption).lineLimit(7).minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
    }
}

struct MediumView: View {
    var entry: Entry
    var body: some View {
        let s = entry.data.top
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Header(entry: entry)
                StatusPill(status: s?.status, compact: true)
                Text(s?.name ?? "Claude Code").font(.caption2.weight(.medium)).foregroundStyle(.secondary).lineLimit(1)
                Text(s?.headline ?? "Idle on your Mac").font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(Summary.session(s)).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 0)
                ElapsedView(session: s, font: .caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                Text("USAGE").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                if let f = entry.data.limits.fiveHour { UsageBar(label: "5-hr left", leftPct: f.left, compact: true) }
                if let w = entry.data.limits.sevenDay { UsageBar(label: "Weekly", leftPct: w.left, compact: true) }
                if let c = s?.contextLeftPct { UsageBar(label: "Context", leftPct: Double(c), compact: true) }
                Spacer(minLength: 0)
                HStack {
                    Text("Today").foregroundStyle(.secondary)
                    Spacer()
                    Text(Fmt.tokens(entry.data.today.tokens)).fontWeight(.semibold)
                }
                .font(.caption2)
            }
            .padding(10)
            .frame(width: 130)
            .frame(maxHeight: .infinity)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}

struct LargeView: View {
    var entry: Entry
    var body: some View {
        let d = entry.data
        let s = d.top
        VStack(alignment: .leading, spacing: 8) {
            Header(entry: entry, showCount: true).font(.subheadline)
            HStack {
                StatusPill(status: s?.status)
                Spacer()
                ElapsedView(session: s, font: .subheadline.weight(.medium))
            }
            if s?.status == .permission {
                HStack(spacing: 8) {
                    Image(systemName: "hand.raised.fill").foregroundStyle(Theme.permission)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Approve on your Mac").font(.caption.weight(.bold)).foregroundStyle(Theme.permission)
                        Text(s?.permission ?? "").font(.caption).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(8)
                .background(Theme.permission.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text([s?.name ?? "Claude Code", s?.modelName].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                Text(s?.activity ?? "Idle on your Mac").font(.headline).lineLimit(1)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("YOUR DAY").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                Text(Summary.today(d)).font(.caption).lineLimit(4).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer(minLength: 0)
            HStack(spacing: 12) {
                if let f = d.limits.fiveHour { UsageBar(label: "5-hr left", leftPct: f.left, compact: true) }
                if let c = s?.contextLeftPct { UsageBar(label: "Context left", leftPct: Double(c), compact: true) }
            }
            ForEach(d.sessions.dropFirst().prefix(2)) { o in
                HStack(spacing: 6) {
                    Circle().fill(Theme.color(o.status)).frame(width: 6, height: 6)
                    Text("\(o.name): \(o.status == .permission ? "needs permission" : (o.activity ?? ""))")
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

struct AccessoryRect: View {
    var entry: Entry
    var body: some View {
        let s = entry.data.top
        VStack(alignment: .leading, spacing: 1) {
            Label(Theme.label(s?.status), systemImage: Theme.symbol(s?.status)).font(.headline).widgetAccentable()
            Text(s?.headline ?? "Idle").font(.caption).lineLimit(1)
            if let f = entry.data.limits.fiveHour {
                Text("\(Int(f.left))% of 5-hr limit left").font(.caption2)
            } else if let c = s?.contextLeftPct {
                Text("\(c)% context left").font(.caption2)
            }
        }
    }
}

struct AccessoryCircle: View {
    var entry: Entry
    var body: some View {
        let s = entry.data.top
        let left = entry.data.limits.fiveHour?.left ?? Double(s?.contextLeftPct ?? 100)
        Gauge(value: left, in: 0...100) {
            Image(systemName: Theme.symbol(s?.status))
        } currentValueLabel: {
            Text("\(Int(left))")
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
    }
}

struct LockedWidget: View {
    @Environment(\.widgetFamily) private var family
    var body: some View {
        if [.accessoryCircular, .accessoryInline, .accessoryRectangular].contains(family) {
            Label("Pulse Pro", systemImage: "lock.fill")
        } else {
            VStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.title2).foregroundStyle(Theme.clay)
                Text("Pulse Pro").font(.headline)
                Text("Open Pulse to unlock this widget.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct WidgetRoot: View {
    @Environment(\.widgetFamily) private var family
    var entry: Entry
    var isFree: Bool { family == .systemSmall && entry.show == .status }
    var body: some View {
        Group {
            if !entry.pro && !isFree {
                LockedWidget()
            } else {
            switch family {
            case .systemSmall:
                switch entry.show {
                case .status: SmallStatus(entry: entry)
                case .usage: SmallUsage(entry: entry)
                case .summary: SmallSummary(entry: entry)
                }
            case .systemMedium: MediumView(entry: entry)
            case .accessoryRectangular: AccessoryRect(entry: entry)
            case .accessoryCircular: AccessoryCircle(entry: entry)
            case .accessoryInline:
                Label("\(Theme.label(entry.data.top?.status)) · \(entry.data.top?.name ?? "Claude")",
                      systemImage: Theme.symbol(entry.data.top?.status))
            default: LargeView(entry: entry)
            }
            }
        }
        .containerBackground(for: .widget) { Color(.systemBackground) }
        .widgetURL(URL(string: entry.pro || isFree ? "pulsemonitor://now" : "pulsemonitor://pro"))
    }
}

// MARK: - Widget

struct ClaudeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ClaudeWidget", intent: ClaudeWidgetIntent.self, provider: Provider()) { entry in
            WidgetRoot(entry: entry)
        }
        .configurationDisplayName("Pulse")
        .description("What Claude is doing, permissions it needs, your usage, and a summary of your day.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

@main
struct ClaudeWidgetBundle: WidgetBundle {
    var body: some Widget { ClaudeWidget() }
}

#Preview(as: .systemSmall) { ClaudeWidget() } timeline: { Entry(date: .now, data: .demo, source: .demo) }
#Preview(as: .systemMedium) { ClaudeWidget() } timeline: { Entry(date: .now, data: .demo, source: .demo) }
#Preview(as: .systemLarge) { ClaudeWidget() } timeline: { Entry(date: .now, data: .demo, source: .demo) }
