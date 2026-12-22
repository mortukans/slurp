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

    private let isPreview: Bool

    init(services: GameServices, isPreview: Bool, launch: ShellLaunch) {
        _services = ObservedObject(wrappedValue: services)
        _store = ObservedObject(wrappedValue: services.store)
        _director = ObservedObject(wrappedValue: services.director)
        _consent = ObservedObject(wrappedValue: services.consent)
        // The autoclosure runs once for the life of the view, so the start helpers and the screenshot seed are given once.
        _progress = StateObject(wrappedValue: ShellProgress.make(services: services, seeded: launch.seedsProgress))
        _route = State(initialValue: launch.route)
        _sheet = State(initialValue: launch.sheet)
        _bowlsTab = State(initialValue: launch.bowlsTab)
        if launch.route == .pass { _passReturn = State(initialValue: .tab(.shop)) }
        self.isPreview = isPreview
    }

    var body: some View {
        ZStack {
            SlurpPalette.night.ignoresSafeArea()
            screen
            if let sheet = sheet {
                sheetView(sheet)
                    .transition(.opacity)
            }
            if isPreview, director.isShowingAd {
                // The mock ad of `-preview` runs: show the prototype's stand-in (21_ad). Real ads are AdMob's own.
                AdPlaceholderScreen(kind: "", onClose: {})
            }
        }
        .toast($note)
        .environment(\.theme, services.theme)
        .environment(\.slurpFeedback, feedback)
        .environmentObject(services)
        .environmentObject(services.economy)
        .environmentObject(services.store)
        .environmentObject(services.director)
        .environmentObject(services.consent)
        .environmentObject(services.save)
        .task { await services.start() }
        .onChange(of: scenePhase) { _, phase in services.scenePhaseChanged(to: phase) }
    }

    /// Every kit button: the button sound and a light haptic.
    private var feedback: SlurpFeedback {
        let audio = services.audio
        let haptics = services.haptics
        return SlurpFeedback {
            audio.play(.button)
            haptics.tap()
        }
    }

    // MARK: Screens

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .splash:
            SlurpSplashView(hat: progress.hatOrNil) {
                if progress.tutorialDone {
                    route = .map
                } else {
                    route = .play(ShellPlayRequest(mode: .tutorial(step: 1)))
                }
            }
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
            .onAppear(perform: payPassGift)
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

    private func payPassGift() {
        let paid = progress.claimPassGift()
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
                onRim: { item in answer(progress.chooseRim(item), skin: .rim(id: item.id, name: item.name)) },
                onHat: { item in answer(progress.chooseHat(item), skin: .hat(id: item.id)) },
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
        SlurpShopScreen(
            coins: progress.coins,
            world: progress.world,
            showsPass: !store.isPass,
            showsRemoveAds: !store.isAdFree,
            removeAdsPrice: store.products[.removeAds]?.displayPrice,
            offers: ShopOffer.standard(
                ids: [ProductKind.coinsSmall.rawValue, ProductKind.coinsMedium.rawValue, ProductKind.coinsLarge.rawValue],
                prices: [
                    store.products[.coinsSmall]?.displayPrice,
                    store.products[.coinsMedium]?.displayPrice,
                    store.products[.coinsLarge]?.displayPrice
                ]
            ),
            helpers: ShellProgress.Helper.allCases.map {
                ShopHelperOffer(helper: $0.screenKind, owned: progress.owned($0), price: progress.price($0))
            },
            freeCoins: SlurpRules.freeCoins,
            canWatchAd: services.config.values.ads.rewardedEnabled,
            isBusy: store.isPurchasing,
            onPass: { openPass(from: .tab(.shop), place: "shop") },
            onBuyRemoveAds: { buy(.removeAds) },
            onBuyCoins: { offer in
                if let kind = ProductKind(rawValue: offer.id) { buy(kind) }
            },
            onFreeCoins: { Task { await freeCoins() } },
            onBuyHelper: { kind in
                if progress.buyHelper(ShellProgress.Helper(kind)) {
                    services.audio.play(.unlock)
                    note = L("toast.bought")
                } else {
                    note = L("shop.poor")
                }
            },
            onRestore: restore
        )
    }

    private func putUpKitchenThing() {
        if let coins = progress.putUpKitchenThing() {
            services.audio.play(.unlock)
            note = L("toast.coins", ["n": coins])
        } else if progress.kitchenStarsMissing > 0 {
            note = L("kitchen.need", ["n": progress.kitchenStarsMissing])
        }
    }

    private func answer(_ answer: ShellProgress.SkinAnswer, skin: SkinTryScreen.Skin) {
        switch answer {
        case .equipped:
            break
        case .bought:
            services.audio.play(.unlock)
        case .needsCoins(let missing):
            sheet = .skinTry(skin, missing: missing)
        case .needsPass:
            openPass(from: .tab(.album), place: "bowls")
        case .nothing:
            break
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
        let yearly = store.products[.passYearly]
        let monthly = store.products[.passMonthly]
        return PassScreen(
            yearlyPrice: yearly?.displayPrice,
            monthlyPrice: monthly?.displayPrice,
            trialPeriod: store.isTrialAvailable ? yearly?.subscription?.introductoryOffer?.period.plainText : nil,
            savePercent: ShellRoot.savePercent(yearly: yearly, monthly: monthly),
            removeAdsPrice: store.isAdFree ? nil : store.products[.removeAds]?.displayPrice,
            isActive: store.isPass,
            isBusy: store.isPurchasing,
            onSubscribe: { plan in buy(plan == .yearly ? .passYearly : .passMonthly) },
            onRemoveAds: { buy(.removeAds) },
            onRestore: restore,
            onTerms: { open(services.appConfig.termsURL) },
            onPrivacy: { open(services.appConfig.privacyURL) },
            onClose: { route = passReturn }
        )
    }

    /// "Save n%" from the two StoreKit prices; nil while they load.
    static func savePercent(yearly: Product?, monthly: Product?) -> Int? {
        guard let yearly = yearly, let monthly = monthly else { return nil }
        let year = NSDecimalNumber(decimal: yearly.price).doubleValue
        let month = NSDecimalNumber(decimal: monthly.price).doubleValue
        guard month > 0 else { return nil }
        let percent = Int(((1 - year / (12 * month)) * 100).rounded(.down))
        return percent > 0 ? percent : nil
    }

    private func openPass(from origin: ShellRoute, place: String) {
        services.analytics.log(.paywallShown(from: place))
        sheet = nil
        passReturn = origin
        route = .pass
    }

    private func buy(_ kind: ProductKind) {
        Task {
            let outcome = await store.buy(kind)
            if outcome == .success {
                services.audio.play(.unlock)
                note = kind == .passYearly || kind == .passMonthly ? L("pass.thanks") : L("toast.bought")
                if route == .pass, kind != .coinsSmall, kind != .coinsMedium, kind != .coinsLarge {
                    route = passReturn
                }
            }
        }
    }

    private func restore() {
        Task {
            if await store.restore() {
                note = L("toast.restored")
            }
        }
    }

    // MARK: Rewarded

    private func freeCoins() async {
        // ADAPTER: there is no "free_coins" RewardedPlacement in GameKitLite yet; the money agent may add one.
        switch await services.watchRewarded(.doubleCoins) {
        case .earned:
            services.economy.addCoins(SlurpRules.freeCoins, source: "free_coins")
            services.audio.play(.coin)
            note = L("toast.coins", ["n": SlurpRules.freeCoins])
        case .closedEarly:
            note = ShellText.closedEarly
        case .notAvailable:
            note = ShellText.noAd
        }
    }

    private func takeGift(times: Int) {
        if let text = progress.takeGift(times: times) {
            services.audio.play(.unlock)
            note = text
        }
        sheet = nil
    }

    private func takeGiftTwice() async {
        switch await services.watchRewarded(.dailyGiftDouble) {
        case .earned:
            takeGift(times: 2)
        case .closedEarly:
            note = ShellText.closedEarly
        case .notAvailable:
            note = ShellText.noAd
        }
    }

    private func tryOn(_ skin: SkinTryScreen.Skin) async {
        switch await services.watchRewarded(.skinTryOut) {
        case .earned:
            sheet = nil
            var request = ShellPlayRequest(mode: .journey(level: progress.playLevel))
            switch skin {
            case .rim(let id, _): request.trialRim = id
            case .hat(let id): request.trialHat = id
            }
            note = L("toast.trial")
            route = .play(request)
        case .closedEarly:
            note = ShellText.closedEarly
        case .notAvailable:
            note = ShellText.noAd
        }
    }

    // MARK: Pop-ups

    @ViewBuilder
    private func sheetView(_ sheet: ShellSheet) -> some View {
        switch sheet {
        case .daily:
            DailyBowlScreen(
                week: progress.dailyWeek,
                streak: progress.streak,
                bestStreak: progress.bestStreak,
                isDoneToday: progress.isDailyDone,
                minutesToNext: progress.minutesToNextDaily,
                bowlImage: ShellRoot.dailyBowlImage,
                onPlay: {
                    self.sheet = nil
                    route = .play(ShellPlayRequest(mode: .daily))
                },
                onClose: { self.sheet = nil }
            )
        case .midnight:
            MidnightMenuScreen(
                bestRun: progress.midnightBest,
                onStart: {
                    self.sheet = nil
                    route = .play(ShellPlayRequest(mode: .midnight(seed: ShellPlayView.newSeed())))
                },
                onClose: { self.sheet = nil }
            )
        case .gift:
            DailyGiftScreen(
                dayIndex: progress.giftDayIndex,
                canTake: progress.canTakeGift,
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
                canWatchAd: services.config.values.ads.rewardedEnabled,
                onTry: { Task { await tryOn(skin) } },
                onGetCoins: {
                    self.sheet = nil
                    route = .tab(.shop)
                },
                onClose: { self.sheet = nil }
            )
        }
    }

    /// The prototype picks the Daily Bowl's rim by the day of the month.
    static var dailyBowlImage: String {
        let day = Calendar.current.component(.day, from: Date())
        let place = SlurpPlace(rawValue: day % 6 + 1) ?? .lanternRamen
        return "bowl_\(place.rim)_full"
    }
}
