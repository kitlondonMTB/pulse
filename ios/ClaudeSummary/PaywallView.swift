import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject var pro: ProStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accent) private var accent
    @State private var showPrivacy = false
    var reason: String? = nil

    private let perks: [(String, String, String)] = [
        ("square.grid.2x2", "Every widget size", "Medium, large, tall and Lock Screen"),
        ("chart.bar.xaxis", "Usage history", "Seven days of tokens, tasks and limits"),
        ("list.bullet.rectangle", "Full activity log", "Every task Claude finished, by day"),
        ("sparkles", "Insights", "Your streak, busiest day and top project"),
        ("bell.badge", "Alerts", "Know when Claude needs you or limits run low"),
        ("paintpalette", "Themes", "Four extra accent colours"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    PreviewStack().padding(.top, 8)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Pulse Pro").font(.display(.largeTitle, .bold))
                        Text(reason ?? "Pay once. Every widget, every insight, yours to keep.")
                            .font(.title3).foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(perks, id: \.1) { icon, title, detail in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: icon)
                                    .font(.title3)
                                    .foregroundStyle(accent)
                                    .frame(width: 30)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(title).font(.headline)
                                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            .flowIn(0.6)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 16) {
                            Button("Restore Purchases") { Task { await pro.restore() } }
                            Spacer()
                            Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                            if let url = AppLinks.privacyPolicy { Link("Privacy", destination: url) }
                            else { Button("Privacy") { showPrivacy = true } }
                        }
                        .font(.footnote.weight(.medium))
                        .disabled(pro.purchasing)
                        Text("One-time purchase, not a subscription. Payment is charged to your Apple Account when you confirm. Pulse Pro works on every iPhone signed in to the same Apple Account.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(Paper.background)
            .safeAreaInset(edge: .bottom) { buyBar }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
            .alert("Pulse Pro", isPresented: Binding(get: { pro.message != nil }, set: { if !$0 { pro.message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(pro.message ?? "") }
            .sheet(isPresented: $showPrivacy) { PrivacyView() }
            .onChange(of: pro.isPro) { _, isPro in if isPro { dismiss() } }
        }
    }

    @ViewBuilder private var buyBar: some View {
        VStack(spacing: 8) {
            if pro.isPro {
                Label("You have Pulse Pro", systemImage: "checkmark.seal.fill")
                    .font(.headline).foregroundStyle(accent)
                    .frame(maxWidth: .infinity, minHeight: 54)
            } else if let product = pro.product {
                VStack(spacing: 2) {
                    Text(product.displayPrice).font(.system(.title, design: .rounded, weight: .bold))
                    Text("One-time payment").font(.subheadline).foregroundStyle(.secondary)
                }
                Button { Task { await pro.buy() } } label: {
                    Group {
                        if pro.purchasing { ProgressView().tint(.white) }
                        else { Text("Unlock Pulse Pro for \(product.displayPrice)") }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(pro.purchasing)
            } else if pro.loadFailed {
                Text("Couldn't load the price from the App Store.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button("Try again") { Task { await pro.load() } }
                    .buttonStyle(.bordered).buttonBorderShape(.capsule)
            } else {
                ProgressView().frame(minHeight: 54)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(.bar)
    }
}

/// Little floating widget mock-ups at the top of the paywall.
private struct PreviewStack: View {
    @Environment(\.accent) private var accent
    var body: some View {
        HStack(spacing: 12) {
            mini(height: 120) {
                HStack(spacing: 6) { StatusOrb(status: .working, size: 9); Text("Working").font(.caption.weight(.semibold)) }
                Text("Editing App.swift").font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Capsule().fill(accent).frame(width: 60, height: 5)
            }
            .phaseAnimator([0.0, -8.0]) { v, y in v.offset(y: y) } animation: { _ in .easeInOut(duration: 2.2) }
            mini(height: 150) {
                Text("This week").font(.caption.weight(.semibold))
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach([0.4, 0.8, 0.3, 1.0, 0.6, 0.5, 0.7], id: \.self) { h in
                        Capsule().fill(accent.opacity(0.35 + h * 0.6)).frame(width: 7, height: 70 * h)
                    }
                }
                Spacer()
            }
            .phaseAnimator([0.0, 8.0]) { v, y in v.offset(y: y) } animation: { _ in .easeInOut(duration: 2.6) }
            mini(height: 120) {
                Text("5-hr left").font(.caption.weight(.semibold))
                Text("62%").font(.system(.title3, design: .rounded, weight: .bold))
                Spacer()
                Image(systemName: "bell.badge.fill").foregroundStyle(accent)
            }
            .phaseAnimator([0.0, -6.0]) { v, y in v.offset(y: y) } animation: { _ in .easeInOut(duration: 1.9) }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
    func mini<C: View>(height: CGFloat, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4, content: c)
            .padding(10)
            .frame(width: 96, height: height, alignment: .topLeading)
            .background(Paper.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Paper.line))
    }
}

struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                Text("""
                Pulse reads Claude Code's status from your own Mac over your home Wi-Fi. That status never goes anywhere else: Pulse has no accounts, no analytics and no servers of its own.

                Purchases are handled entirely by Apple. Pulse only checks whether your Apple Account owns Pulse Pro.

                Alerts are created on your iPhone. Nothing is sent to a push service.
                """)
                .padding(24)
            }
            .navigationTitle("Privacy")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

/// Covers a Pro-only part of the app with a soft blur and an unlock button.
struct ProGate<Content: View>: View {
    @EnvironmentObject var pro: ProStore
    @Environment(\.accent) private var accent
    var reason: String
    @ViewBuilder var content: Content
    @State private var showPaywall = false
    var body: some View {
        if pro.isPro {
            content
        } else {
            content
                .blur(radius: 7)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .overlay {
                    Button { showPaywall = true } label: {
                        Label("Unlock with Pro", systemImage: "lock.fill")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(accent, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
                .sheet(isPresented: $showPaywall) { PaywallView(reason: reason) }
        }
    }
}
