import StoreKit
import SwiftUI

/// EXAMPLE WIRING. It shows the right order of calls for ads, consent, revive, coins, reminder and rating.
/// Replace the looks with the game's own screens from the prototype and keep the order of the calls.
///
///     AppShell(services: services, title: "Slurp!", levelCount: 300) { session, isPaused in
///         SlurpBoard(session: session, isPaused: isPaused)
///     }
struct AppShell<Board: View>: View {
    private enum Route {
        case splash, home, play(PlaySession), shop, settings
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var route: Route = .splash
    @State private var showsPaywall = false

    private let services: GameServices
    private let title: String
    private let levelCount: Int
    private let startScreen: String?
    private let board: (PlaySession, Bool) -> Board

    /// - Parameter startScreen: opens one screen straight away, for CI screenshots (launch argument `-screen <name>`):
    ///   map, play (level 1), win, fail, shop, settings. Nil: the normal start with the splash.
    init(
        services: GameServices,
        title: String,
        levelCount: Int,
        startScreen: String? = nil,
        @ViewBuilder board: @escaping (PlaySession, Bool) -> Board
    ) {
        self.services = services
        self.title = title
        self.levelCount = levelCount
        self.startScreen = startScreen
        self.board = board
        _route = State(initialValue: AppShell.route(for: startScreen))
    }

    private static func route(for screen: String?) -> Route {
        switch screen {
        case "map", "home": return .home
        case "play", "win", "fail": return .play(PlaySession(mode: .journey, level: 1, seed: 1))
        case "shop": return .shop
        case "settings": return .settings
        default: return .splash
        }
    }

    /// For `-screen win` and `-screen fail`: ends level 1 once the play screen is up, through the normal flow.
    private func finishStartScreen() async {
        guard case .play(let session) = route, startScreen == "win" || startScreen == "fail" else { return }
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        if startScreen == "win" {
            session.reportWin(stars: 3)
        } else {
            session.reportFail()
        }
    }

    var body: some View {
        ZStack {
            services.theme.color(.background).ignoresSafeArea()
            screen
        }
        .environment(\.theme, services.theme)
        .environmentObject(services)
        .environmentObject(services.economy)
        .environmentObject(services.store)
        .environmentObject(services.director)
        .environmentObject(services.consent)
        .environmentObject(services.save)
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallView(termsURL: services.appConfig.termsURL, privacyURL: services.appConfig.privacyURL)
                .environment(\.theme, services.theme)
                .environmentObject(services.store)
        }
        .task {
            await services.start()
        }
        .task {
            await finishStartScreen()
        }
        .onChange(of: scenePhase) { _, newPhase in
            services.scenePhaseChanged(to: newPhase)
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch route {
        case .splash:
            SplashScreen(title: title) { route = .home }
        case .home:
            HomeScreen(
                title: title,
                levelCount: levelCount,
                play: { mode in route = .play(makeSession(mode)) },
                openShop: { route = .shop },
                openSettings: { route = .settings },
                openPaywall: { openPaywall(from: "home") }
            )
        case .play(let session):
            PlayScreen(
                session: session,
                board: board,
                next: { route = .play(makeSession(session.mode)) },
                retry: { route = .play(PlaySession(mode: session.mode, level: session.level, seed: session.seed)) },
                goHome: { route = .home }
            )
            .id(ObjectIdentifier(session))
        case .shop:
            ShopScreen(openPaywall: { openPaywall(from: "shop") }, close: { route = .home })
        case .settings:
            SettingsScreen(close: { route = .home })
        }
    }

    private func openPaywall(from place: String) {
        services.analytics.log(.paywallShown(from: place))
        showsPaywall = true
    }

    private func makeSession(_ mode: GameMode) -> PlaySession {
        switch mode {
        case .journey:
            let next = min(levelCount, services.save.data.highestLevelFinished + 1)
            return PlaySession(mode: .journey, level: next, seed: UInt32(clamping: next))
        case .daily:
            return PlaySession(mode: .daily, level: 0, seed: DayClock.seed(for: Date()))
        case .endless:
            return PlaySession(mode: .endless, level: 0, seed: UInt32.random(in: 1...UInt32.max))
        }
    }
}

// MARK: - Splash

struct SplashScreen: View {
    @Environment(\.theme) private var theme
    private let title: String
    private let finished: () -> Void

    init(title: String, finished: @escaping () -> Void) {
        self.title = title
        self.finished = finished
    }

    var body: some View {
        Text(title)
            .font(theme.font(.display, size: 48))
            .foregroundStyle(theme.color(.text))
            .task {
                // Short on purpose. Never put an ad here.
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                finished()
            }
    }
}

// MARK: - Home

struct HomeScreen: View {
    @EnvironmentObject private var services: GameServices
    @EnvironmentObject private var economy: Economy
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var save: SaveStore
    @Environment(\.theme) private var theme

    private let title: String
    private let levelCount: Int
    private let play: (GameMode) -> Void
    private let openShop: () -> Void
    private let openSettings: () -> Void
    private let openPaywall: () -> Void

    init(
        title: String,
        levelCount: Int,
        play: @escaping (GameMode) -> Void,
        openShop: @escaping () -> Void,
        openSettings: @escaping () -> Void,
        openPaywall: @escaping () -> Void
    ) {
        self.title = title
        self.levelCount = levelCount
        self.play = play
        self.openShop = openShop
        self.openSettings = openSettings
        self.openPaywall = openPaywall
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Coins \(economy.coins)")
                Spacer()
                Button("Settings", action: openSettings).frame(minHeight: 44)
            }
            .font(theme.font(.bodyBold, size: 17))
            .foregroundStyle(theme.color(.text))

            Spacer()
            Text(title)
                .font(theme.font(.display, size: 44))
                .foregroundStyle(theme.color(.text))
            Spacer()

            Button("Level \(min(levelCount, save.data.highestLevelFinished + 1))") { tap { play(.journey) } }
            Button(economy.isDailyDone() ? "Daily done" : "Daily puzzle") { tap { play(.daily) } }
                .disabled(economy.isDailyDone())
            Button("Endless") { tap { play(.endless) } }
            if economy.isDailyGiftReady() {
                Button("Daily gift: \(economy.nextGiftCoins) coins") { tap { claimGift() } }
            }
            Button("Shop") { tap(openShop) }
            if !store.isPass {
                Button("Remove ads") { tap(openPaywall) }
            }
        }
        .buttonStyle(GlossyButtonStyle(theme: theme, height: 52))
        .padding(20)
        .onAppear {
            _ = economy.claimPassGift(isPass: store.isPass)
        }
    }

    private func claimGift() {
        guard economy.claimDailyGift() > 0 else { return }
        services.audio.play(.coin)
        // In the real screen, offer "Watch an ad for x2" here, with services.watchRewarded(.dailyGiftDouble).
    }

    private func tap(_ action: () -> Void) {
        services.audio.play(.button)
        services.haptics.tap()
        action()
    }
}
