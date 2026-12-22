import SwiftUI

/// The five tabs of the bottom bar, in the order of the picture 03_map.
enum SlurpTab: String, CaseIterable, Identifiable {
    case shop, album, map, kitchen, settings

    var id: String { rawValue }

    var title: String {
        L("home.tab.\(rawValue)")
    }

    var image: String {
        switch self {
        case .shop: return "coin"
        case .album: return "icon_platei"
        case .map: return "bowl"
        case .kitchen: return "lantern"
        case .settings: return "icon_gear3"
        }
    }
}

/// The plum bottom bar of the map, kitchen, collection, shop and settings screens. It reaches under the
/// home indicator; its buttons stay above it. Height without the safe area: TabBar.height.
struct TabBar: View {
    static let height: CGFloat = 68

    @Environment(\.slurpFeedback) private var feedback
    private let selected: SlurpTab
    private let onSelect: (SlurpTab) -> Void

    init(selected: SlurpTab, onSelect: @escaping (SlurpTab) -> Void) {
        self.selected = selected
        self.onSelect = onSelect
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SlurpTab.allCases) { tab in
                button(tab)
            }
        }
        .frame(height: TabBar.height)
        .padding(.horizontal, 2)
        .background(
            LinearGradient(colors: [SlurpPalette.tabBarTop, SlurpPalette.tabBarBottom], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .top) {
                    Rectangle().fill(Color(hex: 0x7F4691)).frame(height: 4).offset(y: -4)
                }
                .shadow(color: Color(hex: 0x140218, opacity: 0.45), radius: 11, x: 0, y: -12)
                .ignoresSafeArea(edges: .bottom)
        )
        .dynamicTypeSize(...SlurpTypeCap.tight)
    }

    private func button(_ tab: SlurpTab) -> some View {
        let isOn = tab == selected
        return Button {
            guard !isOn else { return }
            feedback.tap()
            onSelect(tab)
        } label: {
            VStack(spacing: 1) {
                Image(tab.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 36, height: 36)
                    .scaleEffect(isOn ? 1.22 : 1)
                    .offset(y: isOn ? -5 : 0)
                    .accessibilityHidden(true)
                Text(tab.title)
                    .font(SlurpFont.display(12.5))
                    .foregroundStyle(isOn ? Color.white : Color(hex: 0xF0D9F7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isOn {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0xFF7A5C), Color(hex: 0xCF2A25)], startPoint: .top, endPoint: .bottom))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.white.opacity(0.45), lineWidth: 2)
                                .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
                        )
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: 0x86101A)).offset(y: 4))
                        .padding(.horizontal, 3)
                        .padding(.top, -9)
                        .padding(.bottom, 3)
                }
            }
            .contentShape(Rectangle())
            .slurpMotion(.spring(response: 0.3, dampingFraction: 0.55), value: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
    }
}

private struct TabBarDemo: View {
    @State private var tab = SlurpTab.map

    init() {}

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Text(tab.title).font(SlurpFont.display(26)).foregroundStyle(.white)
            Spacer()
            TabBar(selected: tab) { tab = $0 }
        }
        .background(Image("table_tile_2_trattoria").resizable(resizingMode: .tile).ignoresSafeArea())
    }
}

#Preview("Tab bar") {
    TabBarDemo()
}
