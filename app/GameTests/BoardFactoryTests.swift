import XCTest

/// Daily and Midnight Menu boards must be the same as in the prototype. board-vectors.json was made with proto/src/gen.js.
final class BoardFactoryTests: XCTestCase {
    private struct File: Decodable {
        let daily: [Daily]
        let midnight: [Midnight]
    }

    private struct Daily: Decodable {
        let year: Int
        let month: Int
        let day: Int
        let signature: String
    }

    private struct Midnight: Decodable {
        let seed: UInt32
        let emptied: Int
        let signature: String
    }

    /// Same text as signature() in Tests/make-board-vectors.js.
    private func signature(_ level: SlurpLevel) -> String {
        let noodles = level.noodles.map { noodle -> String in
            let path = noodle.path.map(String.init).joined(separator: ".")
            let extras = [noodle.dir2?.rawValue, noodle.tie, noodle.ice, noodle.hot].map { value -> String in
                guard let value = value else { return "-" }
                return String(value)
            }
            return ([path, String(noodle.dir.rawValue), String(noodle.color)] + extras).joined(separator: ",")
        }
        let toppings = level.toppings.map { $0.kind + ":" + $0.cells.map(String.init).joined(separator: ".") }
        return ["\(level.w)x\(level.h)", level.shape, noodles.joined(separator: ";"), toppings.joined(separator: ";")]
            .joined(separator: "|")
    }

    func testBoardsMatchThePrototype() async throws {
        let bundle = Bundle(for: BoardFactoryTests.self)
        let url = try XCTUnwrap(bundle.url(forResource: "board-vectors", withExtension: "json"))
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        let factory = try BoardFactory(bundle: bundle)

        var daily = 0
        var midnight = 0
        for item in file.daily {
            let level = try await factory.daily(year: item.year, month: item.month, day: item.day)
            XCTAssertEqual(signature(level), item.signature, "daily \(item.year)-\(item.month)-\(item.day)")
            let route = SlurpEngine(level: level).solve()
            XCTAssertNotNil(route)
            if signature(level) == item.signature && route != nil { daily += 1 }
        }
        for item in file.midnight {
            let level = try await factory.midnight(emptied: item.emptied, seed: item.seed)
            XCTAssertEqual(signature(level), item.signature, "midnight \(item.seed), bowl \(item.emptied + 1)")
            let route = SlurpEngine(level: level).solve()
            XCTAssertNotNil(route)
            if signature(level) == item.signature && route != nil { midnight += 1 }
        }
        print("[SLURP] boards: daily \(daily)/\(file.daily.count), midnight \(midnight)/\(file.midnight.count) match board-vectors.json and are solvable")
    }
}
