import Foundation
import StoreKit

/// Pulse Pro: a one-time, non-consumable unlock bought through the App Store.
enum ProProduct {
    static let id = "pulse.pro.unlock"

    /// Checks the App Store receipt on device. Works in the app and the widgets.
    static func isEntitled() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == id, t.revocationDate == nil { return true }
        }
        return false
    }
}

@MainActor
final class ProStore: ObservableObject {
    @Published private(set) var isPro = false
    @Published private(set) var product: Product?
    @Published private(set) var loadFailed = false
    @Published var purchasing = false
    @Published var message: String?
    private var updates: Task<Void, Never>?

    init() {
        // Remember the last known state so locked screens don't flash on launch.
        isPro = SharedStore.defaults.bool(forKey: "isProCached")
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlement()
            }
        }
        Task { await load() }
    }

    deinit { updates?.cancel() }

    func load() async {
        loadFailed = false
        do {
            product = try await Product.products(for: [ProProduct.id]).first
            if product == nil { loadFailed = true }
        } catch {
            loadFailed = true
        }
        await refreshEntitlement()
    }

    func refreshEntitlement() async {
        let pro = await ProProduct.isEntitled()
        isPro = pro
        SharedStore.defaults.set(pro, forKey: "isProCached")
    }

    func buy() async {
        guard let product else { return }
        purchasing = true
        defer { purchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let t) = result {
                    await t.finish()
                    await refreshEntitlement()
                } else {
                    message = "The App Store couldn't verify that purchase. Try Restore Purchases."
                }
            case .pending:
                message = "Your purchase is waiting for approval. Pro unlocks as soon as it's approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "Couldn't complete the purchase. Check your connection and try again."
        }
    }

    func restore() async {
        purchasing = true
        defer { purchasing = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            message = isPro ? "Pulse Pro restored." : "No Pulse Pro purchase found for this Apple Account."
        } catch {
            message = "Couldn't reach the App Store. Try again in a moment."
        }
    }
}
