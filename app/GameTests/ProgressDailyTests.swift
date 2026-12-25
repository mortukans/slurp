import XCTest

/// Daily Bowl: streak across midnight and time zones, the 7-day reward, and the date-seeded board.
@MainActor
final class ProgressDailyTests: XCTestCase {

    func testStreakAcrossMidnight() {
        let clock = ProgressTestClock("2026-12-21 23:59")
        let model = ProgressTestKit.model(clock)
        XCTAssertFalse(model.isDailyDone)
        let first = model.recordDailyWin(stars: 3, hard: false)
        XCTAssertEqual(first.streak, 1)
        XCTAssertEqual(first.coins, 10 + 15 + 30)
        XCTAssertTrue(model.isDailyDone)

        // Two minutes later it is a new day: a new bowl, and the streak goes on.
        clock.advance(hours: 2.0 / 60)
        model.refreshDay()
        XCTAssertFalse(model.isDailyDone)
        XCTAssertEqual(model.dailyStreak, 1, "yesterday was solved, so the streak still shows")
        XCTAssertEqual(model.recordDailyWin(stars: 1, hard: true).streak, 2)

        // Same day again pays the replay amount and does not count.
        let again = model.recordDailyWin(stars: 3, hard: false)
        XCTAssertFalse(again.isFirstWin)
        XCTAssertEqual(again.coins, 5)
        XCTAssertEqual(again.streak, 2)

        // A missed day breaks it.
        clock.set("2026-12-24 12:00")
        model.refreshDay()
        XCTAssertEqual(model.dailyStreak, 0)
        XCTAssertEqual(model.bestDailyStreak, 2)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 1)
        XCTAssertEqual(model.bestDailyStreak, 2)
    }

    /// C01-12: opened at 23:55, emptied at 00:05: it counts for the day of the bowl and the new bowl is still open.
    func testBowlFinishedAfterMidnightCountsForItsOwnDay() {
        let clock = ProgressTestClock("2026-12-20 12:00")
        let model = ProgressTestKit.model(clock)
        model.beginPlay(.daily, level: 0)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 1)
        clock.set("2026-12-21 23:55")
        model.refreshDay()
        model.beginPlay(.daily, level: 0)
        clock.set("2026-12-22 00:05")
        model.refreshDay()
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 2)
        XCTAssertFalse(model.isDailyDone, "the bowl of the 22nd is still to play")
        model.beginPlay(.daily, level: 0)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 3)
        XCTAssertTrue(model.isDailyDone)
    }

    /// The game slept for two days with a Daily Bowl on pause: that win must not use up today's bowl.
    func testBowlFinishedDaysLaterLeavesTodaysBowlOpen() {
        let clock = ProgressTestClock("2026-12-20 12:00")
        let model = ProgressTestKit.model(clock)
        model.beginPlay(.daily, level: 0)
        clock.set("2026-12-22 09:00")
        model.refreshDay()
        XCTAssertTrue(model.recordDailyWin(stars: 3, hard: false).isFirstWin)
        XCTAssertEqual(model.dailyWeek.count, 7)
        XCTAssertFalse(model.isDailyDone, "the bowl of the 22nd is still to play")
        model.beginPlay(.daily, level: 0)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 1, "the 21st was missed")
        XCTAssertTrue(model.isDailyDone)
    }

    func testStreakFollowsTheLocalCalendarAcrossTimeZones() {
        // Solved late evening in Riga (UTC+2), then the player flies to New York (UTC-5).
        let clock = ProgressTestClock("2026-12-21 23:30", zone: "Europe/Riga")
        let model = ProgressTestKit.model(clock)
        XCTAssertEqual(model.daily.dayKey, "2026-12-21")
        _ = model.recordDailyWin(stars: 3, hard: false)

        // 7 hours later it is 06:30 on the 22nd in Riga but still 23:30 on the 21st in New York.
        clock.advance(hours: 7)
        clock.timeZone = TimeZone(identifier: "America/New_York")!
        model.refreshDay()
        XCTAssertEqual(model.daily.dayKey, "2026-12-21")
        XCTAssertTrue(model.isDailyDone, "the same local day: no second bowl")

        // Next morning in New York: the 22nd, the streak goes on.
        clock.advance(hours: 14)
        model.refreshDay()
        XCTAssertEqual(model.daily.dayKey, "2026-12-22")
        XCTAssertFalse(model.isDailyDone)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 2)

        // Flying back east skips no day in the calendar, the 23rd in Riga follows the 22nd.
        clock.timeZone = TimeZone(identifier: "Europe/Riga")!
        clock.set("2026-12-23 09:00")
        model.refreshDay()
        XCTAssertEqual(model.dailyStreak, 2)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 3)
    }

    func testEverySeventhDayPays200CoinsAndChopsticks() {
        let clock = ProgressTestClock("2026-12-01 12:00")
        let model = ProgressTestKit.model(clock)
        var bonuses: [Int] = []
        for day in 1...14 {
            clock.set(String(format: "2026-12-%02d 12:00", day))
            let win = model.recordDailyWin(stars: 3, hard: false)
            XCTAssertEqual(win.streak, day)
            if win.streakBonusCoins > 0 { bonuses.append(day) }
        }
        XCTAssertEqual(bonuses, [7, 14])
        XCTAssertEqual(model.helperCount(.sticks), 1 + 2)
        XCTAssertEqual(model.coins, 150 + 14 * 55 + 2 * 200)
    }

    func testClockSetBackDoesNotReopenAnOldDay() {
        let clock = ProgressTestClock("2026-12-22 12:00")
        let model = ProgressTestKit.model(clock)
        _ = model.recordDailyWin(stars: 3, hard: false)
        clock.set("2026-12-20 12:00")
        model.refreshDay()
        XCTAssertTrue(model.isDailyDone)
        let coins = model.coins
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).coins, 5)
        XCTAssertEqual(model.coins, coins + 5)
    }

    /// A clock that was months ahead once must not shut the gift, the pass coins, the hints and the Daily Bowl until then.
    func testClockOnceFarAheadIsRepaired() {
        let clock = ProgressTestClock("2026-12-21 12:00")
        let model = ProgressTestKit.model(clock)
        model.setEntitlements(pass: true, removeAds: false)
        _ = model.recordDailyWin(stars: 3, hard: false)
        clock.set("2026-12-22 12:00")
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 2)

        clock.set("2027-03-22 12:00")
        model.refreshDay()
        XCTAssertNotNil(model.claimGift(twice: false))
        _ = model.recordDailyWin(stars: 3, hard: false)
        for _ in 0..<3 { XCTAssertEqual(model.useHelper(.hint, level: 20), .passFree) }

        clock.set("2026-12-22 13:00")
        model.refreshDay()
        XCTAssertFalse(model.isGiftReady, "today counts as taken")
        XCTAssertTrue(model.isDailyDone, "today's bowl was solved")
        XCTAssertEqual(model.dailyStreak, 2, "the streak of the real days")

        clock.set("2026-12-23 09:00")
        XCTAssertEqual(model.refreshDay(), 50, "pass coins come again")
        XCTAssertTrue(model.isGiftReady)
        XCTAssertFalse(model.isDailyDone)
        XCTAssertEqual(model.freeHintsLeft, 3)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 3)
    }

    /// The phone came up with a date long ago (flat battery, wrong date set by hand) and the game was opened then:
    /// the real nights and the streak must be back with the right date, and that day must pay nothing twice.
    func testClockOnceFarBackKeepsTheRealStreak() {
        let clock = ProgressTestClock("2026-12-18 12:00")
        let folder = ProgressTestKit.folder()
        var model = ProgressTestKit.model(clock, folder: folder)
        model.setEntitlements(pass: true, removeAds: false)
        for day in 18...25 {
            clock.set("2026-12-\(day) 12:00")
            model.refreshDay()
            XCTAssertNotNil(model.claimGift(twice: false))
            XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, day - 17)
        }
        for _ in 0..<3 { XCTAssertEqual(model.useHelper(.hint, level: 20), .passFree) }
        let coins = model.coins

        clock.set("2025-01-01 00:10")
        model = ProgressTestKit.model(clock, folder: folder)
        model.refreshDay()
        XCTAssertFalse(model.isGiftReady)
        XCTAssertEqual(model.freeHintsLeft, 0)

        clock.set("2026-12-25 13:00")
        model = ProgressTestKit.model(clock, folder: folder)
        model.refreshDay()
        XCTAssertEqual(model.dailyStreak, 8, "the real streak is back")
        XCTAssertTrue(model.isDailyDone, "today's bowl was solved")
        XCTAssertFalse(model.isGiftReady, "today's gift was taken")
        XCTAssertEqual(model.freeHintsLeft, 0, "today's free hints were used")
        XCTAssertEqual(model.coins, coins, "nothing was paid twice")

        clock.set("2026-12-26 09:00")
        XCTAssertEqual(model.refreshDay(), 50)
        XCTAssertTrue(model.isGiftReady)
        XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, 9)
    }

    /// The day solved with the clock ahead comes round for real: the streak built since then goes on.
    func testDaySolvedAheadDoesNotBreakTheStreakWhenItComes() {
        let clock = ProgressTestClock("2026-12-01 12:00")
        let model = ProgressTestKit.model(clock)
        clock.set("2026-12-20 12:00")
        model.refreshDay()
        _ = model.recordDailyWin(stars: 3, hard: false)
        clock.set("2026-12-01 13:00")
        model.refreshDay()
        for day in 1...19 {
            clock.set(String(format: "2026-12-%02d 14:00", day))
            model.refreshDay()
            XCTAssertEqual(model.recordDailyWin(stars: 3, hard: false).streak, day)
        }
        clock.set("2026-12-20 09:00")
        model.refreshDay()
        XCTAssertTrue(model.isDailyDone, "solved already, with the clock ahead")
        XCTAssertEqual(model.dailyStreak, 20)
    }

    func testWeekRowAndCountdown() {
        // 2026-12-23 is a Wednesday.
        let clock = ProgressTestClock("2026-12-22 12:00")
        let model = ProgressTestKit.model(clock)
        _ = model.recordDailyWin(stars: 3, hard: false)
        clock.set("2026-12-23 22:30")
        model.refreshDay()
        let week = model.dailyWeek
        XCTAssertEqual(week.map(\.dayOfMonth), [21, 22, 23, 24, 25, 26, 27])
        XCTAssertEqual(week.map(\.isDone), [false, true, false, false, false, false, false])
        XCTAssertEqual(week.firstIndex { $0.isToday }, 2)
        XCTAssertEqual(model.minutesToNextDaily, 90)
    }

    func testDailySeedIsTheLocalDate() {
        let morning = ProgressTestClock("2026-12-22 00:05")
        let evening = ProgressTestClock("2026-12-22 23:55")
        let first = ProgressTestKit.model(morning).daily
        let second = ProgressTestKit.model(evening).daily
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.seed, 20_261_222)
        XCTAssertEqual(first.year, 2026)
        XCTAssertEqual(first.month, 12)
        XCTAssertEqual(first.day, 22)
        XCTAssertEqual(first.picture, 22)
        XCTAssertEqual(first.world, 2 % 6 + 1, "Tuesday: Date.getDay() = 2")
        let next = ProgressTestKit.model(ProgressTestClock("2026-12-23 00:00")).daily
        XCTAssertNotEqual(next.seed, first.seed)
    }

    func testDailyBoardIsTheSameForEveryoneOnADay() async throws {
        let factory = try BoardFactory(bundle: Bundle(for: ProgressDailyTests.self))
        let morning = ProgressTestKit.model(ProgressTestClock("2026-12-22 00:05"))
        let evening = ProgressTestKit.model(ProgressTestClock("2026-12-22 23:55"))
        // The same calendar date in another time zone gets the same board.
        let tokyo = ProgressTestKit.model(ProgressTestClock("2026-12-22 08:00", zone: "Asia/Tokyo"))
        let a = try await morning.dailyBoard(factory: factory)
        let b = try await evening.dailyBoard(factory: factory)
        let c = try await tokyo.dailyBoard(factory: factory)
        let direct = try await factory.daily(year: 2026, month: 12, day: 22)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a, c)
        XCTAssertEqual(a, direct)
        let other = try await ProgressTestKit.model(ProgressTestClock("2026-12-23 12:00")).dailyBoard(factory: factory)
        XCTAssertNotEqual(a, other)
        print("[SLURP] progress: daily board 2026-12-22 identical at 00:05, 23:55 and in Tokyo (\(a.noodles.count) noodles)")
    }

    func testMidnightBoardsFollowTheRunSeed() async throws {
        let factory = try BoardFactory(bundle: Bundle(for: ProgressDailyTests.self))
        let clock = ProgressTestClock("2026-12-22 21:00")
        let model = ProgressTestKit.model(clock)
        for level in 1...10 {
            _ = model.recordJourneyWin(level: level, stars: 3, hard: false)
        }
        XCTAssertTrue(model.startMidnightRun(seed: 77))
        let first = try await model.midnightBoard(factory: factory)
        let expected = try await factory.midnight(emptied: 0, seed: 77)
        XCTAssertEqual(first, expected)
        model.midnightBowlEmptied(heartsLeft: 3)
        let second = try await model.midnightBoard(factory: factory)
        let expectedSecond = try await factory.midnight(emptied: 1, seed: 77)
        XCTAssertEqual(second, expectedSecond)
        XCTAssertEqual(ProgressModel.clockSeed(Date(timeIntervalSince1970: 1_766_400_000.123)) & 0xF000_0000, 0)
    }
}
