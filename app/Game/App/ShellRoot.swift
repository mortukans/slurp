import StoreKit
import SwiftUI

/// Where the app is.
enum ShellRoute: Equatable {
    case splash
    case map
    /// Shop, Bowls, Kitchen or Settings with the tab bar.
    case tab(SlurpTab)
    case play(ShellPlayRequest)
    /// The No-Ads Pass page; Close goes back to `ShellRoot.passReturn`.
    case pass
}

/// Pop-ups over the map and the tab pages.
enum ShellSheet: Equatable {
    case daily, midnight, gift, howto, ad
    case skinTry(SkinTryScreen.Skin, missing: Int)
}

/// The Slurp! app flow: splash > (first run) tutorial levels 1-3 > map with the tab bar > play > win / fail / pause.
/// Replaces GameKitLite's example AppShell screens with the game's own; the order of the service calls is the kit's.
struct ShellRoot: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @ObservedObject private var services: GameServices
    @ObservedObject private var store: Store
    @ObservedObject private var director: AdDirector
    @ObservedObject private var consent: ConsentManager
    @StateObject private var progress: ShellProgress

    @State private var route: ShellRoute
    @State private var sheet: ShellSheet?
    @State private var passReturn: ShellRoute = .map
    @State private var bowlsTab: BowlsTab
    @State private var note: String?
    /// A rewarded button was tapped: until its ad is over nothing else may be tapped.
    @State private var isWatchingAd = false

    private let isPreview: Bool

    init(services: GameServices, isPreview: Bool, launch: ShellLaunch) {
        _services = ObservedObject(wrappedValue: services)
        _store = ObservedObject(wrappedValue: services.store)
        _director = ObservedObject(wrappedValue: services.director)
        _consent = ObservedObject(wrappedValue: services.consent)
        // The autoclosure runs once for the life of the view, so the start helpers and the screenshot seed are given once.
        _progress = StateObject(wrappedValue: ShellLaunch.makeProgress(services: services, launch: launch))
        _route = State(initialValue: launch.route)
        _sheet = State(initialValue: launch.sheet)
        _bowlsTab = State(initialValue: launch.bowlsTab)
        if launch.route == .pass { _passReturn = State(initialValue: .tab(.shop)) }
        #if DEBUG
        if isPreview, launch.pricesOffline { services.store.simulateOfflineForScreenshots() }
        #endif
        self.isPreview = isPreview
    }

    var body: some View {
        // Split in two (C01): Xcode 26.6 on CI could not type-check the whole chain in reasonable time.
        content
            .environment(\.theme, services.theme)
            .environment(\.slurpFeedback, feedback)
            .environmentObject(services)
            .environmentObject(services.economy)
            .environmentObject(services.store)
            .environmentObject(services.director)
            .environmentObject(services.consent)
            .environmentObject(services.save)
            .task { await services.start() }
            .task {
                // Day rollover while the app stays open (ProgressModel.refreshDay, once a minute).
                while !Task.isCancelled {
                    refreshDay()
                    try? await Task.sleep(nanoseconds: 60_000_000_000)
                }
            }
            .onChange(of: scenePhase) { _, phase in
                services.scenePhaseChanged(to: phase)
                if phase == .active { refreshDay() }
            }
    }

    private var content: some View {
        ZStack {
            SlurpPalette.night.ignoresSafeArea()
            screen
                .disabled(isWatchingAd)
                // VoiceOver must not walk through the page under an open pop-up.
                .accessibilityHidden(sheet != nil)
            if let sheet = sheet {
                sheetView(sheet)
                    .disabled(isWatchingAd)
                    .transition(.opacity)
            }
            if isPreview, director.isShowingAd {
                // The mock ad of `-preview` runs: show the prototype's stand-in (21_ad). Real ads are AdMob's own.
                AdPlaceholderScreen(kind: "", onClose: {})
            }
        }
        .toast($note)
        .dynamicTypeSize(...SlurpTypeCap.page)
        .onChange(of: sheet) { _, new in
            if new != nil { Sound.play(.popup) }
        }
        .onChange(of: route, initial: true) { _, new in
            director.holdsAppOpen = Self.holdsAppOpen(new)
        }
        .onChange(of: progress.notice) { _, text in
            guard let text = text else { return }
            note = text
            progress.notice = nil
        }
    }

    /// No app open ad on the pass page and on the start screen (C01-40).
    private static func holdsAppOpen(_ route: ShellRoute) -> Bool {
        switch route {
        case .pass, .splash: return true
        default: return false
        }
    }

    /// Every kit button: the button sound and a light haptic.
    private var feedback: SlurpFeedback {
        SlurpFeedback { Sound.play(.button) }
    }

    // MARK: Screens

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .splash:
            SlurpSplashView(hat: progress.hatOrNil, onStart: leaveSplash)
        case .map:
            MapScreen(
                state: progress.mapState,
                onPlay: { level in route = .play(ShellPlayRequest(mode: .journey(level: level))) },
                onDaily: { sheet = .daily },
                onMidnight: { sheet = .midnight },
                onGift: { sheet = .gift },
                onNoAds: { openPass(from: .map, place: "map") },
                onShop: { route = .tab(.shop) },
                onStars: { route = .tab(.kitchen) },
                onTab: select
            )
            .onAppear(perform: refreshDay)
        case .tab(let tab):
            tabPage(tab)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    TabBar(selected: tab, onSelect: select)
                }
        case .play(let request):
            ShellPlayView(request: request, progress: progress, isPreview: isPreview, onExit: leavePlay)
                .id(request.id)
        case .pass:
            passPage
        }
    }

    private func select(_ tab: SlurpTab) {
        sheet = nil
        route = tab == .map ? .map : .tab(tab)
    }

    private func leavePlay(_ exit: ShellPlayExit) {
        switch exit {
        case .map:
            route = .map
        case .daily:
            route = .map
            sheet = .daily
        case .shop:
            route = .tab(.shop)
        case .play(let request):
            route = .play(request)
        }
    }

    /// Tutorial on the first run; a board the player left in the middle (killed app) comes back; else the map.
    private func leaveSplash() {
        let model = progress.model
        if let step = model.tutorialStep {
            route = .play(ShellPlayRequest(mode: .tutorial(step: step)))
        } else if let board = model.openBoard, let state = board.state, board.mode == .journey, board.level > 0 {
            route = .play(ShellPlayRequest(mode: .journey(level: board.level), resume: state))
        } else if let board = model.openBoard, let state = board.state, board.mode == .daily,
                  board.dayKey == model.daily.dayKey, !model.isDailyDone {
            route = .play(ShellPlayRequest(mode: .daily, resume: state))
        } else if let board = model.openBoard, board.mode == .midnight, model.midnightRun != nil {
            // The run goes on where it was; between two bowls there is no state and the next bowl opens.
            route = .play(ShellPlayRequest(mode: .midnight, resume: board.state))
        } else {
            route = .map
        }
    }

    /// Launch, foreground, the map, and once a minute: a new day, and the pass holder's 50 coins.
    private func refreshDay() {
        let paid = progress.refreshDay()
        if paid > 0 { note = L("toast.coins", ["n": paid]) }
    }

    // MARK: Tab pages

    @ViewBuilder
    private func tabPage(_ tab: SlurpTab) -> some View {
        switch tab {
        case .shop:
            shopPage
        case .album:
            BowlsScreen(
                tab: $bowlsTab,
                coins: progress.coins,
                world: progress.world,
                paintings: progress.paintings,
                rims: progress.rims,
                hats: progress.hats,
                onRim: { item in answer(progress.model.equip(.rim, id: item.id), skin: .rim(id: item.id, name: item.name)) },
                onHat: { item in answer(progress.model.equip(.hat, id: item.id), skin: .hat(id: item.id)) },
                onPass: { openPass(from: .tab(.album), place: "bowls") },
                onCoins: { route = .tab(.shop) }
            )
        case .kitchen:
            KitchenScreen(
                starsToSpend: progress.kitchenStarsToSpend,
                placedCount: progress.kitchenPlaced,
                world: progress.world,
                hat: progress.hatOrNil,
                onPutUp: putUpKitchenThing
            )
        case .settings:
            SlurpSettingsScreen(
                values: Binding(get: { progress.settingsValues }, set: { progress.apply($0) }),
                coins: progress.coins,
                world: progress.world,
                version: ShellRoot.version,
                showsAdChoices: consent.needsPrivacyRow,
                onHowToPlay: { sheet = .howto },
                onRestore: restore,
                onAdChoices: { Task { await consent.showPrivacyOptions() } },
                onPrivacy: { open(services.appConfig.privacyURL) },
                onTerms: { open(services.appConfig.termsURL) },
                onContact: contact,
                onCoins: { route = .tab(.shop) }
            )
        case .map:
            EmptyView()
        }
    }

    private var shopPage: some View {
        let offer = store.shopOffer
        return SlurpShopScreen(
            coins: progress.coins,
            world: progress.world,
            showsPass: offer.showsPass,
            showsRemoveAds: offer.showsRemoveAds,
            removeAdsPrice: offer.removeAdsPrice,
            offers: ShopOffer.standard(ids: offer.coinIDs, prices: offer.coinPrices),
            helpers: ShellProgress.Helper.allCases.map {
                ShopHelperOffer(helper: $0.screenKind, owned: progress.owned($0), price: progress.price($0))
            },
            freeCoins: progress.numbers.freeCoinsForAd,
            canWatchAd: director.offersRewarded,
            isBusy: offer.isBusy,
            onPass: { openPass(from: .tab(.shop), place: "shop") },
            onBuyRemoveAds: { buy { await store.buy(.removeAds) } },
            onBuyCoins: { item in buy { await store.buy(id: item.id) } },
            onFreeCoins: { Task { await freeCoins() } },
            onBuyHelper: { kind in
                if progress.model.buyHelper(ShellProgress.Helper(kind)) {
                    Sound.play(.unlock)
                    note = L("toast.bought")
                } else {
                    note = L("shop.poor")
                }
            },
            onRestore: restore
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if offer.didFailToLoad { pricesFailedCard }
        }
    }

    /// Offline or no products: one line and Try again (under the page, so it covers no button).
    private var pricesFailedCard: some View {
        HStack(spacing: 12) {
            Text(L("shop.prices.failed"))
                .font(SlurpFont.heavy(15))
                .foregroundStyle(SlurpPalette.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            GlossyButton(L("fail.retry"), color: .green, wide: false) {
                Task { await store.loadProducts() }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(SlurpPalette.cream))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func putUpKitchenThing() {
        if let coins = progress.model.placeKitchenItem() {
            Sound.play(.unlock)
            note = L("toast.coins", ["n": coins])
        } else if progress.kitchenStarsMissing > 0 {
            note = L(progress.kitchenStarsMissing == 1 ? "kitchen.need.one" : "kitchen.need", ["n": progress.kitchenStarsMissing])
        }
    }

    private func answer(_ answer: ProgressEquipResult, skin: SkinTryScreen.Skin) {
        switch answer {
        case .equipped, .locked, .unknown:
            break
        case .bought:
            Sound.play(.unlock)
        case .needsCoins(let missing):
            sheet = .skinTry(skin, missing: missing)
        case .needsPass:
            openPass(from: .tab(.album), place: "bowls")
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    private func open(_ url: URL?) {
        if let url = url { openURL(url) }
    }

    private func contact() {
        let email = services.appConfig.supportEmail
        guard !email.isEmpty, let url = URL(string: "mailto:\(email)") else { return }
        openURL(url)
    }

    // MARK: Pass and purchases

    private var passPage: some View {
        let offer = store.passOffer
        return PassScreen(
            yearlyPrice: offer.yearlyPrice,
            monthlyPrice: offer.monthlyPrice,
            trialPeriod: offer.trialPeriod,
            savePercent: offer.savePercent,
            removeAdsPrice: offer.removeAdsPrice,
            isActive: offer.isActive,
            isBusy: offer.isBusy,
            onSubscribe: { plan in
                buy(closesPass: true) { await store.buy(plan == .yearly ? .passYearly : .passMonthly) }
            },
            onRemoveAds: { buy(closesPass: true) { await store.buy(.removeAds) } },
            onRestore: restore,
            onTerms: { open(services.appConfig.termsURL) },
            onPrivacy: { open(services.appConfig.privacyURL) },
            onClose: { route = passReturn }
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if offer.didFailToLoad { pricesFailedCard }
        }
    }

    private func openPass(from origin: ShellRoute, place: String) {
        services.analytics.log(.paywallShown(from: place))
        sheet = nil
        passReturn = origin
        route = .pass
    }

    /// Runs a purchase and says how it went (PurchaseOutcome.message; nothing when cancelled).
    private func buy(closesPass: Bool = false, _ purchase: @escaping () async -> PurchaseOutcome) {
        Task {
            let outcome = await purchase()
            if outcome == .success { Sound.play(.unlock) }
            if let message = outcome.message { note = message }
            if outcome == .success, closesPass, route == .pass { route = passReturn }
        }
    }

    private func restore() {
        Task {
            let outcome = await store.restorePurchases()
            note = outcome.message
        }
    }

    // MARK: Rewarded

    /// True when the reward is due. A second tap while an ad is on its way does nothing.
    private func watch(_ placement: RewardedPlacement) async -> Bool {
        guard !isWatchingAd else { return false }
        isWatchingAd = true
        defer { isWatchingAd = false }
        let outcome = await services.watchRewarded(placement)
        if outcome == .earned { return true }
        note = outcome.message
        return false
    }

    private func freeCoins() async {
        guard await watch(.shopFreeCoins) else { return }
        let coins = progress.model.grantFreeCoinsForAd()
        Sound.play(.coin)
        note = L("toast.coins", ["n": coins])
    }

    private func takeGift(times: Int) {
        if let text = progress.takeGift(twice: times == 2) {
            Sound.play(.unlock)
            note = text
        }
        sheet = nil
    }

    private func takeGiftTwice() async {
        guard await watch(.dailyGiftDouble) else { return }
        takeGift(times: 2)
    }

    private func tryOn(_ skin: SkinTryScreen.Skin) async {
        guard await watch(.skinTryOut) else { return }
        sheet = nil
        // ProgressModel wears it on the next journey level (beginPlay takes the pending trial).
        switch skin {
        case .rim(let id, _): progress.model.startSkinTrial(.rim, id: id)
        case .hat(let id): progress.model.startSkinTrial(.hat, id: id)
        }
        note = L("toast.trial")
        route = .play(ShellPlayRequest(mode: .journey(level: progress.playLevel)))
    }
    // MARK: Pop-ups

    @ViewBuilder
    private func sheetView(_ sheet: ShellSheet) -> some View {
        switch sheet {
        case .daily:
            DailyBowlScreen(
                week: progress.dailyWeek,
                streak: progress.model.dailyStreak,
                bestStreak: progress.model.bestDailyStreak,
                isDoneToday: progress.model.isDailyDone,
                minutesToNext: progress.model.minutesToNextDaily,
                bowlImage: progress.dailyBowlImage,
                onPlay: {
                    self.sheet = nil
                    route = .play(ShellPlayRequest(mode: .daily))
                },
                onClose: { self.sheet = nil }
            )
        case .midnight:
            MidnightMenuScreen(
                bestRun: progress.model.midnightBest,
                onStart: {
                    self.sheet = nil
                    progress.model.startMidnightRun()
                    route = .play(ShellPlayRequest(mode: .midnight))
                },
                onClose: { self.sheet = nil }
            )
        case .gift:
            DailyGiftScreen(
                dayIndex: progress.model.giftDayIndex,
                canTake: progress.model.isGiftReady,
                canWatchAd: director.offersRewarded,
                onTakeTwice: { Task { await takeGiftTwice() } },
                onTake: { takeGift(times: 1) },
                onClose: { self.sheet = nil }
            )
        case .howto:
            HowToPlayScreen(onClose: { self.sheet = nil })
        case .ad:
            AdPlaceholderScreen(kind: L("ad.inter"), onClose: { self.sheet = nil })
        case .skinTry(let skin, let missing):
            SkinTryScreen(
                skin: skin,
                coinsMissing: missing,
                canWatchAd: director.offersRewarded,
                onTry: { Task { await tryOn(skin) } },
                onGetCoins: {
                    self.sheet = nil
                    route = .tab(.shop)
                },
                onClose: { self.sheet = nil }
            )
        }
    }
}
