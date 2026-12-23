import SpriteKit
import SwiftUI

/// What the play screen asks the board for.
enum ShellPlayMode: Equatable {
    case tutorial(step: Int)
    case journey(level: Int)
    case daily
    case midnight

    var analyticsName: String {
        switch self {
        case .tutorial: return "tutorial"
        case .journey: return "journey"
        case .daily: return "daily"
        case .midnight: return "endless"
        }
    }

    /// The journey level for the ad rules; nil for daily and midnight (AdDirector uses overall progress then).
    var journeyLevel: Int? {
        switch self {
        case .tutorial(let step): return step
        case .journey(let level): return level
        case .daily, .midnight: return nil
        }
    }
}

/// ADAPTER around the board agent's `SlurpBoardScene`: loads the board for the mode, owns the scene and passes
/// its events on. It is the bowl only (no Udo, hearts or helpers): the shell draws those with `PlayChrome`.
/// `SlurpBoardView` / `SlurpBoardModel` draw their own HUD and helpers, which would double up inside PlayChrome,
/// and they hide the Midnight Menu bowl count. When the board agent exposes a chrome-less board view with
/// these events, replace this file with it.
@MainActor
final class ShellBoardStage: ObservableObject {
    enum Event: Equatable {
        case won(stars: Int)
        case lost(left: Int)
        /// Midnight Menu: a bowl was emptied, the next one is coming.
        case bowlEmptied
    }

    @Published private(set) var scene: SlurpBoardScene?
    @Published private(set) var level: SlurpLevel?
    @Published private(set) var place: SlurpPlace = .lanternRamen
    @Published private(set) var hearts = SlurpEngine.maxHearts
    @Published private(set) var noodlesLeft = 0
    @Published private(set) var udo = "idle"
    @Published private(set) var message: String?
    @Published private(set) var failedToLoad = false
    /// Tutorial only: where Udo's hand points (the face of the noodle to tap), in the board view's points.
    @Published private(set) var coachPoint: CGPoint?
    /// Midnight Menu: the bowl being played (1-based) and bowls emptied in this run.
    @Published private(set) var bowl = 1
    @Published private(set) var emptied = 0

    var onEvent: ((Event) -> Void)?
    var onMove: (() -> Void)?
    /// The helper really did something (hint shown, noodle lifted, peek started): count it down now.
    var onHelperUsed: ((ShellProgress.Helper) -> Void)?

    /// Set before `load`: the player's rim ("auto" or a tokens.json rim id), the settings and Reduce Motion.
    struct Look {
        var rim = "auto"
        var showsGuide = true
        var reduceMotion = false
    }
    var look = Look()

    let mode: ShellPlayMode
    private var audio: AudioManager?
    private var progress: ProgressModel?
    private var haptics: Haptics?
    private var factory: BoardFactory?
    private var size = CGSize(width: 390, height: 520)
    private var mouthLift: CGFloat = 44
    private var messageTask: Task<Void, Never>?
    private var coachTask: Task<Void, Never>?

    init(mode: ShellPlayMode) {
        self.mode = mode
    }

    /// Opens the board. `resume`: the engine state of a board the player left (killed app), journey and daily only.
    func load(progress: ProgressModel, audio: AudioManager, haptics: Haptics, resume: SlurpState? = nil,
              journey: (Int) -> SlurpLevel?) async {
        guard scene == nil, !failedToLoad else { return }
        self.progress = progress
        self.audio = audio
        self.haptics = haptics
        do {
            switch mode {
            case .tutorial(let step):
                guard let level = journey(step) else { throw LevelStoreError.empty("levels") }
                try show(level, world: level.world, hearts: SlurpEngine.maxHearts, resume: resume)
            case .journey(let number):
                guard let level = journey(number) else { throw LevelStoreError.empty("levels") }
                try show(level, world: level.world, hearts: SlurpEngine.maxHearts, resume: resume)
            case .daily:
                let level = try await progress.dailyBoard(factory: boards())
                try show(level, world: progress.daily.world, hearts: SlurpEngine.maxHearts, resume: resume)
            case .midnight:
                try await nextMidnightBowl()
            }
        } catch {
            failedToLoad = true
        }
    }

    private func boards() throws -> BoardFactory {
        if let factory = factory { return factory }
        let new = try BoardFactory()
        factory = new
        return new
    }

    /// The run's next board (ProgressModel keeps the seed, bowls emptied and the hearts that carry over).
    private func nextMidnightBowl() async throws {
        guard let progress = progress, let spec = progress.midnightBoardSpec,
              let level = try await progress.midnightBoard(factory: boards()) else {
            throw LevelStoreError.empty("midnight")
        }
        emptied = spec.emptied
        bowl = spec.emptied + 1
        try show(level, world: spec.world, hearts: progress.midnightRun?.hearts ?? SlurpEngine.maxHearts, resume: nil)
    }

    private func show(_ level: SlurpLevel, world: Int, hearts: Int, resume: SlurpState?) throws {
        let scene = SlurpBoardScene(level: level, world: world, look: try SlurpLook.load(), hearts: hearts, resume: resume)
        scene.size = size
        scene.bowlStyle = look.rim == "auto" ? nil : BowlStyle.named(look.rim)
        scene.showsGuide = look.showsGuide
        scene.reduceMotion = look.reduceMotion
        self.level = level
        place = SlurpPlace(rawValue: world) ?? .lanternRamen
        self.hearts = hearts
        noodlesLeft = level.noodles.count
        udo = "idle"
        scene.onSound = { [weak self] name in self?.playSound(name) }
        scene.onHaptic = { [weak self] buzz in self?.buzz(buzz) }
        scene.onHelperUsed = { [weak self] helper in
            switch helper {
            case .hint: self?.onHelperUsed?(.hint)
            case .chopsticks: self?.onHelperUsed?(.sticks)
            case .peek: self?.onHelperUsed?(.peek)
            }
        }
        scene.onHearts = { [weak self] value in self?.hearts = value }
        scene.onNoodlesLeft = { [weak self] value in
            self?.noodlesLeft = value
            self?.refreshCoach()
        }
        scene.onMove = { [weak self, weak scene] _ in
            // The board is saved after every tap, so a killed app comes back to it.
            if let state = scene?.state { self?.progress?.saveBoard(state) }
            self?.onMove?()
        }
        scene.onSlurp = { [weak self] count, _ in
            guard let self = self, case .midnight = self.mode else { return }
            self.progress?.midnightSlurped(count)
        }
        scene.onUdo = { [weak self] name in self?.udo = name }
        scene.onMessage = { [weak self] kind, number in self?.say(kind, number) }
        scene.onFail = { [weak self] left in
            guard let self = self else { return }
            self.onEvent?(.lost(left: left))
        }
        scene.onWin = { [weak self] stars in
            guard let self = self else { return }
            guard case .midnight = self.mode else {
                self.onEvent?(.won(stars: stars))
                return
            }
            // Midnight Menu: no panel and never an ad between bowls; the next bowl comes with the hearts left.
            self.progress?.midnightBowlEmptied(heartsLeft: self.hearts)
            self.onEvent?(.bowlEmptied)
            Task { [weak self] in
                do { try await self?.nextMidnightBowl() } catch { self?.failedToLoad = true }
            }
        }
        self.scene = scene
        layout(in: size, mouthLift: mouthLift)
    }

    /// Udo sits in the HUD band right above the board, so his mouth is a little over the scene's top edge.
    func layout(in new: CGSize, mouthLift: CGFloat) {
        guard new.width > 0, new.height > 0 else { return }
        size = new
        self.mouthLift = mouthLift
        scene?.mouth = CGPoint(x: new.width / 2, y: new.height + mouthLift)
        refreshCoach()
    }

    /// Tutorial: point the hand at the next noodle to tap. The scene needs a moment to be shown and rebuilt at its
    /// new size, so this asks a few times.
    private func refreshCoach() {
        guard case .tutorial = mode else { return }
        coachTask?.cancel()
        coachTask = Task { [weak self] in
            for _ in 0..<12 {
                try? await Task.sleep(nanoseconds: 250_000_000)
                guard !Task.isCancelled, let self = self else { return }
                if let point = self.scene?.coachPointInView() {
                    self.coachPoint = point
                    return
                }
                if self.scene?.state.status != .play { break }
            }
            self?.coachPoint = nil
        }
    }

    /// Noodles slurped in this Midnight Menu run, counting the bowl being played.
    var runScore: Int { progress?.midnightRun?.slurps ?? 0 }

    func revive() {
        scene?.revive()
    }

    func setPaused(_ paused: Bool) {
        scene?.isPaused = paused
        if !paused { scene?.ignoreTouchesBriefly() }
    }

    /// True when the board showed a hint (only then may one be used up).
    func showHint() -> Bool {
        scene?.showHint() ?? false
    }

    /// True when Peek started (only then is one used up, through onHelperUsed).
    func showPeek() -> Bool {
        scene?.showPeek() ?? false
    }

    /// Chopsticks on or off; onHelperUsed(.sticks) comes when a noodle was really lifted.
    func setChopsticks(_ on: Bool) {
        scene?.setChopsticks(on)
    }

    /// The board's sound names, sound only (its haptics come through onHaptic). Unknown names are ignored.
    private func playSound(_ name: String) {
        if let event = SoundEvent(rawValue: name) { Sound.play(event, haptic: false) }
    }

    /// The board's haptic kinds: the haptic of the matching sound event (SoundSpec.table, GAME-DESIGN 11).
    private func buzz(_ kind: SlurpBoardScene.Buzz) {
        let event: SoundEvent
        switch kind {
        case .tap: event = .button
        case .slurp: event = .slurpShort
        case .bump: event = .bonk
        case .burn: event = .burn
        case .frozen: event = .iceCrack
        case .win: event = .win
        }
        Sound.haptic(event.spec.haptic)
    }

    private func say(_ kind: String, _ number: Int) {
        switch kind {
        case "frozen": message = number == 1 ? L("play.frozen.one") : L("play.frozen.many", ["n": number])
        case "burned": message = L("play.burned")
        default: message = L("play.covered")
        }
        messageTask?.cancel()
        messageTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_700_000_000)
            if Task.isCancelled { return }
            self?.message = nil
        }
    }
}

/// The SpriteKit bowl, sized by its parent, in the board agent's own SKView host (BoardSceneView).
struct ShellBoardView: View {
    @ObservedObject var stage: ShellBoardStage
    let isPaused: Bool
    let mouthLift: CGFloat

    var body: some View {
        GeometryReader { proxy in
            if let scene = stage.scene {
                // The scene draws the place's table under the bowl (drawsTable); the colour only shows at the edges.
                BoardSceneView(scene: scene, isPaused: isPaused, background: UIColor(SlurpPalette.night))
                    .onAppear { stage.layout(in: proxy.size, mouthLift: mouthLift) }
                    .onChange(of: proxy.size) { _, size in stage.layout(in: size, mouthLift: mouthLift) }
                    .onChange(of: ObjectIdentifier(scene)) { _, _ in stage.layout(in: proxy.size, mouthLift: mouthLift) }
            } else if stage.failedToLoad {
                PanelText(L("play.loadfail"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: isPaused) { _, paused in stage.setPaused(paused) }
    }
}
