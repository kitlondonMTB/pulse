import SwiftUI

enum Theme {
    static let clay = Color(red: 0.851, green: 0.467, blue: 0.341)    // #D97757
    static let permission = Color(red: 1.0, green: 0.27, blue: 0.23)
    static let waiting = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let done = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let warn = Color(red: 1.0, green: 0.62, blue: 0.04)

    static func color(_ s: SessionStatus?) -> Color {
        switch s {
        case .working: return clay
        case .permission: return permission
        case .waiting: return waiting
        case .idle: return done
        case nil: return .secondary
        }
    }
    static func label(_ s: SessionStatus?) -> String {
        switch s {
        case .working: return "Working"
        case .permission: return "Needs permission"
        case .waiting: return "Waiting for you"
        case .idle: return "Done"
        case nil: return "No session"
        }
    }
    static func symbol(_ s: SessionStatus?) -> String {
        switch s {
        case .working: return "bolt.fill"
        case .permission: return "hand.raised.fill"
        case .waiting: return "bubble.left.fill"
        case .idle: return "checkmark.circle.fill"
        case nil: return "moon.zzz.fill"
        }
    }
    static func limitColor(_ left: Double) -> Color {
        left < 15 ? permission : left < 35 ? warn : clay
    }
}

struct StatusPill: View {
    var status: SessionStatus?
    var compact = false
    var body: some View {
        Label(Theme.label(status), systemImage: Theme.symbol(status))
            .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(Theme.color(status))
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, compact ? 3 : 4)
            .background(Theme.color(status).opacity(0.16), in: Capsule())
    }
}

struct UsageBar: View {
    var label: String
    var leftPct: Double
    var detail: String? = nil
    var compact = false
    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 5) {
            HStack(spacing: 4) {
                Text(label).foregroundStyle(.secondary)
                Spacer(minLength: 2)
                Text("\(Int(leftPct.rounded()))%").fontWeight(.semibold).monospacedDigit()
            }
            .font(compact ? .caption2 : .subheadline)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Capsule().fill(Theme.limitColor(leftPct))
                        .frame(width: max(compact ? 5 : 8, g.size.width * min(1, max(0, leftPct / 100))))
                }
            }
            .frame(height: compact ? 5 : 8)
            if let detail {
                Text(detail).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

/// Live-ticking timer while running, "took 4m 12s" when finished.
struct ElapsedView: View {
    var session: Session?
    var font: Font = .caption
    var body: some View {
        if let s = session, let start = s.startDate {
            HStack(spacing: 3) {
                Image(systemName: "timer")
                if s.isRunning {
                    Text(start, style: .timer).monospacedDigit()
                } else if let d = s.duration {
                    Text("took " + Fmt.duration(d))
                }
            }
            .font(font)
            .lineLimit(1)
        }
    }
}

extension Limits.Window {
    var resetText: String? {
        guard let d = resetDate else { return nil }
        let f = DateFormatter()
        f.dateFormat = d.timeIntervalSinceNow > 20 * 3600 ? "EEE h:mma" : "h:mma"
        return "Resets " + f.string(from: d).lowercased()
    }
}
