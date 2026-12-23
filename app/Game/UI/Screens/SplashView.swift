import SwiftUI

/// 01_splash: lantern ramen night, the logo, Udo laughing behind the big ramen bowl, "Tap to start".
/// The whole screen is the button. Never an ad here.
struct SlurpSplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.slurpFeedback) private var feedback
    @State private var logoIn = false
    @State private var bob = false

    private let hat: String?
    private let onStart: () -> Void

    /// - Parameters:
    ///   - hat: Udo's hat sprite ("hat_toque"), nil for none.
    ///   - onStart: tap anywhere; go to the tutorial on the first run, the map later.
    init(hat: String? = "hat_toque", onStart: @escaping () -> Void) {
        self.hat = hat
        self.onStart = onStart
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let safe = proxy.safeAreaInsets
            let height = size.height + safe.top + safe.bottom
            let small = height < 740
            let heroWidth: CGFloat = small ? 270 : (height < 900 ? 312 : 340)
            let logoWidth = min(size.width - 34, small ? 300 : 372)
            ZStack(alignment: .top) {
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: logoWidth)
                    .scaleEffect(logoIn || reduceMotion ? 1 : 0.3)
                    .rotationEffect(.degrees(logoIn || reduceMotion ? (bob ? -1 : 0) : -8))
                    .offset(y: bob ? -5 : 0)
                    .opacity(logoIn || reduceMotion ? 1 : 0)
                    .padding(.top, max(small ? 52 : height * 0.122 - safe.top, 8))
                    .accessibilityLabel("\(L("app.name")) \(L("app.sub"))")

                hero(width: heroWidth)
                    .position(x: size.width / 2, y: height * 0.60 - (small ? 128 : 118) - safe.top + heroWidth * 1.05 / 2)

                VStack {
                    Spacer()
                    Text(L("app.tap"))
                        .font(SlurpFont.display(21))
                        .foregroundStyle(Color.white)
                        .shadow(color: Color(hex: 0x3A0A20), radius: 0, x: 0, y: 2)
                        .shadow(color: Color(hex: 0x3A0A20), radius: 6)
                        .slurpPulse()
                        .padding(.bottom, small ? 26 : (height < 900 ? 8 : 40))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: size.width, height: size.height)
        }
        .background {
            // Full screen, safe areas included. As a background it cannot make the page taller than the phone
            // (inside the ZStack the taller picture pushed "Tap to start" off the bottom).
            Color.clear
                .overlay {
                    Image("bg_splash_1_lantern-ramen")
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
        .background(SlurpPalette.night.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture {
            feedback.tap()
            onStart()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onStart() }
        .dynamicTypeSize(...SlurpTypeCap.tight)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.55)) { logoIn = true }
            withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true).delay(0.9)) { bob = true }
        }
    }

    private func hero(width: CGFloat) -> some View {
        let udoWidth = width * 0.62
        return ZStack(alignment: .top) {
            UdoView(pose: "happy", hat: hat, size: udoWidth)
                .offset(y: -udoWidth * (704 / 512 - 1))
            Image("bowl")
                .resizable()
                .scaledToFit()
                .frame(width: width)
                .padding(.top, width * 0.31)
                .slurpPulse(period: 2.4, amount: 0.03)
                .accessibilityHidden(true)
        }
        .frame(width: width, height: width * 1.05, alignment: .top)
    }
}

#Preview("Splash") {
    SlurpSplashView {}
}
