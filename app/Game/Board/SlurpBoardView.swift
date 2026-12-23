import SpriteKit
import SwiftUI

/// Udo, hearts, the bowl and the three helpers. This is what AppShell puts in the middle of the play screen.
/// The model below owns the scene and talks to PlaySession; the look must be brought up to the prototype (style.css, tokens.json).
struct SlurpBoardView: View {
    @EnvironmentObject private var services: GameServices
    @EnvironmentObject private var economy: Economy
    @EnvironmentObject private var store: Store
    @Environment(\.theme) private var theme
    @ObservedObject private var session: PlaySession
    @StateObject private var model: SlurpBoardModel
    private let isPaused: Bool

    init(session: PlaySession, isPaused: Bool) {
        _session = ObservedObject(wrappedValue: session)
        _model = StateObject(wrappedValue: SlurpBoardModel(session: session))
        self.isPaused = isPaused
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(0..<SlurpEngine.maxHearts, id: \.self) { index in
                    Image(index < model.hearts ? "heart_full" : "heart_empty").resizable().scaledToFit().frame(width: 30, height: 30)
                }
                Spacer()
                Text("\(model.noodlesLeft)").font(theme.font(.display, size: 18))
            }
            .foregroundStyle(theme.color(.onAccent))
            .padding(.horizontal, 16)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.hearts) of 3 hearts, \(model.noodlesLeft) noodles left")

            ZStack(alignment: .bottom) {
                Image("udo_\(model.udo)").resizable().scaledToFit()
                Image("hat_toque").resizable().scaledToFit().scaleEffect(704.0 / 512.0, anchor: .bottom)
            }
            .frame(height: 120)
            .accessibilityHidden(true)

            if let scene = model.scene {
                GeometryReader { proxy in
                    // Our own SKView, opaque, presented once (see BoardSceneView).
                    BoardSceneView(scene: scene, isPaused: isPaused, background: theme.uiColor(.background))
                        .onAppear { model.place(in: proxy.size) }
                        .onChange(of: proxy.size) { _, size in model.place(in: size) }
                }
            } else if model.failedToLoad {
                Text(L("play.loadfail")).font(theme.font(.body, size: 16)).frame(maxHeight: .infinity)
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }

            HStack(spacing: 20) {
                helper("bulb", "Hint", count: economy.count(of: Economy.hintKey) + economy.freeHintsLeft(isPass: store.isPass)) { useHint() }
                helper("chopsticks", "Chopsticks", count: economy.count(of: "sticks")) { useChopsticks() }
                helper("peek", "Peek", count: economy.count(of: "peek")) { usePeek() }
            }
            .frame(height: 76)
        }
        .overlay(alignment: .top) {
            if let message = model.message {
                Text(message)
                    .font(theme.font(.bodyBold, size: 15))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Capsule().fill(theme.color(.card)))
                    .foregroundStyle(theme.color(.text))
                    .padding(.top, 130)
                    .transition(.opacity)
            }
        }
        .task { await model.load(audio: services.audio) }
        .onChange(of: session.revives) { _, _ in model.revive() }
        .onChange(of: isPaused) { _, paused in
            if !paused { model.scene?.ignoreTouchesBriefly() }
        }
    }

    private func helper(_ image: String, _ name: String, count: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(image).resizable().scaledToFit().frame(width: 52, height: 44).frame(width: 64, height: 54)
                .background(RoundedRectangle(cornerRadius: 21, style: .continuous).fill(theme.color(.card)))
                .overlay(alignment: .topTrailing) {
                    Text(count > 0 ? "\(count)" : "+").font(theme.font(.display, size: 14)).foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Capsule().fill(count > 0 ? theme.color(.danger) : theme.color(.success)))
                        .offset(x: 6, y: -8)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name), \(count)")
    }

    // PORT: the refill card (one for an ad, or for coins) when the count is 0, see refill() in app.js.
    // Use services.watchRewarded(.hint) for the ad and economy.spendCoins for coins.

    private func useHint() {
        guard economy.count(of: Economy.hintKey) + economy.freeHintsLeft(isPass: store.isPass) > 0, let scene = model.scene else { return }
        scene.onHelperUsed = helperUsed
        scene.showHint()
    }

    private func useChopsticks() {
        guard economy.count(of: "sticks") > 0, let scene = model.scene else { return }
        // The count goes down only when a noodle was really lifted (onHelperUsed).
        scene.onHelperUsed = helperUsed
        scene.setChopsticks(scene.tool != .chopsticks)
    }

    private func usePeek() {
        guard economy.count(of: "peek") > 0, let scene = model.scene else { return }
        scene.onHelperUsed = helperUsed
        scene.showPeek()
    }

    private func helperUsed(_ helper: SlurpBoardScene.Helper) {
        switch helper {
        case .hint: _ = economy.useHint(level: session.level, isPass: store.isPass)
        case .chopsticks: _ = economy.useBooster("sticks", level: session.level)
        case .peek: _ = economy.useBooster("peek", level: session.level)
        }
    }
}

/// Hosts the board scene in our own SKView: presented once, opaque, multitouch on. Pausing stops the scene's actions
/// but keeps the view drawing, so the board never shows an empty grey view.
struct BoardSceneView: UIViewRepresentable {
    let scene: SKScene
    var isPaused: Bool
    var background: UIColor

    func makeUIView(context: Context) -> SKView {
        // At the scene's own size from the start, so presenting it does not resize (and repaint) the board.
        let view = SKView(frame: CGRect(origin: .zero, size: scene.size))
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = true
        // A clear background (the rule card's demo bowl) needs a see-through view; the play board stays opaque.
        view.allowsTransparency = background.cgColor.alpha < 1
        view.backgroundColor = background
        scene.backgroundColor = background
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ view: SKView, context: Context) {
        if view.scene !== scene {
            scene.backgroundColor = background
            view.presentScene(scene)
        }
        if scene.isPaused != isPaused { scene.isPaused = isPaused }
    }
}

/// Loads the right board for the mode, owns the scene, and passes results on.
@MainActor
final class SlurpBoardModel: ObservableObject {
    @Published private(set) var scene: SlurpBoardScene?
    @Published private(set) var hearts = SlurpEngine.maxHearts
    @Published private(set) var noodlesLeft = 0
    @Published private(set) var udo = "idle"
    @Published private(set) var message: String?
    @Published private(set) var failedToLoad = false

    private let session: PlaySession
    private var audio: AudioManager?
    private var factory: BoardFactory?
    private var size = CGSize(width: 390, height: 520)
    /// Midnight Menu: bowls emptied and noodles slurped in this run.
    private var emptied = 0
    private var slurped = 0
    private var messageTask: Task<Void, Never>?

    init(session: PlaySession) {
        self.session = session
    }

    func load(audio: AudioManager) async {
        guard scene == nil else { return }
        self.audio = audio
        do {
            switch session.mode {
            case .journey:
                let store = try LevelStore<SlurpLevel>()
                guard let level = store.level(number: session.level) else { throw LevelStoreError.empty("levels") }
                try show(level, world: level.world, hearts: SlurpEngine.maxHearts)
            case .daily:
                let today = Calendar.current.dateComponents([.year, .month, .day, .weekday], from: session.startedAt)
                let level = try await boards().daily(year: today.year ?? 2027, month: today.month ?? 1, day: today.day ?? 1)
                // Same place as the prototype: JavaScript's getDay() % 6 + 1, with Sunday = 0.
                try show(level, world: ((today.weekday ?? 1) - 1) % 6 + 1, hearts: SlurpEngine.maxHearts)
            case .endless:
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
        let level = try await boards().midnight(emptied: emptied, seed: session.seed)
        try show(level, world: emptied % 6 + 1, hearts: hearts)
    }

    private func show(_ level: SlurpLevel, world: Int, hearts: Int) throws {
        let scene = SlurpBoardScene(level: level, world: world, look: try SlurpLook.load(), hearts: hearts)
        scene.size = size
        self.hearts = hearts
        noodlesLeft = level.noodles.count
        udo = "idle"
        let total = level.noodles.count
        // Sound only: the scene sends its haptics through onHaptic.
        scene.onSound = { name in
            if let event = SoundEvent(rawValue: name) { Sound.play(event, haptic: false) }
        }
        scene.onHearts = { [weak self] value in self?.hearts = value }
        scene.onNoodlesLeft = { [weak self] value in self?.noodlesLeft = value }
        scene.onMove = { [weak self] _ in self?.session.reportMove() }
        scene.onUdo = { [weak self] name in self?.udo = name }
        scene.onMessage = { [weak self] kind, number in self?.say(kind, number) }
        scene.onFail = { [weak self] left in
            guard let self = self else { return }
            self.session.reportFail(score: self.slurped + total - left)
        }
        scene.onWin = { [weak self] stars in
            guard let self = self else { return }
            guard self.session.mode == .endless else {
                self.session.reportWin(stars: stars)
                return
            }
            self.slurped += total
            self.emptied += 1
            let hearts = self.hearts
            Task { [weak self] in
                do { try await self?.nextMidnightBowl(hearts: hearts) } catch { self?.failedToLoad = true }
            }
        }
        self.scene = scene
        place(in: size)
    }

    func place(in new: CGSize) {
        guard new.width > 0, new.height > 0 else { return }
        size = new
        // Udo sits right above the scene, so his mouth is a little over its top edge.
        scene?.mouth = CGPoint(x: new.width / 2, y: new.height + 44)
    }

    func revive() {
        scene?.revive()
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
