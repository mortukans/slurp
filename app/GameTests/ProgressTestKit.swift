import Foundation

/// A clock the tests move by hand.
final class ProgressTestClock {
    var date: Date
    var timeZone: TimeZone

    init(_ text: String, zone: String = "Europe/Riga") {
        timeZone = TimeZone(identifier: zone)!
        date = Date()
        set(text)
    }

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// "2026-12-22 23:59" in the clock's time zone.
    func set(_ text: String) {
        let format = DateFormatter()
        format.calendar = Calendar(identifier: .gregorian)
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = timeZone
        format.dateFormat = "yyyy-MM-dd HH:mm"
        date = format.date(from: text)!
    }

    func advance(hours: Double) {
        date = date.addingTimeInterval(hours * 3600)
    }
}

@MainActor
enum ProgressTestKit {
    static func folder() -> URL {
        return FileManager.default.temporaryDirectory.appendingPathComponent("progress-" + UUID().uuidString)
    }

    static func model(_ clock: ProgressTestClock, folder: URL? = nil, numbers: ProgressNumbers = .design) -> ProgressModel {
        let save = SaveStore(folder: folder ?? ProgressTestKit.folder())
        return ProgressModel(save: save, numbers: numbers, now: { clock.date }, calendar: { clock.calendar })
    }

    static func state(left: Int, hearts: Int = 3, mistakes: Int = 0) -> SlurpState {
        return SlurpState(alive: [1, 1, 0], left: left, out: 1, top: [], lid: [], cool: [], loose: [],
                          hearts: hearts, mistakes: mistakes, status: .play)
    }
}
