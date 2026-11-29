import SwiftUI

private struct AccentKey: EnvironmentKey { static let defaultValue = Theme.clay }
extension EnvironmentValues {
    var accent: Color {
        get { self[AccentKey.self] }
        set { self[AccentKey.self] = newValue }
    }
}

// MARK: - Palette and type

enum Paper {
    /// Warm paper in light mode, warm charcoal in dark mode.
    static let background = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.086, green: 0.075, blue: 0.067, alpha: 1)
        : UIColor(red: 0.957, green: 0.937, blue: 0.902, alpha: 1) })
    static let raised = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.13, green: 0.118, blue: 0.106, alpha: 1)
        : UIColor(red: 0.988, green: 0.976, blue: 0.957, alpha: 1) })
    static let line = Color.primary.opacity(0.08)
}

extension Font {
    static func display(_ style: Font.TextStyle, _ weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif, weight: weight)
    }
}

// MARK: - Flow: bits that drift in as you scroll

extension View {
    /// Fades, lifts and settles content as it scrolls into view.
    func flowIn(_ amount: CGFloat = 1) -> some View {
        scrollTransition(.interactive(timingCurve: .easeOut)) { content, phase in
            content
                .opacity(1 - abs(phase.value) * 0.55 * amount)
                .scaleEffect(1 - abs(phase.value) * 0.06 * amount, anchor: phase.value < 0 ? .bottom : .top)
                .offset(y: phase.value * 26 * amount)
                .blur(radius: abs(phase.value) * 2 * amount)
        }
    }

    /// Slower drift for big headers: moves at half speed and fades out.
    func parallax(_ speed: CGFloat = 0.45) -> some View {
        visualEffect { content, proxy in
            let y = proxy.frame(in: .scrollView).minY
            return content
                .offset(y: y < 0 ? -y * speed : y * 0.15)
                .opacity(y < 0 ? max(0.15, 1 + y / 320) : 1)
                .scaleEffect(y > 0 ? 1 + y / 900 : 1, anchor: .top)
        }
    }
}

/// A section with a small serif title and no box, so the page reads like a journal.
struct Section2<Content: View>: View {
    var title: String
    var trailing: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.display(.title3)).foregroundStyle(.primary)
                Spacer()
                if let trailing { Text(trailing).font(.footnote).foregroundStyle(.secondary) }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .flowIn()
    }
}

/// Soft raised surface used sparingly.
struct Surface<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(Paper.raised, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Paper.line))
    }
}

/// Breathing dot that shows Claude's state.
struct StatusOrb: View {
    var status: SessionStatus?
    var size: CGFloat = 14
    var body: some View {
        let c = Theme.color(status)
        let alive = status == .working || status == .permission
        ZStack {
            if alive {
                Circle().fill(c.opacity(0.25))
                    .phaseAnimator([0.9, 1.9]) { v, s in v.scaleEffect(s).opacity(2 - s) }
                        animation: { _ in .easeInOut(duration: 1.4) }
            }
            Circle().fill(c)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Ring gauge that sweeps in when it appears.
struct Ring: View {
    var value: Double // 0–100
    var label: String
    var caption: String?
    var color: Color
    @State private var shown = 0.0
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Paper.line, lineWidth: 10)
                Circle().trim(from: 0, to: shown / 100)
                    .stroke(color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(Int(value.rounded()))%").font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit()
                    Text("left").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 104, height: 104)
            Text(label).font(.subheadline.weight(.semibold))
            if let caption { Text(caption).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity)
        .onAppear { withAnimation(.spring(duration: 1.1, bounce: 0.2).delay(0.1)) { shown = value } }
        .onChange(of: value) { _, v in withAnimation(.spring) { shown = v } }
        .accessibilityElement(children: .combine)
    }
}

/// Words for each state, written like a person would say them.
extension SessionStatus? {
    var headline: String {
        switch self {
        case .working: return "Working"
        case .permission: return "Needs you"
        case .waiting: return "Your turn"
        case .idle: return "All done"
        case nil: return "Quiet"
        }
    }
}
