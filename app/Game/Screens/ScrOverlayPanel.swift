import SwiftUI

/// A kit Panel with a ribbon title on a dimmed full-screen scrim, used by every pop-up in this folder.
/// The content is asked for twice: first at full size, then `compact` (smaller art) for short phones
/// (375 x 667). If even that does not fit, it scrolls.
struct ScrOverlayPanel<Content: View>: View {
    let title: String
    var onClose: (() -> Void)?
    let content: (_ compact: Bool) -> Content

    init(title: String, onClose: (() -> Void)? = nil, @ViewBuilder content: @escaping (_ compact: Bool) -> Content) {
        self.title = title
        self.onClose = onClose
        self.content = content
    }

    var body: some View {
        ScrimOverlay {
            Panel(title: title, onClose: onClose) {
                ViewThatFits(in: .vertical) {
                    content(false)
                    content(true)
                    ScrollView(.vertical, showsIndicators: false) {
                        content(true)
                    }
                }
            }
            .padding(.vertical, 12)
        }
    }
}
