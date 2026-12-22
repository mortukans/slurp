import AVFoundation
import Foundation

/// Old name-based handle, kept so existing callers (`audio.play(.coin)`, `audio.play(SoundName("bonk"))`) work.
/// New code uses `Sound.play(.coin)` (Sound.swift), which also gives the haptic.
struct SoundName: Hashable {
    let file: String

    init(_ file: String) {
        self.file = file
    }

    /// The event of sounds.json with this name; nil for unknown names (they are ignored).
    var event: SoundEvent? { SoundEvent(rawValue: file) }

    static let button = SoundName("button")
    static let coin = SoundName("coin")
    static let win = SoundName("win")
    static let fail = SoundName("fail")
    static let star1 = SoundName("star1")
    static let star2 = SoundName("star2")
    static let star3 = SoundName("star3")
    static let unlock = SoundName("unlock")
    static let hint = SoundName("hint")
    static let popup = SoundName("popup")

    /// combo1 to combo5; higher combos keep the fifth sound.
    static func combo(_ step: Int) -> SoundName {
        return SoundName(SoundEvent.combo(step).rawValue)
    }

    static let common: [SoundName] = SoundEvent.allCases.map { SoundName($0.rawValue) }
}

/// Sounds and music on one AVAudioEngine.
/// - "ambient" session: the silent switch mutes everything, and the player's own music goes on (ours then stays off).
/// - Every event of sounds.json, every variant decoded into memory at `prepare` on a background queue.
/// - A random variant, never the same twice in a row; +-3 % pitch on board effects; 8 voices, at most 3 of a kind.
/// - Music loops gaplessly from a buffer, fades in over 600 ms and ducks 8 dB under win, fail and unlock.
/// All engine work runs on a private serial queue; calls from the main thread only enqueue.
@MainActor
final class AudioManager {
    private let engine = SoundEngine()
    private var picker = VariantPicker()
    private var isMusicOn = true
    private var isSoundOn = true
    private var isSuspended = false
    private var isPrepared = false
    private var observers: [NSObjectProtocol] = []

    /// Music mix level (sounds.json: 0.4).
    var musicVolume: Float = SoundSpec.musicVolume {
        didSet { engine.setMusicBase(musicVolume) }
    }

    init() {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: session, queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let isOver = raw == AVAudioSession.InterruptionType.ended.rawValue
            Task { @MainActor [weak self] in
                if isOver { self?.restart() }
            }
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.silenceSecondaryAudioHintNotification, object: session, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.updateMusic() }
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.restart() }
        })
        engine.onConfigurationChange = { [weak self] in
            Task { @MainActor [weak self] in self?.restart() }
        }
        engine.setMusicBase(musicVolume)
        Sound.register(audio: self)
    }

    /// Call once at launch. Loads every sounds.json event (the list is only kept for old callers).
    func prepare(sounds: [SoundName] = [], musicFile: String? = SoundEvent.musicFile) {
        guard !isPrepared else { return }
        isPrepared = true
        var files: [String] = []
        for event in SoundEvent.allCases {
            files += event.spec.files
        }
        // Names outside sounds.json that a game still passes in.
        for sound in sounds where sound.event == nil {
            files.append(sound.file)
        }
        engine.load(effects: files, music: musicFile) { [weak self] in
            Task { @MainActor [weak self] in self?.updateMusic() }
        }
    }

    /// The Sound and Music switches of the settings page.
    func apply(musicOn: Bool, soundOn: Bool) {
        isMusicOn = musicOn
        isSoundOn = soundOn
        if !soundOn {
            engine.stopEffects()
        }
        updateMusic()
    }

    /// Plays one event by name. Unknown names are ignored. Sound only; `Sound.play` adds the haptic.
    func play(_ sound: SoundName, volume: Float = 1) {
        guard let event = sound.event else { return }
        play(event: event, volume: volume)
    }

    /// Plays one event: a random variant (never the same twice), the mix level of sounds.json times `volume`,
    /// `pitch` times the event's random pitch change. Win, fail and unlock duck the music.
    func play(event: SoundEvent, volume: Float = 1, pitch: Float = 1) {
        guard isSoundOn, !isSuspended else { return }
        let spec = event.spec
        guard let file = picker.pick(spec.files, key: event.rawValue) else { return }
        var rate = pitch
        if spec.pitchJitter > 0 {
            rate *= 1 + Float.random(in: -spec.pitchJitter...spec.pitchJitter)
        }
        engine.play(
            file: file, kind: event.rawValue, volume: spec.volume * volume, rate: rate,
            duck: spec.ducksMusic ? spec.seconds : nil
        )
    }

    /// While a full-screen ad is on screen or the app is in the background.
    func suspend() {
        isSuspended = true
        engine.stopEffects()
        engine.setMusic(playing: false)
        engine.pauseEngine()
    }

    func resume() {
        isSuspended = false
        engine.activate()
        updateMusic()
    }

    // MARK: Private

    private func restart() {
        guard !isSuspended else { return }
        engine.activate()
        updateMusic()
    }

    private func updateMusic() {
        let playerHasOwnMusic = AVAudioSession.sharedInstance().secondaryAudioShouldBeSilencedHint
        engine.setMusic(playing: isMusicOn && !isSuspended && !playerHasOwnMusic)
    }
}

/// The engine itself. Every method only enqueues on `queue`; nothing here blocks the caller.
final class SoundEngine: @unchecked Sendable {
    private final class Voice {
        let player = AVAudioPlayerNode()
        let varispeed = AVAudioUnitVarispeed()
        var kind = ""
        var started: TimeInterval = 0
        var ends: TimeInterval = 0
    }

    var onConfigurationChange: (() -> Void)?

    private let queue = DispatchQueue(label: "lv.slurp.audio", qos: .userInitiated)
    private let engine = AVAudioEngine()
    private let effectFormat = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var voices: [Voice] = []
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private let musicNode = AVAudioPlayerNode()
    private var musicBuffer: AVAudioPCMBuffer?
    private var isMusicScheduled = false
    private var isGraphReady = false
    private var wantsMusic = false
    private var musicBase: Float = SoundSpec.musicVolume
    private var duckUntil: TimeInterval = 0
    private var rampToken = 0
    private var configObserver: NSObjectProtocol?

    init() {
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self] _ in
            self?.onConfigurationChange?()
        }
    }

    private static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    // MARK: Loading

    func load(effects: [String], music: String?, done: @escaping () -> Void) {
        queue.async { [self] in
            activateSession()
            for file in effects where buffers[file] == nil {
                guard let url = SoundEngine.url(file), let buffer = SoundEngine.read(url) else {
                    #if DEBUG
                    print("[SLURP] audio: missing or unreadable \(file)")
                    #endif
                    continue
                }
                buffers[file] = convert(buffer)
            }
            if let music = music, let url = SoundEngine.url(music) {
                musicBuffer = SoundEngine.read(url, maxFrames: SoundSpec.musicLoopFrames)
            }
            buildGraph()
            startEngine()
            done()
        }
    }

    private func buildGraph() {
        guard !isGraphReady, let effectFormat = effectFormat else { return }
        for _ in 0..<SoundSpec.maxVoices {
            let voice = Voice()
            engine.attach(voice.player)
            engine.attach(voice.varispeed)
            engine.connect(voice.player, to: voice.varispeed, format: effectFormat)
            engine.connect(voice.varispeed, to: engine.mainMixerNode, format: effectFormat)
            voices.append(voice)
        }
        engine.attach(musicNode)
        let musicFormat = musicBuffer?.format ?? effectFormat
        engine.connect(musicNode, to: engine.mainMixerNode, format: musicFormat)
        musicNode.volume = 0
        engine.prepare()
        isGraphReady = true
    }

    // MARK: Engine and session

    func activate() {
        queue.async { [self] in
            activateSession()
            startEngine()
        }
    }

    func pauseEngine() {
        queue.async { [self] in
            guard isGraphReady else { return }
            engine.pause()
        }
    }

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [])
        try? session.setActive(true, options: [])
    }

    /// Starts the engine if it is not running (after load, an interruption, a route change or a pause).
    @discardableResult
    private func startEngine() -> Bool {
        guard isGraphReady else { return false }
        if engine.isRunning { return true }
        // A stopped engine drops what was scheduled on its nodes.
        for voice in voices {
            voice.player.stop()
            voice.ends = 0
        }
        musicNode.stop()
        isMusicScheduled = false
        do {
            try engine.start()
        } catch {
            #if DEBUG
            print("[SLURP] audio: engine did not start: \(error)")
            #endif
            return false
        }
        applyMusic(fade: true)
        return true
    }

    // MARK: Effects

    func play(file: String, kind: String, volume: Float, rate: Float, duck: Double?) {
        queue.async { [self] in
            guard let buffer = buffers[file], startEngine() else { return }
            let now = SoundEngine.now
            let voice = pickVoice(kind: kind, now: now)
            voice.player.stop()
            voice.varispeed.rate = max(0.25, min(4, rate))
            voice.player.volume = volume
            voice.player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
            voice.player.play()
            voice.kind = kind
            voice.started = now
            voice.ends = now + Double(buffer.frameLength) / buffer.format.sampleRate / Double(voice.varispeed.rate)
            if let duck = duck {
                duckMusic(for: duck, now: now)
            }
        }
    }

    func stopEffects() {
        queue.async { [self] in
            for voice in voices {
                voice.player.stop()
                voice.ends = 0
            }
        }
    }

    /// A free voice; else the oldest of the same kind when 3 of it already play; else the oldest of all.
    private func pickVoice(kind: String, now: TimeInterval) -> Voice {
        let busySame = voices.filter { $0.kind == kind && $0.ends > now }
        if busySame.count >= SoundSpec.maxSameKind, let oldest = busySame.min(by: { $0.started < $1.started }) {
            return oldest
        }
        if let free = voices.first(where: { $0.ends <= now }) {
            return free
        }
        return voices.min(by: { $0.started < $1.started }) ?? voices[0]
    }

    // MARK: Music

    func setMusic(playing: Bool) {
        queue.async { [self] in
            guard wantsMusic != playing else { return }
            wantsMusic = playing
            applyMusic(fade: true)
        }
    }

    func setMusicBase(_ volume: Float) {
        queue.async { [self] in
            musicBase = volume
            if wantsMusic, musicNode.isPlaying {
                ramp(to: musicLevel(now: SoundEngine.now), over: 0.15)
            }
        }
    }

    private func applyMusic(fade: Bool) {
        guard isGraphReady, engine.isRunning, let buffer = musicBuffer else { return }
        if wantsMusic {
            if !isMusicScheduled {
                musicNode.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
                isMusicScheduled = true
            }
            if !musicNode.isPlaying {
                musicNode.volume = 0
                musicNode.play()
            }
            ramp(to: musicLevel(now: SoundEngine.now), over: fade ? SoundSpec.musicFadeIn : 0.05)
        } else if musicNode.isPlaying {
            ramp(to: 0, over: 0.25) { [self] in
                if !wantsMusic { musicNode.pause() }
            }
        }
    }

    private func musicLevel(now: TimeInterval) -> Float {
        now < duckUntil ? musicBase * SoundSpec.duckGain : musicBase
    }

    private func duckMusic(for seconds: Double, now: TimeInterval) {
        duckUntil = max(duckUntil, now + seconds)
        guard wantsMusic, musicNode.isPlaying else { return }
        ramp(to: musicLevel(now: now), over: 0.08)
        let until = duckUntil
        queue.asyncAfter(deadline: .now() + (until - now)) { [self] in
            guard duckUntil == until, wantsMusic, musicNode.isPlaying else { return }
            ramp(to: musicLevel(now: SoundEngine.now), over: 0.4)
        }
    }

    /// Volume ramp in 30 steps per second; a newer ramp cancels an older one. Runs on `queue`.
    private func ramp(to target: Float, over seconds: Double, then: (() -> Void)? = nil) {
        rampToken += 1
        let token = rampToken
        let start = musicNode.volume
        let steps = max(1, Int(seconds * 30))
        for step in 1...steps {
            queue.asyncAfter(deadline: .now() + seconds * Double(step) / Double(steps)) { [self] in
                guard token == rampToken else { return }
                musicNode.volume = start + (target - start) * Float(step) / Float(steps)
                if step == steps { then?() }
            }
        }
    }

    // MARK: Files

    private static let extensions = ["m4a", "caf", "wav", "mp3"]

    static func url(_ name: String) -> URL? {
        for ext in extensions {
            if let url = Bundle.main.url(forResource: name, withExtension: ext) { return url }
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "audio") { return url }
        }
        return nil
    }

    static func read(_ url: URL, maxFrames: Int64? = nil) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let length = min(file.length, maxFrames ?? file.length)
        guard length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(length)) else {
            return nil
        }
        do {
            try file.read(into: buffer, frameCount: AVAudioFrameCount(length))
        } catch {
            return nil
        }
        return buffer
    }

    /// Effects play through mono 44.1 kHz voices; anything else is converted once at load.
    private func convert(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let target = effectFormat else { return nil }
        if buffer.format == target { return buffer }
        guard let converter = AVAudioConverter(from: buffer.format, to: target) else { return nil }
        let ratio = target.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return nil }
        var isFed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if isFed {
                inputStatus.pointee = .endOfStream
                return nil
            }
            isFed = true
            inputStatus.pointee = .haveData
            return buffer
        }
        return status == .error ? nil : output
    }
}
