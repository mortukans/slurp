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
    /// The bowl is empty or the last heart is gone; the celebration or the bump may still be running.
    @Published private(set) var isOver = false
    /// Tutorial only: where Udo's hand points (the face of the noodle to tap), in the board view's points.
    @Published private(set) var coachPoint: CGPoint?
    /// Midnight Menu: the bowl being played (1-based) and bowls emptied in this run.
    @Published private(set) var bowl = 1
    @Published private(set) var emptied = 0

    var onEvent: ((Event) -> Void)?
    /// Called in the same moment as the winning tap, before any animation: book the win here. `onEvent(.won)`
    /// follows when the painting has been shown.
    var onWonAtOnce: ((Int) -> Void)?
    var onMove: (() -> Void)?
    /// The helper really did something (hint shown, noodle lifted, peek started): count it down now.
    var onHelperUsed: ((ShellProgress.Helper) -> Void)?

    /// Set before `load`: the settings and Reduce Motion. The rim is read for each board (Midnight Menu changes place).
    struct Look {
        var showsGuide = true
        var shakesScreen = true
        var reduceMotion = false
    }
    var look = Look()

    let mode: ShellPlayMode
    private var audio: AudioManager?
    private var progress: ProgressModel?
    private var haptics: Haptics?
    private var factory: BoardFactory?
    private var size = CGSize(width: 390, height: 520)
    /// The board view reported its real size (`layout`).
    private var hasLayout = false
    private var mouthLift: CGFloat = 44
    private var messageTask: Task<Void, Never>?
    private var coachTask: Task<Void, Never>?
    private var udoTask: Task<Void, Never>?
    /// The rim of the board being played, with a one-level trial on top.
    private(set) var rim = "lantern"
    /// The painting under the broth: from the level file; by the day for the Daily Bowl, by the bowl for Midnight Menu.
    private(set) var picture = 0
    /// Midnight Menu: this bowl was counted at the winning tap.
    private var isBowlCounted = false

    init(mode: ShellPlayMode) {
        self.mode = mode
    }

    /// Opens the board. `resume`: the engine state of a board the player left (killed app). A lost board shows its
    /// fail panel again.
    func load(progress: ProgressModel, audio: AudioManager, haptics: Haptics, resume: SlurpState? = nil,
              journey: (Int) -> SlurpLevel?) async {
        guard scene == nil, !failedToLoad else { return }
        // C01-24: wait (at most about 1 s) for the board view's real size, so the scene is built once at that size
        // and not first at the 390 x 520 guess (measured on the simulator: two builds, 100-300 ms each).
        for _ in 0..<60 where !hasLayout {
            try? await Task.sleep(nanoseconds: 16_000_000)
        }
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
                try show(level, world: progress.daily.world, hearts: SlurpEngine.maxHearts, resume: resume,
                         picture: progress.daily.picture)
            case .midnight:
                try await nextMidnightBowl(resume: resume)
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
    private func nextMidnightBowl(resume: SlurpState? = nil) async throws {
        guard let progress = progress, let spec = progress.midnightBoardSpec,
              let level = try await progress.midnightBoard(factory: boards()) else {
            throw LevelStoreError.empty("midnight")
        }
        emptied = spec.emptied
        bowl = spec.emptied + 1
        try show(level, world: spec.world, hearts: progress.midnightRun?.hearts ?? SlurpEngine.maxHearts, resume: resume,
                 picture: spec.picture)
    }

    /// A saved state from another version of the level file must not be put on this board.
    private func fits(_ state: SlurpState, _ level: SlurpLevel) -> Bool {
        return state.alive.count == level.noodles.count && state.cool.count == level.noodles.count
            && state.loose.count == level.noodles.count && state.top.count == level.toppings.count
            && state.lid.count == level.cloches.count
    }

    private func show(_ level: SlurpLevel, world: Int, hearts: Int, resume saved: SlurpState?, picture painting: Int? = nil) throws {
        let resume = saved.flatMap { fits($0, level) ? $0 : nil }
        let scene = SlurpBoardScene(level: level, world: world, look: try SlurpLook.load(), hearts: hearts, resume: resume)
        scene.size = size
        if let id = progress?.rimId(forWorld: world) { rim = id }
        scene.bowlStyle = BowlStyle.named(rim)
        picture = painting ?? level.picture
        scene.painting = picture
        scene.showsGuide = look.showsGuide
        scene.shakesScreen = look.shakesScreen
        scene.reduceMotion = look.reduceMotion
        self.level = level
        place = SlurpPlace(rawValue: world) ?? .lanternRamen
        self.hearts = scene.state.hearts
        noodlesLeft = scene.state.left
        isOver = scene.state.status != .play
        isBowlCounted = false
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
            guard let self = self, let state = scene?.state else { return }
            // The board is saved after every tap, so a killed app comes back to it.
            self.progress?.saveBoard(state)
            self.onMove?()
            if state.status != .play { self.boardEnded(state) }
        }
        scene.onTouch = { [weak self] in self?.wakeUdo() }
        scene.onView = { [weak self] in self?.followCoach() }
        scene.onSlurp = { [weak self] count, _ in
            guard let self = self, case .midnight = self.mode else { return }
            self.progress?.midnightSlurped(count)
        }
        scene.onUdo = { [weak self] name in self?.showUdo(name) }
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
            self.countMidnightBowl(heartsLeft: self.hearts)
            self.onEvent?(.bowlEmptied)
            Task { [weak self] in
                do {
                    try await self?.nextMidnightBowl()
                } catch {
                    // Show the error line instead of a dead empty bowl; Pause works again.
                    self?.scene = nil
                    self?.failedToLoad = true
                    self?.isOver = false
                }
            }
        }
        self.scene = scene
        restUdo()
        layout(in: size, mouthLift: mouthLift)
    }

    /// The winning or losing tap, before any animation. A win is booked now, so a pause or a killed app cannot lose it.
    private func boardEnded(_ state: SlurpState) {
        isOver = true
        guard state.status == .won else { return }
        if case .midnight = mode {
            countMidnightBowl(heartsLeft: state.hearts)
        } else {
            onWonAtOnce?(SlurpEngine.stars(for: state))
        }
    }

    private func countMidnightBowl(heartsLeft: Int) {
        guard !isBowlCounted else { return }
        isBowlCounted = true
        progress?.midnightBowlEmptied(heartsLeft: heartsLeft)
    }

    // MARK: Udo (drawUdo() in play.js)

    /// "chew" for 420 ms, "hurt" for 700 ms, then back to rest. "happy" (won) and "worry" (lost) stay.
    private func showUdo(_ name: String) {
        // A topping that lands after the last noodle must not wipe the laugh off his face.
        if isOver, udo == "happy" { return }
        udoTask?.cancel()
        udoTask = nil
        let seconds: Double
        switch name {
        case "chew": seconds = 0.42
        case "hurt": seconds = 0.7
        case "open": seconds = 1.5
        case "idle":
            restUdo()
            return
        default:
            udo = name
            return
        }
        udo = name
        udoTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if Task.isCancelled { return }
            self?.restUdo()
        }
    }

    private var restMood: String {
        return hearts == 1 && !(level?.safe ?? false) ? "worry" : "idle"
    }

    /// Udo waits: he looks worried with one heart left, blinks now and then, and sleeps after 22 seconds without a touch.
    private func restUdo() {
        udoTask?.cancel()
        udo = restMood
        let blinks = !look.reduceMotion
        udoTask = Task { [weak self] in
            for _ in 0..<6 {
                try? await Task.sleep(nanoseconds: 3_580_000_000)
                guard !Task.isCancelled, let self = self else { return }
                guard blinks else { continue }
                self.udo = "sleep"
                try? await Task.sleep(nanoseconds: 120_000_000)
                if Task.isCancelled { return }
                self.udo = self.restMood
            }
            if Task.isCancelled { return }
            self?.udo = "sleep"
        }
    }

    /// Any touch on the board wakes him and starts the 22 seconds again.
    private func wakeUdo() {
        guard !isOver, udo == "sleep" || udo == "idle" || udo == "worry" else { return }
        restUdo()
    }

    /// Udo sits in the HUD band right above the board, so his mouth is a little over the scene's top edge.
    func layout(in new: CGSize, mouthLift: CGFloat) {
        guard new.width > 0, new.height > 0 else { return }
        size = new
        hasLayout = true
        self.mouthLift = mouthLift
        scene?.mouth = CGPoint(x: new.width / 2, y: new.height + mouthLift)
        refreshCoach()
    }

    /// B-036: a pinch or a pan moved the board. coachPointInView already maps through the zoom; the hand follows at once
    /// and hides while its noodle is outside the board.
    private func followCoach() {
        guard case .tutorial = mode, let scene = scene, let view = scene.view else { return }
        if let point = scene.coachPointInView(), view.bounds.contains(point) {
            coachPoint = point
        } else {
            coachPoint = nil
        }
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

    func revive(hearts: Int) {
        isOver = false
        scene?.revive(hearts: hearts)
    }

    func setPaused(_ paused: Bool) {
        scene?.isPaused = paused
        if !paused {
            scene?.ignoreTouchesBriefly()
            wakeUdo()
        }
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
            ZStack {
                if let scene = stage.scene {
                    // The scene draws the place's table under the bowl (drawsTable); the colour only shows at the edges.
                    BoardSceneView(scene: scene, isPaused: isPaused, background: UIColor(SlurpPalette.night))
                        .onChange(of: ObjectIdentifier(scene)) { _, _ in stage.layout(in: proxy.size, mouthLift: mouthLift) }
                } else if stage.failedToLoad {
                    PanelText(L("play.loadfail"))
                } else {
                    ProgressView()
                        .tint(.white)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            // The stage must know the size before it makes the scene: then the board is painted once, at its real size.
            .onAppear { stage.layout(in: proxy.size, mouthLift: mouthLift) }
            .onChange(of: proxy.size) { _, size in stage.layout(in: size, mouthLift: mouthLift) }
        }
        .onChange(of: isPaused) { _, paused in stage.setPaused(paused) }
    }
}
