import XCTest

/// Runs levels/test-vectors.json against the Swift engine. Every single move must give the same events and the same state
/// as the JavaScript engine. If one of these fails, the Swift side is wrong, never the vectors.
final class SlurpEngineTests: XCTestCase {
    private struct Vectors: Decodable {
        let cases: [Case]
        let solutions: [Solution]
    }

    private struct Case: Decodable {
        let rule: String
        let level: Int
        let before: SlurpState
        let move: Move
        let events: [Event]
        let after: SlurpState
    }

    private struct Move: Decodable {
        let type: String
        let i: Int?
        let end: Int?
        let hearts: Int?
    }

    private struct Solution: Decodable {
        let level: Int
        let moves: [SlurpMove]
    }

    /// The JavaScript event with all its optional fields.
    private struct Event: Decodable, Equatable {
        var type: String
        var i: Int?
        var end: Int?
        var with: Int?
        var who: Int?
        var by: String?
        var id: Int?
        var cell: Int?
        var steps: Int?
        var cloche: Int?
        var topping: Int?
        var left: Int?

        init(_ event: SlurpEvent) {
            type = ""
            switch event {
            case .covered(let noodle, let cloche):
                type = "covered"; i = noodle; self.cloche = cloche
            case .frozen(let noodle, let left):
                type = "frozen"; i = noodle; self.left = left
            case .bonk(let tapped, let who, let end, let blocker):
                type = "bonk"; i = tapped; self.who = who; self.end = end
                by = blocker.kind.rawValue; id = blocker.id; cell = blocker.cell; steps = blocker.steps
            case .slurp(let noodle, let end, let with):
                type = "slurp"; i = noodle; self.end = end; self.with = with
            case .pluck(let noodle):
                type = "pluck"; i = noodle
            case .pop(let topping):
                type = "pop"; self.topping = topping
            case .lift(let cloche):
                type = "lift"; self.cloche = cloche
            case .thaw(let noodle):
                type = "thaw"; i = noodle
            case .burn(let noodle):
                type = "burn"; i = noodle
            case .won:
                type = "won"
            case .lost:
                type = "lost"
            }
        }
    }

    private func load<Value: Decodable>(_ type: Value.Type, _ name: String) throws -> Value {
        let bundle = Bundle(for: SlurpEngineTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: name, withExtension: "json"), "\(name).json is not in the test bundle")
        return try JSONDecoder().decode(type, from: Data(contentsOf: url))
    }

    func testSingleMovesMatchTheReference() throws {
        let vectors = try load(Vectors.self, "test-vectors")
        let file = try load(SlurpLevelFile.self, "levels")
        XCTAssertEqual(vectors.cases.count, 43)

        var matched = 0
        for (number, item) in vectors.cases.enumerated() {
            let engine = SlurpEngine(level: file.levels[item.level - 1])
            let label = "case \(number), level \(item.level), rule \(item.rule)"
            let result: (state: SlurpState, events: [SlurpEvent])
            switch item.move.type {
            case "tap":
                result = engine.tap(item.before, try XCTUnwrap(item.move.i), end: item.move.end ?? 0)
            case "pluck":
                result = engine.pluck(item.before, try XCTUnwrap(item.move.i))
            case "revive":
                result = (SlurpEngine.revive(item.before, hearts: item.move.hearts ?? 2), [])
            default:
                XCTFail("unknown move \(item.move.type)")
                continue
            }
            let events = result.events.map { Event($0) }
            XCTAssertEqual(result.state, item.after, label)
            XCTAssertEqual(events, item.events, label)
            if result.state == item.after && events == item.events { matched += 1 }
        }
        print("[SLURP] single moves: \(matched)/\(vectors.cases.count) match engine.js (state and events)")
    }

    func testFullSolutionsWinWithoutMistakes() throws {
        let vectors = try load(Vectors.self, "test-vectors")
        let file = try load(SlurpLevelFile.self, "levels")
        XCTAssertEqual(vectors.solutions.count, 20)

        var wins = 0
        var sameRoute = 0
        for solution in vectors.solutions {
            let engine = SlurpEngine(level: file.levels[solution.level - 1])
            var state = engine.start()
            for move in solution.moves {
                state = engine.tap(state, move.i, end: move.end).state
            }
            XCTAssertEqual(state.status, .won, "level \(solution.level)")
            XCTAssertEqual(state.mistakes, 0, "level \(solution.level)")
            let route = engine.solve()
            XCTAssertEqual(route, solution.moves, "the Swift solver takes another route in level \(solution.level)")
            if state.status == .won && state.mistakes == 0 { wins += 1 }
            if route == solution.moves { sameRoute += 1 }
        }
        print("[SLURP] solutions: \(wins)/\(vectors.solutions.count) win with 0 mistakes, solver route identical in \(sameRoute)/\(vectors.solutions.count)")
    }

    func testAll300LevelsAreSolvable() throws {
        let file = try load(SlurpLevelFile.self, "levels")
        XCTAssertEqual(file.levels.count, 300)
        XCTAssertEqual(file.worlds.count, 6)
        let started = Date()
        var solved = 0
        for level in file.levels {
            let route = SlurpEngine(level: level).solve()
            XCTAssertNotNil(route, "level \(level.id)")
            if route != nil { solved += 1 }
        }
        let seconds = Date().timeIntervalSince(started)
        print(String(format: "[SLURP] solver: %d/%d levels solved in %.2f s (target 5 s, CI fails above 30 s)", solved, file.levels.count, seconds))
        XCTAssertLessThan(seconds, 30, "solver far too slow (target 5 s; shared CI runners vary 2-22 s)")
    }

    /// The idea the whole game rests on: taking a noodle out never blocks another one.
    func testAFreeNoodleStaysFree() throws {
        let file = try load(SlurpLevelFile.self, "levels")
        for level in file.levels.prefix(60) {
            let engine = SlurpEngine(level: level)
            var state = engine.start(hearts: 99)
            while state.status == .play, let move = engine.hint(state) {
                let before = Set(engine.freeNoodles(state))
                let result = engine.tap(state, move.i, end: move.end)
                let gone = Set(result.events.compactMap { event -> Int? in
                    if case .slurp(let noodle, _, _) = event { return noodle }
                    return nil
                })
                XCTAssertTrue(before.subtracting(gone).isSubset(of: Set(engine.freeNoodles(result.state))), "level \(level.id)")
                state = result.state
            }
        }
    }
}
