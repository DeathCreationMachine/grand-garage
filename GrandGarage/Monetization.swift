import Foundation
import StoreKit

enum ProductIDs {
    static let proMonthly = "com.abdulrahman.grandgarage.pro.monthly"
    static let proYearly = "com.abdulrahman.grandgarage.pro.yearly"
    static let all = [proMonthly, proYearly]
}

/// Central entitlement gate. UI hiding is never the only protection:
/// every Pro action checks `can(_:)` before it runs.
enum ProFeature {
    case unlimitedVehicles, advancedReports, export, ocr, cloudSync, sharing, gpsTrips
}

@MainActor
final class Monetization: ObservableObject {
    @Published var products: [String: Product] = [:]
    @Published var isPro = false
    @Published var message = ""
    @Published var busy = false
    private var updatesTask: Task<Void, Never>?
    weak var store: Store?

    init() {
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let t) = update { await self?.handle(t) }
            }
        }
        Task { await load() }
    }

    func can(_ feature: ProFeature) -> Bool { isPro }

    func load() async {
        let loaded = (try? await Product.products(for: ProductIDs.all)) ?? []
        products = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result {
                if ProductIDs.all.contains(t.productID), t.revocationDate == nil {
                    active = true
                }
                await handle(t, finish: false)
            }
        }
        isPro = active
    }

    private func handle(_ t: Transaction, finish: Bool = true) async {
        if ProductIDs.all.contains(t.productID), t.revocationDate == nil {
            isPro = true
            await store?.reportEntitlement(productId: t.productID,
                                           transactionId: String(t.id))
        }
        if finish { await t.finish() }
    }

    func purchase(_ productId: String) async {
        guard let product = products[productId] else {
            message = store?.t("This product is not available yet in the App Store.") ?? ""
            return
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let t) = result {
                    await handle(t)
                    message = store?.t("Thank you — Pro is active.") ?? ""
                } else {
                    message = store?.t("Purchase failed. You were not charged.") ?? ""
                }
            case .userCancelled:
                break
            case .pending:
                message = store?.t("Purchase failed. You were not charged.") ?? ""
            @unknown default:
                break
            }
        } catch {
            message = store?.t("Purchase failed. You were not charged.") ?? ""
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refreshEntitlements()
        message = store?.t("Purchases restored.") ?? ""
    }

    /// Localized price straight from StoreKit — never hardcoded,
    /// never a USD amount shown to a non-USD storefront.
    func price(_ productId: String) -> String? {
        products[productId]?.displayPrice
    }
}
