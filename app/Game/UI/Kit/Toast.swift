import SwiftUI

/// A short note that drops in under the top HUD and leaves after tokens timing.toast (1.7 s; a long one stays as
/// long as it takes to read, at most 8 s).
/// Set the binding to a text to show it; the toast sets it back to nil.
struct Toast: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var text: String?
    @State private var shown: String?
    @State private var hideTask: Task<Void, Never>?

    init(text: Binding<String?>) {
        _text = text
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let message = shown {
                    Text(message)
                        .font(SlurpFont.display(16.5))
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: SlurpTokens.number("radii.toast", 22), style: .continuous)
                                .fill(SlurpPalette.night)
                                .overlay(
                                    RoundedRectangle(cornerRadius: SlurpTokens.number("radii.toast", 22), style: .continuous)
                                        .strokeBorder(SlurpPalette.gold, lineWidth: 3)
                                )
                                .shadow(color: Color(hex: 0x140014, opacity: 0.4), radius: 8, x: 0, y: 8)
                        )
                        .padding(.horizontal, 24)
                        .padding(.top, 64)
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .accessibilityAddTraits(.updatesFrequently)
                        .id(message)
                }
            }
            .onChange(of: text) { _, newValue in
                guard let newValue = newValue else { return }
                show(newValue)
            }
            .onAppear {
                if let text = text { show(text) }
            }
    }

    private func show(_ message: String) {
        hideTask?.cancel()
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 0.6)) { shown = message }
        UIAccessibility.post(notification: .announcement, argument: message)
        let milliseconds = max(SlurpTokens.number("timing.toast", 1700), min(8000, CGFloat(message.count) * 55))
        let duration = UInt64(milliseconds) * 1_000_000
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: duration)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { shown = nil }
            text = nil
        }
    }
}

extension View {
    /// Shows `text` as a toast when it is set; sets it back to nil when the toast is gone.
    func toast(_ text: Binding<String?>) -> some View {
        modifier(Toast(text: text))
    }
}

private struct ToastDemo: View {
    @State private var note: String?

    init() {}

    var body: some View {
        VStack {
            Spacer()
            GlossyButton(L("toast.coins", ["n": 50]), color: .amber) { note = L("toast.coins", ["n": 50]) }
                .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SlurpPalette.night)
        .toast($note)
        .onAppear { note = L("home.locked", ["n": 88]) }
    }
}

#Preview("Toast") {
    ToastDemo()
}
