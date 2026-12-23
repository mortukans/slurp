import SwiftUI

/// One of the seven daily gifts.
struct DailyGiftReward: Equatable {
    enum Kind: Equatable {
        case coins
        case helper(ScreenHelperKind)
        case bigCoins // the day-7 box
    }

    let kind: Kind
    let amount: Int

    var image: String {
        switch kind {
        case .coins: return "coin"
        case .helper(let helper): return helper.image
        case .bigCoins: return "gift"
        }
    }

    var amountText: String {
        if case .helper = kind { return "x\(amount)" }
        return "\(amount)"
    }

    /// GAME-DESIGN 7: 40, Hint, 80, Peek, 120, Chopsticks, 250.
    static let standard: [DailyGiftReward] = [
        DailyGiftReward(kind: .coins, amount: 40),
        DailyGiftReward(kind: .helper(.hint), amount: 1),
        DailyGiftReward(kind: .coins, amount: 80),
        DailyGiftReward(kind: .helper(.peek), amount: 1),
        DailyGiftReward(kind: .coins, amount: 120),
        DailyGiftReward(kind: .helper(.sticks), amount: 1),
        DailyGiftReward(kind: .bigCoins, amount: 250)
    ]
}

/// 24_gift: the daily gift pop-up over the map. Seven days, today marked, Take it twice (ad), Take it.
struct DailyGiftScreen: View {
    /// Which gift is next, 0...6 (the player's gift index modulo 7).
    let dayIndex: Int
    /// False when today's gift was already taken: shows "Come back tomorrow".
    let canTake: Bool
    var gifts: [DailyGiftReward] = DailyGiftReward.standard
    /// False hides "Take it twice" (rewarded ads switched off in remote config, AdDirector.offersRewarded).
    var canWatchAd: Bool = true
    let onTakeTwice: () -> Void
    let onTake: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrOverlayPanel(title: L("gift.title"), onClose: onClose) { compact in
            VStack(spacing: compact ? 12 : 16) {
                grid(compact: compact)
                    .padding(.vertical, compact ? 2 : 8)
                if canTake {
                    if canWatchAd {
                        GlossyButton(L("gift.double"), color: .teal, icon: "video.fill", action: onTakeTwice)
                    }
                    GlossyButton(L("gift.take"), color: .green, action: onTake)
                } else {
                    GlossyButton(L("gift.done"), color: .grey, action: onClose)
                }
            }
        }
    }

    private func grid(compact: Bool) -> some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                ForEach(0..<min(4, gifts.count), id: \.self) { cell($0, compact: compact) }
            }
            if gifts.count > 4 {
                GridRow {
                    ForEach(4..<gifts.count, id: \.self) { i in
                        cell(i, compact: compact)
                            .gridCellColumns(i == gifts.count - 1 ? 2 : 1)
                    }
                }
            }
        }
    }

    private func cell(_ i: Int, compact: Bool) -> some View {
        let gift = gifts[i]
        let current = (dayIndex % max(1, gifts.count))
        let isNow = i == current && canTake
        let isTaken = i < current
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(spacing: 2) {
            Text(scrL("gift.day", ["n": i + 1]))
                .font(SlurpFont.heavy(15))
                .foregroundStyle(ScrColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Image(gift.image)
                .resizable()
                .scaledToFit()
                .frame(width: compact ? 30 : 36, height: compact ? 30 : 36)
            Text(gift.amountText)
                .font(SlurpFont.display(16))
                .foregroundStyle(ScrColor.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? 6 : 9)
        .background(shape.fill(isNow ? ScrColor.hex(0xFFF3D6) : .white))
        .overlay(shape.strokeBorder(isNow ? ScrColor.chilli : ScrColor.statEdge, lineWidth: isNow ? 3.5 : 2))
        .opacity(isTaken ? 0.55 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(scrL("gift.day", ["n": i + 1])), \(accessibilityAmount(gift))")
        .accessibilityValue(isTaken ? slurpA11y("a11y.taken", "Taken") : "")
        .accessibilityAddTraits(isNow ? .isSelected : [])
    }

    private func accessibilityAmount(_ gift: DailyGiftReward) -> String {
        switch gift.kind {
        case .coins, .bigCoins: return scrL("gift.coins", ["n": gift.amount])
        case .helper(let helper): return "\(helper.title) x\(gift.amount)"
        }
    }
}

#Preview("Daily gift") {
    ZStack {
        ScrPreviewBackdrop()
        DailyGiftScreen(dayIndex: 0, canTake: true, onTakeTwice: {}, onTake: {}, onClose: {})
    }
}

#Preview("Daily gift, taken") {
    ZStack {
        ScrPreviewBackdrop()
        DailyGiftScreen(dayIndex: 3, canTake: false, onTakeTwice: {}, onTake: {}, onClose: {})
    }
}
