import StoreKit
import SwiftUI

// MARK: - Play

struct PlayScreen<Board: View>: View {
    private struct EndInfo: Equatable {
        var didWin: Bool
        var stars: Int
        var coins: Int
        var score: Int
    }

    private enum Overlay: Equatable {
        case none, paused, failOffer, reminder(EndInfo), result(EndInfo)
    }

    @EnvironmentObject private var services: GameServices
    @EnvironmentObject private var director: AdDirector
    @EnvironmentObject private var economy: Economy
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview

    @ObservedObject private var session: PlaySession
    @State private var overlay: Overlay = .none
    @State private var bannerHeight: CGFloat?
    @State private var isBusy = false
    @State private var didDouble = false
    @State private var note: String?

    private let board: (PlaySession, Bool) -> Board
    private let next: () -> Void
    private let retry: () -> Void
    private let goHome: () -> Void

    init(
        session: PlaySession,
        board: @escaping (PlaySession, Bool) -> Board,
        next: @escaping () -> Void,
        retry: @escaping () -> Void,
        goHome: @escaping () -> Void
    ) {
        _session = ObservedObject(wrappedValue: session)
        self.board = board
        self.next = next
        self.retry = retry
        self.goHome = goHome
    }

    /// The board stops for overlays, for ads and when the app is not in front.
    private var isBoardPaused: Bool {
        return overlay != .none || director.isShowingAd || scenePhase != .active
    }

    var body: some View {
        GeometryReader { geometry in
            // Fixed when the screen opens, so buying "Remove ads" in the middle of a level moves nothing.
            let reserved = bannerHeight ?? director.reservedBannerHeight(width: geometry.size.width)
            ZStack {
                VStack(spacing: 0) {
                    topBar
                    board(session, isBoardPaused)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    BannerSlot(level: session.journeyLevel, width: geometry.size.width, height: reserved)
                }
                if overlay != .none {
                    Color.black.opacity(0.55).ignoresSafeArea()
                    panel
                }
            }
            .onAppear {
                if geometry.size.width > 0 { bannerHeight = reserved }
            }
        }
        .onAppear(perform: begin)
        .onChange(of: session.report) { _, report in
            guard let report = report else { return }
            Task { await handle(report) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, overlay == .none, session.report == nil {
                overlay = .paused
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button("Pause") {
                if overlay == .none, session.report == nil { overlay = .paused }
            }
            .frame(minWidth: 64, minHeight: 44)
            Spacer()
            Text(session.mode == .journey ? "Level \(session.level)" : session.mode.rawValue.capitalized)
        }
        .font(theme.font(.bodyBold, size: 18))
        .foregroundStyle(theme.color(.text))
        .padding(.horizontal, 16)
    }

    // MARK: Panels

    private var panel: some View {
        VStack(spacing: 14) {
            switch overlay {
            case .none:
                EmptyView()
            case .paused:
                heading("Paused")
                Button("Continue") { overlay = .none }
                Button("Try again") { retry() }
                Button("Home") { goHome() }
            case .failOffer:
                heading("Out of luck!")
                // Say exactly what the player gets.
                Button("Watch an ad, keep playing") { Task { await revive() } }
                Button("No thanks") { Task { await finishFail() } }
            case .reminder(let info):
                heading("Want a reminder when tomorrow's puzzle is ready?")
                Button("Yes, please") {
                    Task {
                        await services.notifications.turnOn()
                        overlay = .result(info)
                    }
                }
                Button("No thanks") {
                    services.notifications.declineReminder()
                    overlay = .result(info)
                }
            case .result(let info):
                resultPanel(info)
            }
            if let note = note {
                Text(note)
                    .font(theme.font(.body, size: 15))
                    .foregroundStyle(theme.color(.text))
            }
        }
        .buttonStyle(GlossyButtonStyle(theme: theme, height: 54))
        .disabled(isBusy)
        .padding(24)
        .background(RoundedRectangle(cornerRadius: theme.radius, style: .continuous).fill(theme.color(.card)))
        .padding(24)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(theme.font(.display, size: 28))
            .foregroundStyle(theme.color(.text))
            .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private func resultPanel(_ info: EndInfo) -> some View {
        heading(info.didWin ? "Well done!" : (session.mode == .endless ? "Score \(info.score)" : "So close!"))
        if info.didWin {
            Text("\(info.stars) of 3 stars, \(info.coins) coins")
                .font(theme.font(.bodyBold, size: 18))
                .foregroundStyle(theme.color(.text))
            if info.coins > 0, !didDouble {
                Button("Watch an ad for \(info.coins) more coins") { Task { await doubleCoins(info.coins) } }
            }
            if session.mode == .journey {
                Button("Next") { next() }
            }
        } else {
            Button("Try again") {
                if session.mode == .endless { next() } else { retry() }
            }
        }
        Button("Home") { goHome() }
    }

    // MARK: Flow

    private func begin() {
        let director = services.director
        session.onMove = { [weak director] in director?.notePlay() }
        director.notePlay()
        services.haptics.prepare()
        services.analytics.log(.levelStarted(mode: session.mode.rawValue, level: session.level))
    }

    private func handle(_ report: PlaySession.Report) async {
        switch report {
        case .won(let stars, let score):
            await finishWin(stars: stars, score: score)
        case .failed:
            services.audio.play(.fail)
            services.haptics.mistake()
            if canRevive {
                services.analytics.log(.rewardedOffered(placement: revivePlacement.rawValue))
                overlay = .failOffer
            } else {
                await finishFail()
            }
        }
    }

    private var revivePlacement: RewardedPlacement {
        return session.mode == .endless ? .endlessContinue : .revive
    }

    private var canRevive: Bool {
        switch session.mode {
        case .endless: return director.canOfferEndlessContinue(usedThisRun: session.revives)
        case .journey, .daily: return services.config.values.ads.rewardedEnabled
        }
    }

    private func finishWin(stars: Int, score: Int) async {
        services.audio.play(.win)
        services.haptics.success()
        services.analytics.log(.levelWon(
            mode: session.mode.rawValue, level: session.level, stars: stars, seconds: session.secondsPlayed))

        var coins = 0
        switch session.mode {
        case .journey:
            coins = economy.recordJourneyWin(level: session.level, stars: stars)
        case .daily:
            economy.recordDailyWin()
            services.notifications.reschedule()
        case .endless:
            economy.recordEndlessRun(mode: session.mode.rawValue, score: score)
        }

        // Let the board celebrate, then the ad (if the rules allow one), then the buttons.
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        let sawAd = await director.levelEnded(.levelWon, level: session.journeyLevel)
        await services.askConsentIfDue(currentLevel: session.journeyLevel)

        let info = EndInfo(didWin: true, stars: stars, coins: coins, score: score)
        if session.mode == .daily, services.notifications.shouldOfferReminder() {
            overlay = .reminder(info)
        } else {
            overlay = .result(info)
        }
        askForReviewIfRight(stars: stars, sawAd: sawAd)
    }

    private func finishFail() async {
        guard case .some(.failed(let score)) = session.report, !isBusy else { return }
        isBusy = true
        services.analytics.log(.levelFailed(
            mode: session.mode.rawValue, level: session.level, seconds: session.secondsPlayed))
        if session.mode == .endless {
            economy.recordEndlessRun(mode: session.mode.rawValue, score: score)
        }
        await director.levelEnded(session.mode == .endless ? .endlessGameOver : .levelFailed, level: session.journeyLevel)
        await services.askConsentIfDue(currentLevel: nil)
        note = nil
        overlay = .result(EndInfo(didWin: false, stars: 0, coins: 0, score: score))
        isBusy = false
    }

    private func revive() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        switch await services.watchRewarded(revivePlacement) {
        case .earned:
            services.analytics.log(.levelRevived(mode: session.mode.rawValue, level: session.level))
            note = nil
            overlay = .none
            session.revive()
        case .closedEarly:
            note = "The ad was closed early, so there is no reward."
        case .notAvailable:
            note = "No ad is available right now."
        }
    }

    private func doubleCoins(_ amount: Int) async {
        guard !isBusy, !didDouble else { return }
        isBusy = true
        defer { isBusy = false }
        switch await services.watchRewarded(.doubleCoins) {
        case .earned:
            didDouble = true
            economy.addCoins(amount, source: "double_coins")
            services.audio.play(.coin)
            note = "You got \(amount) more coins."
        case .closedEarly:
            note = "The ad was closed early, so there is no reward."
        case .notAvailable:
            note = "No ad is available right now."
        }
    }

    private func askForReviewIfRight(stars: Int, sawAd: Bool) {
        guard session.mode == .journey else { return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let save = services.save
        let facts = ReviewPrompt.Facts(
            didWin: true,
            stars: stars,
            level: session.level,
            dayNumber: DayClock.dayNumber(of: Date(), installedAt: save.data.installedAt),
            adWasJustShown: sawAd,
            lastAskedAt: save.data.lastReviewAskAt,
            lastAskedVersion: save.data.lastReviewVersion,
            currentVersion: version,
            now: Date()
        )
        guard ReviewPrompt.shouldAsk(facts, rules: services.config.values.review) else { return }
        save.update { data in
            data.lastReviewAskAt = Date()
            data.lastReviewVersion = version
        }
        services.analytics.log(.reviewAsked(level: session.level))
        requestReview()
    }
}
