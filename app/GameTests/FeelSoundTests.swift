import XCTest

/// The sound + haptic event table (SoundCatalog.swift) against sounds.json, the variant picker and the
/// haptic limiter. sounds.json and the m4a files are read from the source folder (the simulator sees it).
final class FeelSoundTests: XCTestCase {
    private struct File: Decodable {
        let sounds: [Entry]
    }

    private struct Entry: Decodable {
        let name: String
        let m4a: String
        let seconds: Double
        let group: String
        let volume: Double
        let haptic: String
        let variants: [Variant]?
    }

    private struct Variant: Decodable {
        let m4a: String
    }

    private static let audioFolder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Resources/audio")

    private func entries() throws -> [Entry] {
        let data = try Data(contentsOf: FeelSoundTests.audioFolder.appendingPathComponent("sounds.json"))
        return try JSONDecoder().decode(File.self, from: data).sounds
    }

    // MARK: Event mapping

    func testEveryJsonEventHasAnEnumCase() throws {
        let names = try entries().map(\.name).filter { $0 != SoundEvent.musicFile }
        XCTAssertEqual(Set(names), Set(SoundEvent.allCases.map(\.rawValue)))
        XCTAssertEqual(names.count, SoundEvent.allCases.count)
        XCTAssertTrue(try entries().contains { $0.name == SoundEvent.musicFile })
    }

    func testTableMatchesJson() throws {
        for entry in try entries() where entry.name != SoundEvent.musicFile {
            let event = try XCTUnwrap(SoundEvent(rawValue: entry.name))
            let spec = try XCTUnwrap(SoundSpec.table[event], entry.name)
            let jsonFiles = (entry.variants?.map(\.m4a) ?? [entry.m4a]).map { ($0 as NSString).deletingPathExtension }
            XCTAssertEqual(spec.files, jsonFiles, entry.name)
            XCTAssertEqual(Double(spec.volume), entry.volume, accuracy: 0.0001, entry.name)
            XCTAssertEqual(spec.group.rawValue, entry.group, entry.name)
            XCTAssertEqual(spec.seconds, entry.seconds, accuracy: 0.001, entry.name)
        }
        let music = try XCTUnwrap(try entries().first { $0.name == SoundEvent.musicFile })
        XCTAssertEqual(Double(SoundSpec.musicVolume), music.volume, accuracy: 0.0001)
    }

    func testEveryFileIsInTheBundleFolder() throws {
        let fm = FileManager.default
        var files = SoundEvent.allCases.flatMap { $0.spec.files }
        files.append(SoundEvent.musicFile)
        for file in files {
            let path = FeelSoundTests.audioFolder.appendingPathComponent(file + ".m4a").path
            XCTAssertTrue(fm.fileExists(atPath: path), file)
        }
    }

    func testHaptics() throws {
        // 06-EFFECTS: slurp light, bump medium, ice soft, topping light, button selection, win success, fail error.
        XCTAssertEqual(SoundEvent.slurpShort.spec.haptic, .light)
        XCTAssertEqual(SoundEvent.slurpLong.spec.haptic, .light)
        XCTAssertEqual(SoundEvent.bonk.spec.haptic, .medium)
        XCTAssertEqual(SoundEvent.iceCrack.spec.haptic, .soft)
        XCTAssertEqual(SoundEvent.toppingPop.spec.haptic, .light)
        XCTAssertEqual(SoundEvent.button.spec.haptic, .selection)
        XCTAssertEqual(SoundEvent.win.spec.haptic, .success)
        XCTAssertEqual(SoundEvent.fail.spec.haptic, .error)
        XCTAssertEqual(SoundEvent.brothDrop.spec.haptic, .none)
        // The rest follow sounds.json, e.g. "UIImpactFeedbackGenerator(.rigid)" -> rigid.
        let fromDoc: Set<SoundEvent> = [.slurpShort, .slurpLong, .bonk, .iceCrack, .toppingPop, .button, .win, .fail]
        for entry in try entries() where entry.name != SoundEvent.musicFile {
            let event = try XCTUnwrap(SoundEvent(rawValue: entry.name))
            guard !fromDoc.contains(event) else { continue }
            let kind = event.spec.haptic.rawValue
            XCTAssertTrue(entry.haptic.contains("(.\(kind))") || (kind == "none" && entry.haptic == "none"), entry.name)
        }
    }

    func testPitchJitterOnlyOnBoardEffects() {
        let tuned: [SoundEvent] = [.combo1, .combo2, .combo3, .combo4, .combo5, .star1, .star2, .star3, .coin, .win, .fail, .unlock, .hint]
        for event in tuned {
            XCTAssertEqual(event.spec.pitchJitter, 0, event.rawValue)
        }
        XCTAssertEqual(SoundEvent.slurpShort.spec.pitchJitter, 0.03, accuracy: 0.0001)
        XCTAssertEqual(SoundEvent.bonk.spec.pitchJitter, 0.03, accuracy: 0.0001)
    }

    func testDucking() {
        let ducking = SoundEvent.allCases.filter { $0.spec.ducksMusic }
        XCTAssertEqual(Set(ducking), [.win, .fail, .unlock])
        XCTAssertEqual(Double(SoundSpec.duckGain), 0.398, accuracy: 0.001)
    }

    func testComboAndSlurpMapping() {
        XCTAssertEqual(SoundEvent.combo(0), .combo1)
        XCTAssertEqual(SoundEvent.combo(1), .combo1)
        XCTAssertEqual(SoundEvent.combo(3), .combo3)
        XCTAssertEqual(SoundEvent.combo(5), .combo5)
        XCTAssertEqual(SoundEvent.combo(12), .combo5)
        XCTAssertEqual(SoundEvent.slurp(cells: 2), .slurpShort)
        XCTAssertEqual(SoundEvent.slurp(cells: 5), .slurpShort)
        XCTAssertEqual(SoundEvent.slurp(cells: 6), .slurpLong)
        XCTAssertEqual(SoundSpec.comboPitch(1), 1, accuracy: 0.0001)
        XCTAssertEqual(SoundSpec.comboPitch(2), 1.06, accuracy: 0.0001)
        XCTAssertEqual(SoundSpec.comboPitch(5), 1.24, accuracy: 0.0001)
        XCTAssertEqual(SoundSpec.comboPitch(9), 1.24, accuracy: 0.0001)
    }

    // MARK: Variant picker

    func testPickerNeverRepeats() {
        var picker = VariantPicker()
        let files = ["a_1", "a_2", "a_3", "a_4"]
        var previous: String?
        for _ in 0..<500 {
            let file = picker.pick(files, key: "a")
            XCTAssertNotNil(file)
            XCTAssertNotEqual(file, previous)
            previous = file
        }
    }

    func testPickerMovesOnWhenRandomRepeats() {
        var picker = VariantPicker()
        let files = ["b_1", "b_2", "b_3"]
        XCTAssertEqual(picker.pick(files, key: "b", random: { _ in 1 }), "b_2")
        XCTAssertEqual(picker.pick(files, key: "b", random: { _ in 1 }), "b_3")
        XCTAssertEqual(picker.pick(files, key: "b", random: { _ in 2 }), "b_1")
        XCTAssertEqual(picker.pick(files, key: "b", random: { _ in 0 }), "b_2")
    }

    func testPickerUsesEveryVariant() {
        var picker = VariantPicker()
        let files = SoundEvent.slurpShort.spec.files
        var seen = Set<String>()
        for _ in 0..<400 {
            if let file = picker.pick(files, key: "slurp") { seen.insert(file) }
        }
        XCTAssertEqual(seen, Set(files))
    }

    func testPickerKeysAreSeparateAndSingleFileRepeats() {
        var picker = VariantPicker()
        XCTAssertEqual(picker.pick(["x_1", "x_2"], key: "x", random: { _ in 0 }), "x_1")
        XCTAssertEqual(picker.pick(["y_1", "y_2"], key: "y", random: { _ in 0 }), "y_1")
        XCTAssertEqual(picker.pick(["win"], key: "win"), "win")
        XCTAssertEqual(picker.pick(["win"], key: "win"), "win")
        XCTAssertNil(picker.pick([], key: "none"))
    }

    // MARK: Haptic limiter

    func testHapticLimiterAllowsEightPerSecond() {
        var limiter = HapticLimiter()
        var allowed = 0
        for index in 0..<20 {
            if limiter.allow(at: 10 + Double(index) * 0.01) { allowed += 1 }
        }
        XCTAssertEqual(allowed, 8)
        XCTAssertFalse(limiter.allow(at: 10.5))
        XCTAssertTrue(limiter.allow(at: 11.0))
    }

    func testHapticLimiterSteadyRate() {
        var limiter = HapticLimiter()
        var allowed = 0
        for index in 0..<100 {   // one every 100 ms for 10 s
            if limiter.allow(at: Double(index) * 0.1) { allowed += 1 }
        }
        XCTAssertGreaterThanOrEqual(allowed, 79)
        XCTAssertLessThanOrEqual(allowed, 81)
    }
}
