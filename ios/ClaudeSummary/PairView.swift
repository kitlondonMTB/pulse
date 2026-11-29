import SwiftUI
import VisionKit

/// Public links. Fill these in once the Mac helper and privacy policy are online.
enum AppLinks {
    /// Your GitHub repository with the Mac helper, as "owner/name". Leave nil until it's pushed.
    static let repo: String? = "kitlondonMTB/pulse"
    /// Your privacy policy page (also needed in App Store Connect).
    static let privacyPolicy: URL? = URL(string: "https://github.com/kitlondonMTB/pulse/blob/main/docs/privacy.md")

    static var macHelper: URL? { repo.flatMap { URL(string: "https://github.com/\($0)") } }

    /// What you paste into Claude Code on your Mac. Claude runs it, and a QR code pops up.
    static var setupPrompt: String {
        if let repo {
            return """
            Set up the Pulse Mac helper so my iPhone can show Claude Code's status. Run this in the terminal, then tell me when the QR code window is open:

            curl -fsSL https://raw.githubusercontent.com/\(repo)/main/bootstrap.sh | PULSE_REPO=\(repo) zsh
            """
        }
        return """
        Set up the Pulse Mac helper so my iPhone can show Claude Code's status. Find the Pulse folder I downloaded (it contains install.sh), run `zsh install.sh` in it, then tell me when the QR code window is open.
        """
    }
}

/// First-run screen: connect Pulse to Claude Code on your Mac in two steps.
struct PairView: View {
    @EnvironmentObject var store: Store
    @Environment(\.accent) private var accent
    @State private var copied = false
    @State private var scanning = false
    @State private var pasteError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 10) {
                StatusOrb(status: .working, size: 16)
                Text("Connect your Mac")
                    .font(.system(size: 44, weight: .bold, design: .serif))
                    .minimumScaleFactor(0.6)
                Text("Two steps. Claude does the setup for you.")
                    .font(.title3).foregroundStyle(.secondary)
            }
            .parallax()

            // Step 1: give Claude Code the prompt
            VStack(alignment: .leading, spacing: 14) {
                stepTitle(1, "Ask Claude Code to set it up")
                Text("Paste this into Claude Code on your Mac. It installs the helper and opens a QR code.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(AppLinks.setupPrompt)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Paper.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Paper.line))
                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = AppLinks.setupPrompt
                        withAnimation(.snappy) { copied = true }
                        Task { try? await Task.sleep(for: .seconds(2)); withAnimation { copied = false } }
                    } label: {
                        Label(copied ? "Copied" : "Copy prompt", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .contentTransition(.symbolEffect(.replace))
                            .frame(maxWidth: .infinity, minHeight: 46)
                    }
                    .buttonStyle(.borderedProminent)
                    ShareLink(item: AppLinks.setupPrompt) {
                        Label("Send to Mac", systemImage: "laptopcomputer.and.arrow.down")
                            .frame(maxWidth: .infinity, minHeight: 46)
                    }
                    .buttonStyle(.bordered)
                }
                .buttonBorderShape(.capsule)
                Text("If your iPhone and Mac use the same Apple Account, you can just press ⌘V on the Mac. Universal Clipboard brings it across.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .flowIn()

            // Step 2: scan
            VStack(alignment: .leading, spacing: 14) {
                stepTitle(2, "Scan the code")
                Text("When the QR code appears on your Mac, scan it and you're connected.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button { scanning = true } label: {
                    Label("Scan QR code", systemImage: "qrcode.viewfinder")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)

                Button {
                    if let s = UIPasteboard.general.string, let url = URL(string: s.trimmingCharacters(in: .whitespacesAndNewlines)),
                       Pairing.pair(from: url) {
                        store.didPair()
                    } else {
                        pasteError = "There's no pairing link on your clipboard. Copy the link from your Mac, or scan the code."
                    }
                } label: {
                    Text("Paste pairing link instead").font(.subheadline.weight(.medium))
                }
                if let pasteError {
                    Text(pasteError).font(.footnote).foregroundStyle(Theme.permission)
                }
            }
            .flowIn()

            Button {
                store.demoMode = true
                Task { await store.refresh() }
            } label: {
                Text("Look around with demo data first").font(.subheadline.weight(.medium))
            }
            .flowIn()

            Text("Pulse only talks to your own Mac. Nothing is sent anywhere else.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .sheet(isPresented: $scanning) {
            QRScanSheet { code in
                scanning = false
                if let url = URL(string: code), Pairing.pair(from: url) {
                    store.didPair()
                } else {
                    pasteError = "That QR code isn't a Pulse pairing code."
                }
            }
        }
    }

    func stepTitle(_ n: Int, _ title: String) -> some View {
        HStack(spacing: 12) {
            Text("\(n)")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(accent, in: Circle())
                .accessibilityHidden(true)
            Text(title).font(.display(.title3))
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - QR scanner

struct QRScanSheet: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Group {
                if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                    QRScanner(onCode: onCode).ignoresSafeArea()
                } else {
                    ContentUnavailableView("Camera not available", systemImage: "camera.fill",
                        description: Text("Allow camera access in Settings › Pulse, or scan the code with the Camera app instead."))
                }
            }
            .navigationTitle("Scan the code on your Mac")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

struct QRScanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                           qualityLevel: .balanced, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }
    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var done = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for item in items {
                if case .barcode(let b) = item, let s = b.payloadStringValue, s.hasPrefix(Pairing.scheme + "://") {
                    done = true
                    scanner.stopScanning()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    onCode(s)
                    return
                }
            }
        }
    }
}
