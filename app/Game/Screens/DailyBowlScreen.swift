import SwiftUI

/// One day in the Daily Bowl week row.
struct DailyBowlDay: Identifiable, Equatable {
    /// 0 = Monday ... 6 = Sunday.
    let id: Int
    /// Short name, e.g. "Mo".
    let weekday: String
    let dayOfMonth: Int
    let isDone: Bool
    let isToday: Bool

    /// The Monday-to-Sunday week around `date`. `isDone` says whether the daily bowl of a day was emptied.
    static func week(of date: Date, calendar: Calendar = .current, isDone: (Date) -> Bool) -> [DailyBowlDay] {
        var cal = calendar
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: date)
        // weekday: 1 = Sunday ... 7 = Saturday. Index from Monday.
        let mondayIndex = (cal.component(.weekday, from: today) + 5) % 7
        let names = cal.shortStandaloneWeekdaySymbols // Sunday first
        return (0..<7).map { i in
            let day = cal.date(byAdding: .day, value: i - mondayIndex, to: today) ?? today
            let symbol = names[(i + 1) % 7]
            return DailyBowlDay(
                id: i,
                weekday: String(symbol.prefix(2)),
                dayOfMonth: cal.component(.day, from: day),
                isDone: isDone(day),
                isToday: i == mondayIndex
            )
        }
    }
}

/// 12_daily: the Daily Bowl pop-up over the map.
/// After playing, `isDoneToday` shows "Done for today" and the time to the next bowl.
struct DailyBowlScreen: View {
    let week: [DailyBowlDay]
    let streak: Int
    let bestStreak: Int
    let isDoneToday: Bool
    /// Minutes until the next bowl (shown only when done).
    let minutesToNext: Int
    /// The small bowl at the top, e.g. "bowl_orbit_full".
    var bowlImage: String = "bowl_orbit_full"
    let onPlay: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrOverlayPanel(title: L("daily.title"), onClose: onClose) { compact in
            VStack(spacing: compact ? 8 : 12) {
                // Full with noodles until today's bowl is eaten (app.js daily(): bowlImg(..., 168, !done)).
                NoodleBowlArt.picture(isDoneToday ? bowlImage.replacingOccurrences(of: "_full", with: "_empty") : bowlImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: compact ? 118 : 168, height: compact ? 118 : 168)
                    .accessibilityHidden(true)
                ScrPanelText(text: L("daily.text"), size: 17)
                weekRow
                HStack(spacing: 10) {
                    ScrStatBox(value: "\(streak)", label: L("daily.streak"))
                    ScrStatBox(value: "\(bestStreak)", label: L("daily.best"))
                }
                ScrPanelText(text: L("daily.reward"), size: 14)
                if isDoneToday {
                    GlossyButton(L("daily.done"), color: .grey, action: onClose)
                        .padding(.top, 4)
                    ScrPanelText(text: scrL("daily.next", ["h": minutesToNext / 60, "m": minutesToNext % 60]), size: 14)
                } else {
                    GlossyButton(L("daily.play"), color: .green, size: .big, action: onPlay)
                        .padding(.top, 4)
                }
            }
        }
    }

    private var weekRow: some View {
        HStack(spacing: 0) {
            ForEach(week) { day in
                VStack(spacing: 4) {
                    Text(day.weekday)
                        .font(SlurpFont.heavy(14))
                        .foregroundStyle(ScrColor.hex(0x6D3F4C))
                    ZStack {
                        if day.isDone {
                            Image("star_won").resizable().scaledToFit()
                        } else {
                            Circle()
                                .fill(ScrColor.hex(0xECD3AC))
                                .overlay(Circle().stroke(ScrColor.hex(0x5A2814, 0.18), lineWidth: 2).blur(radius: 1).offset(y: 1.5).clipShape(Circle()))
                            Text("\(day.dayOfMonth)")
                                .font(SlurpFont.heavy(15))
                                .italic()
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .foregroundStyle(ScrColor.hex(0x6D3F4C))
                        }
                        if day.isToday {
                            Circle().stroke(ScrColor.chilli, lineWidth: 3).padding(-3)
                        }
                    }
                    .frame(width: 38, height: 38)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.weekday) \(day.dayOfMonth)")
                .accessibilityValue(day.isDone ? slurpA11y("a11y.done", "Done") : "")
                .accessibilityAddTraits(day.isToday ? .isSelected : [])
            }
        }
    }
}

#Preview("Daily Bowl, to play") {
    ZStack {
        ScrPreviewBackdrop()
        DailyBowlScreen(
            week: DailyBowlDay.week(of: Date()) { _ in false },
            streak: 0, bestStreak: 0, isDoneToday: false, minutesToNext: 0,
            onPlay: {}, onClose: {}
        )
    }
}

#Preview("Daily Bowl, done") {
    ZStack {
        ScrPreviewBackdrop()
        DailyBowlScreen(
            week: DailyBowlDay.week(of: Date()) { $0 <= Date() },
            streak: 4, bestStreak: 9, isDoneToday: true, minutesToNext: 437,
            onPlay: {}, onClose: {}
        )
    }
}
