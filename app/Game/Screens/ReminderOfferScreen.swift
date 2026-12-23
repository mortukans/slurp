import SwiftUI

/// C01-37: the one-time offer of the Daily Bowl reminder, after the win panel of a Daily Bowl from day 3 on
/// (`Notifications.shouldOfferReminder`). "Remind me" asks iOS (`turnOn`), "No thanks" never asks again (`declineReminder`).
struct ReminderOfferScreen: View {
    let onYes: () -> Void
    let onNo: () -> Void

    var body: some View {
        ScrOverlayPanel(title: L("remind.title")) { compact in
            VStack(spacing: compact ? 10 : 14) {
                Image("udo_happy")
                    .resizable()
                    .scaledToFit()
                    .frame(height: compact ? 84 : 112)
                    .accessibilityHidden(true)
                PanelText(L("remind.text"), size: 17)
                    .padding(.horizontal, 8)
                GeometryReader { geo in
                    HStack(spacing: 12) {
                        GlossyButton(L("remind.no"), color: .plum, action: onNo)
                            .frame(width: (geo.size.width - 12) * 0.4)
                        GlossyButton(L("remind.yes"), color: .green, action: onYes)
                            .frame(width: (geo.size.width - 12) * 0.6)
                    }
                }
                .frame(height: 64)
            }
        }
    }
}
