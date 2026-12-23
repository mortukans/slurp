import XCTest

/// Products, entitlements and paywall data (handoff/02_DESIGN/MONETIZATION.md "Prices", QA group "Purchases").
/// StoreKit itself is not run here; Store.swift feeds these pure rules.
final class MoneyStoreTests: XCTestCase {
    private let catalog = ProductCatalog(prefix: "lv.slurp")
    private let now = Date(timeIntervalSince1970: 2_000_000_000)

    // MARK: Ids and amounts

    func testProductIdsMatchAppStoreConnect() {
        XCTAssertEqual(Set(catalog.allProductIDs), [
            "lv.slurp.pass.yearly", "lv.slurp.pass.monthly", "lv.slurp.removeads.forever",
            "lv.slurp.coins.small", "lv.slurp.coins.medium", "lv.slurp.coins.large"
        ])
        XCTAssertEqual(catalog.kind(for: "lv.slurp.pass.yearly"), .passYearly)
        XCTAssertEqual(catalog.kind(for: "coins.small"), .coinsSmall, "short ids from ShopOffer work too")
        XCTAssertNil(catalog.kind(for: "com.other.coins.small"))
        XCTAssertNil(catalog.kind(for: "lv.slurp.coins.huge"))
    }

    func testCoinPacksGiveTheAdvertisedCoins() {
        XCTAssertEqual(ProductKind.coinPacks.map { $0.coinAmount }, [500, 1_500, 4_000])
        XCTAssertTrue(ProductKind.coinPacks.allSatisfy { $0.isCoinPack && !$0.isPass })
        XCTAssertNil(ProductKind.removeAds.coinAmount)
        XCTAssertTrue(ProductKind.passYearly.isPass && ProductKind.passMonthly.isPass)
        XCTAssertFalse(ProductKind.removeAds.isPass)
    }

    // MARK: Entitlements

    func testActivePassGivesAdFreeAndPerks() {
        let owned = [StoreEntitlements.Owned(productID: "lv.slurp.pass.yearly", expiresAt: now.addingTimeInterval(86_400))]
        let result = StoreEntitlements.resolve(owned, catalog: catalog, now: now)
        XCTAssertTrue(result.isPass)
        XCTAssertTrue(result.isAdFree)
        XCTAssertTrue(result.hasPassPerks)
        XCTAssertFalse(result.hasRemoveAds)
    }

    // QA E4: an ended subscription brings ads back.
    func testExpiredRevokedOrUpgradedPassDoesNotCount() {
        let items = [
            StoreEntitlements.Owned(productID: "lv.slurp.pass.monthly", expiresAt: now.addingTimeInterval(-1)),
            StoreEntitlements.Owned(productID: "lv.slurp.pass.yearly", revokedAt: now, expiresAt: now.addingTimeInterval(9_999)),
            StoreEntitlements.Owned(productID: "lv.slurp.pass.monthly", expiresAt: now.addingTimeInterval(9_999), isUpgraded: true)
        ]
        let result = StoreEntitlements.resolve(items, catalog: catalog, now: now)
        XCTAssertEqual(result, StoreEntitlements())
        XCTAssertFalse(result.isAdFree)
    }

    // B-026: the store checks again when the pass runs out, not only on the next foreground.
    func testNextExpiryIsTheFirstCountedEnd() {
        let items = [
            StoreEntitlements.Owned(productID: "lv.slurp.pass.monthly", expiresAt: now.addingTimeInterval(-1)),
            StoreEntitlements.Owned(productID: "lv.slurp.pass.yearly", revokedAt: now, expiresAt: now.addingTimeInterval(50)),
            StoreEntitlements.Owned(productID: "com.someone.pass.yearly", expiresAt: now.addingTimeInterval(60)),
            StoreEntitlements.Owned(productID: "lv.slurp.pass.monthly", expiresAt: now.addingTimeInterval(3_600)),
            StoreEntitlements.Owned(productID: "lv.slurp.pass.yearly", expiresAt: now.addingTimeInterval(86_400)),
            StoreEntitlements.Owned(productID: "lv.slurp.removeads.forever")
        ]
        XCTAssertEqual(StoreEntitlements.nextExpiry(items, catalog: catalog, now: now), now.addingTimeInterval(3_600))
        XCTAssertNil(StoreEntitlements.nextExpiry([StoreEntitlements.Owned(productID: "lv.slurp.removeads.forever")],
                                                  catalog: catalog, now: now), "Remove Ads never runs out")
    }

    // QA E5: Remove Ads: no forced ads, but no free hints or daily coins.
    func testRemoveAdsIsAdFreeWithoutPassPerks() {
        let owned = [StoreEntitlements.Owned(productID: "lv.slurp.removeads.forever")]
        let result = StoreEntitlements.resolve(owned, catalog: catalog, now: now)
        XCTAssertTrue(result.hasRemoveAds)
        XCTAssertTrue(result.isAdFree)
        XCTAssertFalse(result.isPass)
        XCTAssertFalse(result.hasPassPerks)
    }

    func testCoinPacksAndForeignProductsAreNoEntitlement() {
        let owned = [
            StoreEntitlements.Owned(productID: "lv.slurp.coins.large"),
            StoreEntitlements.Owned(productID: "com.someone.pass.yearly", expiresAt: now.addingTimeInterval(9_999))
        ]
        XCTAssertEqual(StoreEntitlements.resolve(owned, catalog: catalog, now: now), StoreEntitlements())
    }

    // MARK: Coin delivery (QA E7, E8)

    func testEachCoinTransactionIsDeliveredOnce() {
        var log = CoinDeliveryLog()
        XCTAssertFalse(log.wasDelivered("42"))
        log.markDelivered("42")
        log.markDelivered("42")
        XCTAssertTrue(log.wasDelivered("42"))
        XCTAssertEqual(log.deliveredIDs, ["42"])
    }

    func testDeliveryLogSurvivesSavingAndStaysSmall() throws {
        var log = CoinDeliveryLog()
        log.capacity = 3
        for id in 1...5 { log.markDelivered(String(id)) }
        XCTAssertEqual(log.deliveredIDs, ["3", "4", "5"])
        let copy = try JSONDecoder().decode(CoinDeliveryLog.self, from: JSONEncoder().encode(log))
        XCTAssertEqual(copy, log)
        XCTAssertTrue(copy.wasDelivered("5"))
    }

    // MARK: Paywall and shop

    func testYearlySavingFromStoreKitPrices() {
        XCTAssertEqual(StoreOfferRules.savePercent(yearly: Decimal(string: "19.99")!, monthly: Decimal(string: "3.99")!), 58)
        XCTAssertNil(StoreOfferRules.savePercent(yearly: 60, monthly: 5), "no saving, no badge")
        XCTAssertNil(StoreOfferRules.savePercent(yearly: 0, monthly: 3))
        XCTAssertNil(StoreOfferRules.savePercent(yearly: 10, monthly: 0))
    }

    // QA E11: with the pass, Remove Ads is not offered and the pass card goes away.
    func testWhichMoneyCardsAreShown() {
        let none = StoreEntitlements()
        let pass = StoreEntitlements(isPass: true, hasRemoveAds: false)
        let forever = StoreEntitlements(isPass: false, hasRemoveAds: true)
        XCTAssertTrue(StoreOfferRules.showsPassCard(none))
        XCTAssertTrue(StoreOfferRules.offersRemoveAds(none))
        XCTAssertFalse(StoreOfferRules.showsPassCard(pass))
        XCTAssertFalse(StoreOfferRules.offersRemoveAds(pass))
        XCTAssertTrue(StoreOfferRules.showsPassCard(forever), "Remove Ads owners can still take the pass for its perks")
        XCTAssertFalse(StoreOfferRules.offersRemoveAds(forever))
    }

    // QA E3: no trial wording for an account that already had the trial.
    func testTrialTextOnlyWhenEligible() {
        XCTAssertEqual(StoreOfferRules.trialText(periodText: "7 days", isEligible: true), "7 days")
        XCTAssertNil(StoreOfferRules.trialText(periodText: "7 days", isEligible: false))
        XCTAssertNil(StoreOfferRules.trialText(periodText: nil, isEligible: true))
    }

    func testPeriodWords() {
        XCTAssertEqual(StoreOfferRules.periodText(unit: .week, value: 1), "7 days")
        XCTAssertEqual(StoreOfferRules.periodText(unit: .month, value: 1), "1 month")
        XCTAssertEqual(StoreOfferRules.periodText(unit: .year, value: 1), "1 year")
        XCTAssertEqual(StoreOfferRules.perText(unit: .year, value: 1), "year")
        XCTAssertEqual(StoreOfferRules.perText(unit: .month, value: 3), "3 months")
    }

    // MARK: Files that ship

    /// Products.storekit (local testing) has exactly the App Store Connect ids, prices and the yearly 1-week trial.
    func testStoreKitFileMatchesTheProducts() throws {
        let url = appFolder().appendingPathComponent("Products.storekit")
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        var items: [[String: Any]] = (root["products"] as? [[String: Any]]) ?? []
        let groups = (root["subscriptionGroups"] as? [[String: Any]]) ?? []
        XCTAssertEqual(groups.count, 1, "one group: No-Ads Pass")
        for group in groups {
            items += (group["subscriptions"] as? [[String: Any]]) ?? []
        }
        var prices: [String: String] = [:]
        for item in items {
            if let id = item["productID"] as? String { prices[id] = item["displayPrice"] as? String }
        }
        XCTAssertEqual(prices, [
            "lv.slurp.pass.yearly": "19.99",
            "lv.slurp.pass.monthly": "3.99",
            "lv.slurp.removeads.forever": "7.99",
            "lv.slurp.coins.small": "1.99",
            "lv.slurp.coins.medium": "4.99",
            "lv.slurp.coins.large": "9.99"
        ])
        let yearly = try XCTUnwrap(items.first { $0["productID"] as? String == "lv.slurp.pass.yearly" })
        let offer = try XCTUnwrap(yearly["introductoryOffer"] as? [String: Any])
        XCTAssertEqual(offer["paymentMode"] as? String, "free")
        XCTAssertEqual(offer["subscriptionPeriod"] as? String, "P1W")
        XCTAssertEqual(yearly["recurringSubscriptionPeriod"] as? String, "P1Y")
        let monthly = try XCTUnwrap(items.first { $0["productID"] as? String == "lv.slurp.pass.monthly" })
        XCTAssertNil(monthly["introductoryOffer"] as? [String: Any], "monthly has no trial")
        XCTAssertEqual(monthly["recurringSubscriptionPeriod"] as? String, "P1M")
        let types = Dictionary(uniqueKeysWithValues: items.compactMap { item -> (String, String)? in
            guard let id = item["productID"] as? String, let type = item["type"] as? String else { return nil }
            return (id, type)
        })
        XCTAssertEqual(types["lv.slurp.removeads.forever"], "NonConsumable")
        for kind in ProductKind.coinPacks {
            XCTAssertEqual(types[catalog.productID(kind)], "Consumable")
        }
    }

    /// Config.plist: the product prefix, the real unit ids (Release only) and test ads forced on for TestFlight.
    func testConfigPlistForTestFlight() throws {
        let url = appFolder().appendingPathComponent("Resources/Config.plist")
        let object = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), options: [], format: nil)
        let config = try XCTUnwrap(object as? [String: Any])
        XCTAssertEqual(config["ProductPrefix"] as? String, "lv.slurp")
        XCTAssertEqual(config["ForceTestAds"] as? Bool, true, "TestFlight must show Google test ads")
        for key in ["AdMobBannerUnitID", "AdMobInterstitialUnitID", "AdMobRewardedUnitID", "AdMobAppOpenUnitID"] {
            let id = try XCTUnwrap(config[key] as? String, key)
            XCTAssertTrue(id.hasPrefix("ca-app-pub-8093231342012061/"), key)
        }
    }

    private func appFolder() -> URL {
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }
}
