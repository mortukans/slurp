import Combine
import SwiftUI

/// The shell's one door to game progress. It wraps the progress agent's `ProgressModel` (app/Game/Progress) and
/// turns its values into what the screens take (MapState, RimItem, DailyBowlDay ...). No rules live here.
@MainActor
final class ShellProgress: ObservableObject {
    typealias Helper = ProgressHelper

    let services: GameServices
    let model: ProgressModel
    /// The 300 journey levels, read once.
    let levels: [SlurpLevel]
    private let hardLevels: Set<Int>
    private let paintingOfLevel: [Int: Int]
    private var watchers: Set<AnyCancellable> = []
    /// One line the shell shows as a toast and then clears.
    @Published var notice: String?

    init(services: GameServices) {
        self.services = services
        model = ProgressModel(
            save: services.save,
            numbers: ProgressNumbers(economy: services.config.values.economy, ads: services.config.values.ads),
            analytics: services.analytics
        )
        let loaded = (try? LevelStore<SlurpLevel>())?.levels ?? []
        levels = loaded
        var hard = Set<Int>()
        var paintings: [Int: Int] = [:]
        for (index, level) in loaded.enumerated() {
            if level.hard { hard.insert(index + 1) }
            paintings[index + 1] = level.picture
        }
        hardLevels = hard
        paintingOfLevel = paintings

        services.notifications.title = L("notify.title")
        services.notifications.body = L("notify.body")

        // ProgressModel is @Observable (views track it directly); the Store is an ObservableObject.
        services.store.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &watchers)
        // B-028: the hosted config arrives after launch (GameServices.start); its economy applies at once.
        services.config.$values
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] values in
                self?.model.setNumbers(ProgressNumbers(economy: values.economy, ads: values.ads))
            }
            .store(in: &watchers)
        // The reminder switch can go off by itself (notifications switched off in the iPhone Settings).
        services.save.$data
            .map { $0.settings.reminderOn }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &watchers)
        services.store.$entitlements
            .removeDuplicates()
            .sink { [weak self] owned in
                self?.model.setEntitlements(pass: owned.hasPassPerks, removeAds: owned.hasRemoveAds)
            }
            .store(in: &watchers)
    }

    static func make(services: GameServices, seeded: Bool) -> ShellProgress {
        let progress = ShellProgress(services: services)
        if seeded { progress.seedForScreenshots() }
        return progress
    }

    // MARK: Reading

    var numbers: ProgressNumbers { model.numbers }
    var coins: Int { model.coins }
    var tutorialStep: Int? { model.tutorialStep }
    var currentLevel: Int { model.currentLevel }
    var playLevel: Int { model.playLevel }
    var world: Int { model.currentWorld }
    var hatOrNil: String? { model.hatInPlay == "none" ? nil : model.hatInPlay }

    func level(_ number: Int) -> SlurpLevel? {
        guard levels.indices.contains(number - 1) else { return nil }
        return levels[number - 1]
    }

    func isHard(_ number: Int) -> Bool { hardLevels.contains(number) }
    func painting(_ number: Int) -> Int { paintingOfLevel[number] ?? SlurpPaintings.defaultIndex(forLevel: number) }

    var mapState: MapState {
        MapState(
            currentLevel: model.currentLevel,
            coins: model.coins,
            totalStars: model.totalStars,
            levelStars: model.levelStars,
            hardLevels: hardLevels.isEmpty ? nil : hardLevels,
            paintings: paintingOfLevel,
            giftWaiting: model.isGiftReady,
            dailyWaiting: !model.isDailyDone,
            showsNoAds: !model.hasNoForcedAds,
            hat: hatOrNil
        )
    }

    /// Launch, foreground and once a minute. Returns the pass holder's coins paid now (0 if none).
    func refreshDay() -> Int { model.refreshDay() }

    // MARK: Helpers

    func count(_ helper: Helper) -> Int { model.helperBadge(helper) }
    func owned(_ helper: Helper) -> Int { model.helperCount(helper) }
    func price(_ helper: Helper) -> Int { model.price(of: helper) }

    var helperState: PlayHelperState {
        PlayHelperState(hint: count(.hint), sticks: count(.sticks), peek: count(.peek))
    }

    // MARK: Collection

    var paintings: [PaintingItem] { PaintingItem.all(foundCount: model.paintingsFound) }

    var rims: [RimItem] {
        let names = Dictionary(RimItem.catalogue.map { ($0.id, L("rim.\($0.id)")) }, uniquingKeysWith: { first, _ in first })
        let auto = RimItem(id: "auto", name: L("album.auto"), state: skinState(.rim, "auto"),
                           image: "bowl_\(ScrPlace.rim(world))_full")
        return [auto] + model.rims.filter { $0.id != "auto" }.map { rim in
            RimItem(id: rim.id, name: names[rim.id] ?? rim.id, state: skinState(.rim, rim.id), image: "bowl_\(rim.id)_full")
        }
    }

    var hats: [HatItem] {
        model.hats.map { HatItem(id: $0.id, state: skinState(.hat, $0.id)) }
    }

    private func skinState(_ kind: ProgressSkinKind, _ id: String) -> BowlSkinState {
        switch model.skinState(kind, id: id) {
        case .inUse: return .inUse
        case .owned: return .owned
        case .price(let price): return .price(price)
        case .level(let level): return .level(level)
        case .passOnly: return .passOnly
        }
    }

    // MARK: Kitchen

    var kitchenPlaced: Int { model.kitchenPlaced }
    var kitchenStarsToSpend: Int { model.kitchenStarsLeft }

    var kitchenStarsMissing: Int {
        guard let next = model.nextKitchenItem else { return 0 }
        return max(0, next.stars - model.kitchenStarsLeft)
    }

    // MARK: Settings

    var settingsValues: SlurpSettingsValues {
        let settings = services.save.data.settings
        return SlurpSettingsValues(
            sound: settings.soundOn,
            music: settings.musicOn,
            haptics: settings.hapticsOn,
            guideLine: model.showsGuideLine,
            screenShake: model.shakesScreen,
            reminder: settings.reminderOn
        )
    }

    func apply(_ values: SlurpSettingsValues) {
        let old = settingsValues
        if values.sound != old.sound || values.music != old.music || values.haptics != old.haptics {
            services.save.update { data in
                data.settings.soundOn = values.sound
                data.settings.musicOn = values.music
                data.settings.hapticsOn = values.haptics
            }
        }
        if values.guideLine != old.guideLine { model.setGuideLine(values.guideLine) }
        if values.screenShake != old.screenShake { model.setScreenShake(values.screenShake) }
        if values.reminder != old.reminder {
            if values.reminder {
                let notifications = services.notifications
                Task { [weak self] in
                    let isAllowed = await notifications.turnOn()
                    guard let self = self else { return }
                    if !isAllowed { self.notice = L("notify.denied") }
                    self.objectWillChange.send()
                }
            } else {
                services.notifications.turnOff()
            }
        }
        objectWillChange.send()
    }

    // MARK: Daily Bowl and gift

    var dailyWeek: [DailyBowlDay] {
        // Monday first, as ProgressModel.dailyWeek.
        return model.dailyWeek.enumerated().map { index, day in
            DailyBowlDay(id: index, weekday: L("daily.day.\(index % 7 + 1)"), dayOfMonth: day.dayOfMonth, isDone: day.isDone, isToday: day.isToday)
        }
    }

    /// The prototype picks the Daily Bowl's rim by the day of the month.
    var dailyBowlImage: String {
        let place = SlurpPlace(rawValue: model.daily.day % 6 + 1) ?? .lanternRamen
        return "bowl_\(place.rim)_full"
    }

    /// Takes today's gift (twice after the ad). Returns the toast text, nil when it was taken already.
    func takeGift(twice: Bool) -> String? {
        guard let gift = model.claimGift(twice: twice) else { return nil }
        switch gift {
        case .coins(let amount):
            return L("toast.coins", ["n": amount])
        case .helper(let helper, let count):
            return "\(L("play.\(helper.rawValue)")) x\(count)"
        }
    }

    // MARK: Screenshots

    /// For `-preview -screen <name>` only (throw-away save): a player at level 87 with 1240 coins and 7 kitchen
    /// things, like `__game.setSave({onb:true,level:87,coins:1240,decor:7})` in SCREENS.md.
    /// Written into SaveData; ProgressModel reads it back from the save. Kitchen things are placed through the model
    /// (it pays their coins), so the coins are set last.
    func seedForScreenshots() {
        services.save.update { data in
            data.tutorialDone = true
            data.highestLevelFinished = 86
            for level in 1...86 {
                data.stars[level] = level % 7 == 3 ? 2 : 3
            }
        }
        for _ in 0..<7 { _ = model.placeKitchenItem() }
        services.save.update { $0.coins = 1240 }
    }

    #if DEBUG
    /// `-liveseed N` (ShellLaunch, DEBUG only): levels 1...N finished with 3 stars, tutorial done, once.
    func seedLiveForReview(level: Int) {
        guard services.save.data.highestLevelFinished < level else { return }
        services.save.update { data in
            data.tutorialDone = true
            data.highestLevelFinished = level
            for done in 1...level { data.stars[done] = 3 }
        }
    }
    #endif
}

extension ProgressHelper {
    var screenKind: ScreenHelperKind {
        switch self {
        case .hint: return .hint
        case .sticks: return .sticks
        case .peek: return .peek
        }
    }

    init(_ helper: PlayHelper) {
        switch helper {
        case .hint: self = .hint
        case .sticks: self = .sticks
        case .peek: self = .peek
        }
    }

    init(_ kind: ScreenHelperKind) {
        switch kind {
        case .hint: self = .hint
        case .sticks: self = .sticks
        case .peek: self = .peek
        }
    }
}
