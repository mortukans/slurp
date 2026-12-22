import Foundation
import JavaScriptCore

/// Makes the Daily Bowl and Midnight Menu boards by running the prototype's own engine.js and gen.js.
/// That way app and prototype can never drift apart. A board takes well under a second; still, never call it on the main thread.
/// Bundle engine.js and gen.js as resources. No network, no downloaded code: both files ship inside the app.
actor BoardFactory {
    enum Failure: Error { case scriptMissing(String), script(String), noBoard }

    private let context: JSContext

    init(bundle: Bundle = .main) throws {
        guard let context = JSContext() else { throw Failure.script("no JavaScript context") }
        for name in ["engine", "gen"] {
            guard let url = bundle.url(forResource: name, withExtension: "js"),
                  let source = try? String(contentsOf: url, encoding: .utf8) else {
                throw Failure.scriptMissing(name)
            }
            context.evaluateScript(source)
            if let problem = context.exception { throw Failure.script("\(name).js: \(problem)") }
        }
        self.context = context
    }

    /// The Daily Bowl of a calendar day in the player's own time zone. The same for everyone.
    func daily(year: Int, month: Int, day: Int) throws -> SlurpLevel {
        return try board("SlurpGen.daily(\(year), \(month), \(day))")
    }

    /// Midnight Menu: `emptied` is the number of bowls already emptied in this run, `seed` is fixed for the run.
    /// The numbers are the ones in menuBoard() in app.js.
    func midnight(emptied: Int, seed: UInt32) throws -> SlurpLevel {
        let script = """
        SlurpGen.make(SlurpGen.endlessSpec(Math.min(1, 0.06 + \(emptied) * 0.085), (\(seed) + \(emptied) * 101) >>> 0), 14, 0.94)
        """
        return try board(script)
    }

    private func board(_ expression: String) throws -> SlurpLevel {
        context.exception = nil
        let json = context.evaluateScript("JSON.stringify(\(expression))")?.toString()
        if let problem = context.exception { throw Failure.script("\(problem)") }
        guard let text = json, text != "null", text != "undefined" else { throw Failure.noBoard }
        return try JSONDecoder().decode(SlurpLevel.self, from: Data(text.utf8))
    }
}
