import Combine
import Foundation
import StoreKit

// MARK: - Public API (money agent). What the shell and the screens call
//
// Setup (GameServices, once):
//   store.onCoinsPurchased = { amount, transactionID in progress.grantPurchasedCoins(amount, transactionID: transactionID) }
//       Must save the coins and return true; return false and StoreKit re-sends the transaction next launch.
//       Must be idempotent by transactionID. Coins arrive here also for Ask to Buy approvals and after a crash.
//   store.start()                                   at launch, after the hook above is set
//   await store.refreshEntitlements()               when the scene becomes active (a pass can end while asleep)
//
// State (all @Published, observe them):
//   store.entitlements  .isPass / .hasRemoveAds / .isAdFree / .hasPassPerks   (also store.isPass, store.hasRemoveAds)
//   store.products, store.isLoadingProducts, store.didFailToLoad, store.isPurchasing, store.isTrialAvailable
//
// Screen data (plain values, prices only from StoreKit):
//   store.passOffer  -> PassScreen(yearlyPrice:monthlyPrice:trialPeriod:savePercent:removeAdsPrice:isActive:isBusy:...)
//   store.shopOffer  -> SlurpShopScreen(showsPass:showsRemoveAds:removeAdsPrice:offers: ShopOffer.standard(ids:prices:), isBusy:)
//
// Actions:
//   await store.buy(.passYearly / .passMonthly / .removeAds / .coinsSmall ...)  or  await store.buy(id: "coins.small")
//       -> PurchaseOutcome; show outcome.message as a toast when it is non-nil (nil for cancel: QA E6).
//   await store.restorePurchases() -> RestoreOutcome; show .message (QA E9). (store.restore() -> Bool also works.)
//   await store.loadProducts()   for the "Try again" button when store.didFailToLoad (QA E12).

enum PurchaseOutcome: Equatable {
    case success
    /// Waiting for a parent's approval or a bank check. It arrives later through Transaction.updates.
    case pending
    case cancelled
    case failed
    /// Paid, but StoreKit could not verify it or the coins could not be saved yet. StoreKit sends it again.
    case undelivered

    /// One line for a toast. Nil means say nothing (a cancel is not a failure, QA E6).
    var message: String? {
        switch self {
        case .success: return L("toast.bought")
        case .pending: return L("store.pending")
        case .cancelled: return nil
        case .failed: return L("store.failed")
        case .undelivered: return L("store.late")
        }
    }
}

enum RestoreOutcome: Equatable {
    /// The pass or Remove Ads was found and is active again.
    case restored
    /// Apple answered, but this Apple Account has no pass or Remove Ads.
    case nothingFound
    /// The player closed Apple's sign-in: say nothing.
    case cancelled
    /// Apple did not answer, so nobody knows what this account owns.
    case offline

    var message: String? {
        switch self {
        case .restored: return L("toast.restored")
        case .nothingFound: return L("store.nothing")
        case .offline: return L("store.offline")
        case .cancelled: return nil
        }
    }
}

/// Everything PassScreen needs, from StoreKit.
struct PassOffer: Equatable {
    var yearlyPrice: String?
    var monthlyPrice: String?
    /// "7 days", only if this account may still get the free trial. Nil: show no "free" wording.
    var trialPeriod: String?
    /// "Save 58%" on the yearly plan.
    var savePercent: Int?
    /// Nil when Remove Ads must not be offered (pass or Remove Ads already owned) or is not loaded.
    var removeAdsPrice: String?
    var isActive: Bool
    var isBusy: Bool
    /// The App Store did not answer: show a line and a Try again button that calls loadProducts().
    var didFailToLoad: Bool
}

/// Everything SlurpShopScreen needs, from StoreKit.
struct ShopStoreOffer: Equatable {
    var showsPass: Bool
    var showsRemoveAds: Bool
    var removeAdsPrice: String?
    /// Short ids for ShopOffer.standard(ids:prices:): ["coins.small", "coins.medium", "coins.large"].
    var coinIDs: [String]
    /// Prices in the same order; nil while loading.
    var coinPrices: [String?]
    var isBusy: Bool
    var didFailToLoad: Bool
}

/// StoreKit 2: products, purchases, entitlements and restore. No server needed.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var products: [ProductKind: Product] = [:]
    @Published private(set) var isLoadingProducts = false
    /// The last load failed or returned nothing (offline). The screens show a line and Try again.
    @Published private(set) var didFailToLoad = false
    @Published private(set) var entitlements: StoreEntitlements
    @Published private(set) var isPass: Bool
    @Published private(set) var hasRemoveAds: Bool
    /// True only if Apple says this account may still have the free trial.
    @Published private(set) var isTrialAvailable = false
    @Published private(set) var isPurchasing = false

    /// Pays out coins for a transaction, once. Must return true only when the coins are saved.
    var onCoinsPurchased: ((_ amount: Int, _ transactionID: String) -> Bool)?
    /// Older hook, kept so the starter GameServices still compiles. Used only when onCoinsPurchased is nil.
    var onCoinPurchase: ((ProductKind, String) -> Bool)?

    let catalog: ProductCatalog
    private let analytics: AnalyticsLogging
    private var updatesTask: Task<Void, Never>?
    /// Wakes up when the current subscription period ends and checks the entitlements again (B-026).
    private var expiryTask: Task<Void, Never>?
    private var deliveryLog: CoinDeliveryLog

    private static let passKey = "cached_is_pass"
    private static let removeAdsKey = "cached_remove_ads"
    private static let deliveryKey = "coin_delivery_log"

    init(productPrefix: String, analytics: AnalyticsLogging) {
        catalog = ProductCatalog(prefix: productPrefix)
        self.analytics = analytics
        // The last known answer, so a paying player never sees an ad in the first second. Checked again in start().
        let cached = StoreEntitlements(
            isPass: UserDefaults.standard.bool(forKey: Store.passKey),
            hasRemoveAds: UserDefaults.standard.bool(forKey: Store.removeAdsKey)
        )
        entitlements = cached
        isPass = cached.isPass
        hasRemoveAds = cached.hasRemoveAds
        if let data = UserDefaults.standard.data(forKey: Store.deliveryKey),
           let log = try? JSONDecoder().decode(CoinDeliveryLog.self, from: data) {
            deliveryLog = log
        } else {
            deliveryLog = CoinDeliveryLog()
        }
    }

    var isAdFree: Bool { return entitlements.isAdFree }

    /// Call once at launch, after `onCoinsPurchased` is set.
    func start() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                guard let self = self else { return }
                await self.handle(result)
            }
        }
        // Prices load on their own: without an App Store answer (offline, simulator without a StoreKit file) the
        // entitlement steps can take long, and the shop must not wait for them to show "Try again".
        Task { [weak self] in await self?.loadProducts() }
        Task { [weak self] in
            await self?.finishOpenTransactions()
            await self?.refreshEntitlements()
        }
    }

    func productID(_ kind: ProductKind) -> String {
        return catalog.productID(kind)
    }

    // MARK: Screen data

    func price(_ kind: ProductKind) -> String? {
        return products[kind]?.displayPrice
    }

    var passOffer: PassOffer {
        var save: Int?
        if let yearly = products[.passYearly]?.price, let monthly = products[.passMonthly]?.price {
            save = StoreOfferRules.savePercent(yearly: yearly, monthly: monthly)
        }
        var trialWords: String?
        if let offer = products[.passYearly]?.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
            trialWords = offer.period.plainText
        }
        return PassOffer(
            yearlyPrice: price(.passYearly),
            monthlyPrice: price(.passMonthly),
            trialPeriod: StoreOfferRules.trialText(periodText: trialWords, isEligible: isTrialAvailable),
            savePercent: save,
            removeAdsPrice: StoreOfferRules.offersRemoveAds(entitlements) ? price(.removeAds) : nil,
            isActive: entitlements.isPass,
            isBusy: isPurchasing,
            didFailToLoad: didFailToLoad
        )
    }

    var shopOffer: ShopStoreOffer {
        return ShopStoreOffer(
            showsPass: StoreOfferRules.showsPassCard(entitlements),
            showsRemoveAds: StoreOfferRules.offersRemoveAds(entitlements),
            removeAdsPrice: price(.removeAds),
            coinIDs: ProductKind.coinPacks.map { $0.rawValue },
            coinPrices: ProductKind.coinPacks.map { price($0) },
            isBusy: isPurchasing,
            didFailToLoad: didFailToLoad
        )
    }

    // MARK: Products

    /// Seconds without an answer after which the screens show "Prices could not be loaded" and Try again.
    /// A late answer still fills the prices in (the failure line then goes away by itself).
    static let loadTimeout: UInt64 = 4

    /// Every call starts a fresh request (Try again must work even while an old one hangs); only the newest one
    /// decides the loading and failure flags, but any request that brings prices fills them in.
    private var loadGeneration = 0

    #if DEBUG
    /// `-preview -screen shopoffline`: every load comes back empty, so CI can take a picture of the failure line.
    private var simulatesOffline = false

    func simulateOfflineForScreenshots() {
        simulatesOffline = true
        products = [:]
    }
    #endif

    func loadProducts() async {
        loadGeneration += 1
        let generation = loadGeneration
        isLoadingProducts = true
        didFailToLoad = false
        let ids = catalog.allProductIDs
        // StoreKit may not answer for a long time (no network, no StoreKit configuration): stop showing "…"
        // after the timeout, but keep the request running so the prices still appear if they come.
        let timeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Store.loadTimeout * 1_000_000_000)
            guard !Task.isCancelled, let self = self, generation == self.loadGeneration, self.products.isEmpty else { return }
            self.didFailToLoad = true
        }
        defer { timeout.cancel() }
        var result: [ProductKind: Product] = [:]
        do {
            for product in try await Product.products(for: ids) {
                if let kind = catalog.kind(for: product.id) {
                    result[kind] = product
                }
            }
        } catch {
            result = [:]
        }
        #if DEBUG
        if simulatesOffline { result = [:] }
        #endif
        if !result.isEmpty {
            products = result
            didFailToLoad = false
        } else if generation == loadGeneration {
            didFailToLoad = products.isEmpty
        }
        if generation == loadGeneration { isLoadingProducts = false }
        if !result.isEmpty { await refreshTrial() }
    }

    private func refreshTrial() async {
        guard let subscription = products[.passYearly]?.subscription,
              subscription.introductoryOffer?.paymentMode == .freeTrial else {
            isTrialAvailable = false
            return
        }
        isTrialAvailable = await subscription.isEligibleForIntroOffer
    }

    // MARK: Buying

    /// For screens that hold a product id: the full id or the short one ("coins.small").
    func buy(id: String) async -> PurchaseOutcome {
        guard let kind = catalog.kind(for: id) else { return .failed }
        return await buy(kind)
    }

    #if DEBUG
    private var didHang = false
    #endif

    private var purchasesStarted = 0

    func buy(_ kind: ProductKind) async -> PurchaseOutcome {
        // Remove Ads is not sold to a pass owner (QA E11); the screens hide it, this is the second lock.
        if kind == .removeAds, !StoreOfferRules.offersRemoveAds(entitlements) { return .failed }
        // A second tap while the first purchase runs says nothing (it is not a failed purchase).
        guard !isPurchasing else { return .cancelled }
        guard let product = products[kind] else { return .failed }
        isPurchasing = true
        purchasesStarted += 1
        let purchase = purchasesStarted
        // iOS sometimes never answers. After a minute the shop is free again; a late answer is still paid out.
        let release = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 60_000_000_000)
            guard !Task.isCancelled, let self = self, self.purchasesStarted == purchase else { return }
            self.isPurchasing = false
        }
        defer {
            release.cancel()
            if purchasesStarted == purchase { isPurchasing = false }
        }
        analytics.log(.purchaseStarted(product: kind.rawValue))

        let outcome: PurchaseOutcome
        do {
            #if DEBUG
            if DebugStandIns.isOn("-purchasehangs"), !didHang {
                didHang = true
                try await Task.sleep(nanoseconds: 3_600_000_000_000)
            }
            #endif
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                outcome = await handle(verification) ? .success : .undelivered
            case .pending:
                outcome = .pending
            case .userCancelled:
                outcome = .cancelled
            @unknown default:
                outcome = .failed
            }
        } catch {
            outcome = .failed
        }
        analytics.log(.purchaseFinished(product: kind.rawValue, result: String(describing: outcome)))
        return outcome
    }

    /// For the Restore button. Apple may ask for the password. Returns true if the pass or Remove Ads is active.
    @discardableResult
    func restore() async -> Bool {
        return await restorePurchases() == .restored
    }

    /// The same as restore(), with a message for each case (QA E9).
    func restorePurchases() async -> RestoreOutcome {
        var isCancelled = false
        var isOffline = false
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            isCancelled = true
        } catch {
            // No connection or another fault. Still check what this phone knows.
            isOffline = true
        }
        let gotCoins = await finishOpenTransactions()
        await refreshEntitlements()
        // A coin pack that was paid but not delivered yet has just arrived.
        if gotCoins { return .restored }
        if isAdFree { return .restored }
        if isCancelled { return .cancelled }
        return isOffline ? .offline : .nothingFound
    }

    // MARK: Transactions

    /// Returns true if the purchase was genuine and has been delivered.
    @discardableResult
    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async -> Bool {
        guard case .verified(let transaction) = result else { return false }

        guard let kind = catalog.kind(for: transaction.productID) else {
            // Not one of ours (for example a product removed in a later version). Leave it alone.
            return false
        }

        if let amount = kind.coinAmount {
            let id = String(transaction.id)
            if transaction.revocationDate == nil, !deliveryLog.wasDelivered(id) {
                guard deliverCoins(amount, kind: kind, transactionID: id) else {
                    // Not finished on purpose: StoreKit sends it again at the next launch (QA E8).
                    return false
                }
                deliveryLog.markDelivered(id)
                saveDeliveryLog()
            }
            await transaction.finish()
            return true
        }

        await transaction.finish()
        await refreshEntitlements()
        return true
    }

    private func deliverCoins(_ amount: Int, kind: ProductKind, transactionID: String) -> Bool {
        if let hook = onCoinsPurchased {
            return hook(amount, transactionID)
        }
        return onCoinPurchase?(kind, transactionID) ?? false
    }

    private func saveDeliveryLog() {
        if let data = try? JSONEncoder().encode(deliveryLog) {
            UserDefaults.standard.set(data, forKey: Store.deliveryKey)
        }
    }

    /// Returns true if a paid coin pack was delivered.
    @discardableResult
    private func finishOpenTransactions() async -> Bool {
        var gotCoins = false
        for await result in StoreKit.Transaction.unfinished {
            let isDelivered = await handle(result)
            if isDelivered, case .verified(let transaction) = result, transaction.revocationDate == nil,
               catalog.kind(for: transaction.productID)?.coinAmount != nil {
                gotCoins = true
            }
        }
        return gotCoins
    }

    /// Checks run side by side (the return from Apple's payment sheet and the purchase itself): an older check that
    /// answers late must not take a pass away that a newer one has seen.
    private var checksStarted = 0
    private var newestCheckApplied = 0

    /// Call at launch and whenever the app becomes active: a subscription can end while the app sleeps.
    func refreshEntitlements() async {
        checksStarted += 1
        let check = checksStarted
        var owned: [StoreEntitlements.Owned] = []
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            owned.append(StoreEntitlements.Owned(
                productID: transaction.productID,
                revokedAt: transaction.revocationDate,
                expiresAt: transaction.expirationDate,
                isUpgraded: transaction.isUpgraded
            ))
        }
        guard check > newestCheckApplied else { return }
        newestCheckApplied = check
        apply(StoreEntitlements.resolve(owned, catalog: catalog, now: Date()))
        scheduleExpiryCheck(at: StoreEntitlements.nextExpiry(owned, catalog: catalog, now: Date()))
        // B-025: a trial used in this session (bought, or ended) must take "Try 7 days free" away at once.
        if products[.passYearly] != nil { await refreshTrial() }
    }

    private func scheduleExpiryCheck(at date: Date?) {
        expiryTask?.cancel()
        expiryTask = nil
        guard let date = date else { return }
        // A few seconds after the end, so StoreKit already reports the renewal or the expiry.
        let seconds = min(max(1, date.timeIntervalSinceNow + 5), 40 * 86_400)
        expiryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.refreshEntitlements()
        }
    }

    private func apply(_ new: StoreEntitlements) {
        if entitlements != new {
            analytics.log(.custom(name: "entitlements_changed", params: [
                "pass": String(new.isPass), "remove_ads": String(new.hasRemoveAds)
            ]))
            entitlements = new
        }
        if isPass != new.isPass { isPass = new.isPass }
        if hasRemoveAds != new.hasRemoveAds { hasRemoveAds = new.hasRemoveAds }
        UserDefaults.standard.set(new.isPass, forKey: Store.passKey)
        UserDefaults.standard.set(new.hasRemoveAds, forKey: Store.removeAdsKey)
    }
}

// MARK: Texts for the paywall

extension Product.SubscriptionPeriod {
    private var unitForRules: StoreOfferRules.PeriodUnit {
        switch unit {
        case .day: return .day
        case .week: return .week
        case .month: return .month
        case .year: return .year
        @unknown default: return .month
        }
    }

    /// "7 days", "1 month", "1 year". A week is written in days, which is how the trial is described everywhere.
    var plainText: String {
        return StoreOfferRules.periodText(unit: unitForRules, value: value)
    }

    /// "month" or "year", for "€3.99 per month".
    var perText: String {
        return StoreOfferRules.perText(unit: unitForRules, value: value)
    }
}
