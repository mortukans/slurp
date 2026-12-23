import SpriteKit
import SwiftUI

/// What the play screen asks the board for.
enum ShellPlayMode: Equatable {
    case tutorial(step: Int)
    case journey(level: Int)
    case daily
    case midnight(seed: UInt32)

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
    /// Midnight Menu: the bowl being played (1-based), bowls emptied and noodles slurped in this run.
    @Published private(set) var bowl = 1
    @Published private(set) var emptied = 0
    @Published private(set) var slurped = 0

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
    private var haptics: Haptics?
    private var factory: BoardFactory?
    private var size = CGSize(width: 390, height: 520)
    private var mouthLift: CGFloat = 44
    private var messageTask: Task<Void, Never>?

    init(mode: ShellPlayMode) {
        self.mode = mode
    }

    func load(audio: AudioManager, haptics: Haptics, journey: (Int) -> SlurpLevel?) async {
        guard scene == nil, !failedToLoad else { return }
        self.audio = audio
        self.haptics = haptics
        do {
            switch mode {
            case .tutorial(let step):
                guard let level = journey(step) else { throw LevelStoreError.empty("levels") }
                try show(level, world: level.world, hearts: SlurpEngine.maxHearts)
            case .journey(let number):
                guard let level = journey(number) else { throw LevelStoreError.empty("levels") }
                try show(level, world: level.world, hearts: SlurpEngine.maxHearts)
            case .daily:
                let today = Calendar.current.dateComponents([.year, .month, .day, .weekday], from: Date())
                let level = try await boards().daily(year: today.year ?? 2027, month: today.month ?? 1, day: today.day ?? 1)
                // Same place as the prototype: JavaScript's getDay() % 6 + 1, with Sunday = 0.
                try show(level, world: ((today.weekday ?? 1) - 1) % 6 + 1, hearts: SlurpEngine.maxHearts)
            case .midnight:
                try await nextMidnightBowl(hearts: SlurpEngine.maxHearts)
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

    private func nextMidnightBowl(hearts: Int) async throws {
        guard case .midnight(let seed) = mode else { return }
        let level = try await boards().midnight(emptied: emptied, seed: seed)
        bowl = emptied + 1
        try show(level, world: emptied % 6 + 1, hearts: hearts)
    }

    private func show(_ level: SlurpLevel, world: Int, hearts: Int) throws {
        let scene = SlurpBoardScene(level: level, world: world, look: try SlurpLook.load(), hearts: hearts)
        scene.size = size
        scene.bowlStyle = look.rim == "auto" ? nil : BowlStyle.named(look.rim)
        scene.showsGuide = look.showsGuide
        scene.reduceMotion = look.reduceMotion
        self.level = level
        place = SlurpPlace(rawValue: world) ?? .lanternRamen
        self.hearts = hearts
        noodlesLeft = level.noodles.count
        udo = "idle"
        let total = level.noodles.count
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
        scene.onNoodlesLeft = { [weak self] value in self?.noodlesLeft = value }
        scene.onMove = { [weak self] _ in self?.onMove?() }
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
            self.slurped += total
            self.emptied += 1
            self.onEvent?(.bowlEmptied)
            let hearts = self.hearts
            Task { [weak self] in
                do { try await self?.nextMidnightBowl(hearts: hearts) } catch { self?.failedToLoad = true }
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
    }

    /// Noodles slurped in this Midnight Menu run, counting the bowl being played.
    var runScore: Int {
        guard let level = level else { return slurped }
        return slurped + max(0, level.noodles.count - noodlesLeft)
    }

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

    /// ADAPTER (one place): the board's sound names to AudioManager. The feel agent may change AudioManager.
    private func playSound(_ name: String) {
        audio?.play(SoundName(name))
    }

    /// ADAPTER (one place): the board's haptic kinds to Haptics (GAME-DESIGN 11: slurp light, bonk medium,
    /// ice soft, burn rigid, win success). The feel agent may change Haptics.
    private func buzz(_ kind: SlurpBoardScene.Buzz) {
        guard let haptics = haptics else { return }
        switch kind {
        case .tap, .slurp: haptics.tap()
        case .bump: haptics.thump()
        case .burn: haptics.boom()
        case .frozen: haptics.tick()
        case .win: haptics.success()
        }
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
                PanelText("This bowl could not be opened.")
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
