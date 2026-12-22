import SwiftUI

/// The cream plate under panels, cards, tiles and side buttons: gradient face, white outer edge,
/// a brown lip below and a soft drop shadow (style.css .panel, .card, .tile, .sbtn .ic).
struct CreamPlate: View {
    var radius: CGFloat = 26
    var edge: CGFloat = 3
    var lip: CGFloat = 6
    var top: Color = SlurpPalette.panelTop
    var bottom: Color = SlurpPalette.creamDeep
    var ring: Color? = nil
    var ringLip: Color? = nil
    var shadowRadius: CGFloat = 9
    var shadowY: CGFloat = 12
    var shadowOpacity: Double = 0.34

    var body: some View {
        let face = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let outer = RoundedRectangle(cornerRadius: radius + edge, style: .continuous)
        ZStack {
            outer.fill(ringLip ?? SlurpPalette.cardLip)
                .padding(-edge)
                .offset(y: lip)
                .shadow(color: Color(hex: 0x14020F, opacity: shadowOpacity), radius: shadowRadius, x: 0, y: shadowY)
            outer.fill(ring ?? SlurpPalette.cardEdge)
                .padding(-edge)
            face.fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
        }
    }
}

/// A dialog: cream panel with a red ribbon title over its top edge and an optional red close button.
struct Panel<Content: View>: View {
    private let title: String?
    private let ribbonColor: GlossyColor
    private let onClose: (() -> Void)?
    private let topPadding: CGFloat?
    private let content: Content

    init(
        title: String? = nil,
        ribbonColor: GlossyColor = .red,
        topPadding: CGFloat? = nil,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.ribbonColor = ribbonColor
        self.topPadding = topPadding
        self.onClose = onClose
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .padding(.top, topPadding ?? (title == nil ? 22 : 46))
            .padding(.horizontal, SlurpTokens.number("spacing.panelPadding", 20))
            .padding(.bottom, 22)
            .background(
                CreamPlate(
                    radius: SlurpTokens.number("radii.panel", 34),
                    edge: 4,
                    lip: SlurpTokens.number("shadow.panelLip", 9),
                    top: SlurpPalette.panelTop,
                    bottom: SlurpPalette.panelBottom,
                    shadowRadius: 20,
                    shadowY: 22,
                    shadowOpacity: 0.5
                )
            )
            .overlay(alignment: .top) {
                if let title = title {
                    Ribbon(title, color: ribbonColor)
                        .padding(.horizontal, 22)
                        .offset(y: -28)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let onClose = onClose {
                    GlossyIconButton(icon: SlurpIcon.close, color: .red, size: 46, accessibilityLabel: L("ad.close"), action: onClose)
                        .offset(x: 9, y: -17)
                }
            }
            .frame(maxWidth: 360)
            .padding(.top, title == nil ? 0 : 28)
            .padding(.bottom, SlurpTokens.number("shadow.panelLip", 9))
    }
}

/// The red banner title with a gold noodle wave under the words.
struct Ribbon: View {
    private let text: String
    private let color: GlossyColor

    init(_ text: String, color: GlossyColor = .red) {
        self.text = text
        self.color = color
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SlurpTokens.number("radii.ribbon", 20), style: .continuous)
        Text(text)
            .font(SlurpFont.display(SlurpTokens.number("type.ribbon.size", 25)))
            .foregroundStyle(Color.white)
            .slurpTextLip(color.lip)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 26)
            .padding(.bottom, 6)
            .frame(minWidth: 230, minHeight: 56)
            .background(
                shape.fill(LinearGradient(
                    stops: [.init(color: color.top, location: 0), .init(color: color.bottom, location: 0.65)],
                    startPoint: .top, endPoint: .bottom
                ))
                .overlay(alignment: .bottom) {
                    WaveLine()
                        .stroke(SlurpPalette.wave, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .frame(height: 7)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 5)
                        .opacity(0.8)
                }
                .overlay(alignment: .top) {
                    shape.stroke(Color.white.opacity(0.5), lineWidth: 1.5)
                        .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
                }
            )
            .background(
                shape.fill(color.lip)
                    .offset(y: 5)
                    .shadow(color: Color(hex: 0x280414, opacity: 0.35), radius: 7, x: 0, y: 8)
            )
            .accessibilityAddTraits(.isHeader)
    }
}

/// A wavy line, 26 pt per wave: the brand's "three waves" sign as a stroke.
struct WaveLine: Shape {
    var waveLength: CGFloat = 26

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let mid = rect.midY
        let amplitude = rect.height / 2
        var x = rect.minX
        path.move(to: CGPoint(x: x, y: mid))
        var up = true
        while x < rect.maxX {
            let half = waveLength / 2
            let end = min(rect.maxX, x + half)
            path.addQuadCurve(
                to: CGPoint(x: end, y: mid),
                control: CGPoint(x: (x + end) / 2, y: up ? mid - amplitude * 2 : mid + amplitude * 2)
            )
            x = end
            up.toggle()
        }
        return path
    }
}

/// A dimmed full-screen layer with its content in the middle; panels pop in.
struct ScrimOverlay<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            SlurpPalette.scrim.opacity(SlurpPalette.scrimAlpha)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .opacity(shown ? 1 : 0)
                .accessibilityHidden(true)
            content
                .padding(.horizontal, 18)
                .scaleEffect(shown || reduceMotion ? 1 : 0.6)
                .offset(y: shown || reduceMotion ? 0 : 30)
                .opacity(shown ? 1 : 0)
        }
        .onAppear {
            let panelIn = Double(SlurpTokens.number("timing.panelIn", 420)) / 1000
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: panelIn, dampingFraction: 0.62)) {
                shown = true
            }
        }
        .accessibilityAddTraits(.isModal)
        .dynamicTypeSize(...SlurpTypeCap.page)
    }
}

#Preview("Panel") {
    ZStack {
        Image("bg_play_2_trattoria").resizable().scaledToFill().ignoresSafeArea()
        ScrimOverlay {
            Panel(title: L("pause.title"), onClose: {}) {
                VStack(spacing: 14) {
                    Text(L("fail.text", ["n": 21]))
                        .font(SlurpFont.body(17.5))
                        .foregroundStyle(SlurpPalette.text)
                        .multilineTextAlignment(.center)
                    GlossyButton(L("pause.resume"), icon: SlurpIcon.play) {}
                }
            }
        }
    }
}
