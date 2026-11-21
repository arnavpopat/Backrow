import StoreKit
import SwiftUI

/// One subscription option on the paywall.
struct PlanOption: Identifiable, Equatable {
    let id: String          // the product id
    let title: String       // "Yearly"
    let price: String       // "$59.99"
    let period: String      // "per year"
    let detail: String      // "3-day free trial, then $7.99/week"
    let badge: String?      // "Save 86%"
    let hasTrial: Bool
}

/// Sells Backrow Pro with StoreKit 2. In Xcode, the scheme uses Products.storekit, so purchases
/// on the Simulator or a debug build are local and free. If the App Store returns no products at all
/// (for example a TestFlight build before the subscriptions exist), purchases are simulated instead.
@MainActor
final class PurchaseManager: ObservableObject {
    @Published private(set) var isPro: Bool
    @Published private(set) var plans: [PlanOption] = []
    @Published private(set) var isWorking = false
    @Published var errorMessage: String?
    /// True when purchases are simulated because no products loaded. Nothing is charged.
    @Published private(set) var isTestMode = false

    private var products: [String: Product] = [:]
    private var updatesTask: Task<Void, Never>?
    private var userID: UUID?
    private static let cacheKey = "isProCached"
    private static let simulatedKey = "simulatedPurchaseActive"

    init() {
        // Cached so subscribers don't see the paywall flash while we check.
        isPro = UserDefaults.standard.bool(forKey: Self.cacheKey)
    }

    func start(userID: String) async {
        self.userID = UUID(uuidString: userID)
        if updatesTask == nil {
            updatesTask = Task { [weak self] in
                for await result in Transaction.updates {
                    if case .verified(let transaction) = result {
                        await transaction.finish()
                    }
                    await self?.refreshEntitlement()
                }
            }
        }

        do {
            let loaded = try await Product.products(for: AppConfig.productIDs)
            products = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0) })
        } catch {
            products = [:]
        }
        isTestMode = products.isEmpty
        if isTestMode {
            plans = Self.simulatedPlans
        } else {
            plans = await buildPlans()
        }
        await refreshEntitlement()
    }

    func buy(_ plan: PlanOption) async {
        isWorking = true
        defer { isWorking = false }

        if isTestMode {
            try? await Task.sleep(nanoseconds: 700_000_000)
            UserDefaults.standard.set(true, forKey: Self.simulatedKey)
            setPro(true)
            return
        }
        guard let product = products[plan.id] else {
            errorMessage = "That plan isn't available right now. Try again in a minute."
            return
        }
        do {
            var options: Set<Product.PurchaseOption> = []
            if let userID { options.insert(.appAccountToken(userID)) }
            let result = try await product.purchase(options: options)
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    setPro(true)
                case .unverified:
                    errorMessage = "The App Store couldn't verify that purchase. Try Restore purchases."
                }
            case .pending:
                errorMessage = "The purchase is waiting for approval. Pro turns on as soon as it's approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = "The purchase didn't go through. \(error.localizedDescription)"
        }
    }

    func restore() async {
        isWorking = true
        defer { isWorking = false }
        if isTestMode {
            setPro(UserDefaults.standard.bool(forKey: Self.simulatedKey))
        } else {
            do {
                try await AppStore.sync()
            } catch {
                errorMessage = "Restore failed. \(error.localizedDescription)"
                return
            }
            await refreshEntitlement()
        }
        if !isPro {
            errorMessage = "We couldn't find an active subscription for this Apple ID."
        }
    }

    /// Simulated purchases only: forget the fake purchase so the free limit applies again.
    func resetTestPurchase() {
        guard isTestMode else { return }
        UserDefaults.standard.set(false, forKey: Self.simulatedKey)
        setPro(false)
    }

    func refreshEntitlement() async {
        if isTestMode {
            setPro(UserDefaults.standard.bool(forKey: Self.simulatedKey))
            return
        }
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               AppConfig.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                active = true
            }
        }
        setPro(active)
    }

    private func setPro(_ value: Bool) {
        isPro = value
        UserDefaults.standard.set(value, forKey: Self.cacheKey)
    }

    private func buildPlans() async -> [PlanOption] {
        var out: [PlanOption] = []
        let weekly = products[AppConfig.weeklyProductID]
        let yearly = products[AppConfig.yearlyProductID]

        if let yearly {
            var badge: String? = nil
            if let weekly, weekly.price > 0 {
                let yearOfWeeks = NSDecimalNumber(decimal: weekly.price * 52).doubleValue
                let yearlyPrice = NSDecimalNumber(decimal: yearly.price).doubleValue
                let saving = Int(((1 - yearlyPrice / yearOfWeeks) * 100).rounded())
                if saving > 0 { badge = "Save \(saving)%" }
            }
            let trial = await trialText(for: yearly)
            out.append(PlanOption(id: yearly.id, title: "Yearly", price: yearly.displayPrice, period: "per year",
                                  detail: trial.map { "\($0), then \(yearly.displayPrice)/year" } ?? "Billed yearly, cancel anytime",
                                  badge: badge, hasTrial: trial != nil))
        }
        if let weekly {
            let trial = await trialText(for: weekly)
            out.append(PlanOption(id: weekly.id, title: "Weekly", price: weekly.displayPrice, period: "per week",
                                  detail: trial.map { "\($0), then \(weekly.displayPrice)/week" } ?? "Billed weekly, cancel anytime",
                                  badge: nil, hasTrial: trial != nil))
        }
        return out
    }

    /// "3-day free trial" when this Apple ID can still get the product's free trial.
    private func trialText(for product: Product) async -> String? {
        guard let subscription = product.subscription,
              let offer = subscription.introductoryOffer,
              offer.paymentMode == .freeTrial,
              await subscription.isEligibleForIntroOffer else { return nil }
        let period = offer.period
        let count = period.value * offer.periodCount
        switch period.unit {
        case .day: return "\(count)-day free trial"
        case .week: return "\(count)-week free trial"
        case .month: return "\(count)-month free trial"
        case .year: return "\(count)-year free trial"
        @unknown default: return "Free trial"
        }
    }

    private static let simulatedPlans: [PlanOption] = [
        PlanOption(id: AppConfig.yearlyProductID, title: "Yearly", price: "$59.99", period: "per year",
                   detail: "Billed yearly, cancel anytime", badge: "Save 86%", hasTrial: false),
        PlanOption(id: AppConfig.weeklyProductID, title: "Weekly", price: "$7.99", period: "per week",
                   detail: "3-day free trial, then $7.99/week", badge: nil, hasTrial: true),
    ]
}
