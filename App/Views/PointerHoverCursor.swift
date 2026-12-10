import AppKit
import SwiftUI

/// Shows the native macOS pointing cursor over an interactive SwiftUI control.
/// Set the cursor directly on hover rather than installing an overlay view/cursor
/// rect, which can incorrectly capture an area larger than the control.
@MainActor
struct PointerHoverCursor: ViewModifier {
    var isEnabled = true

    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                guard isEnabled else { return }
                (hovering ? NSCursor.pointingHand : NSCursor.arrow).set()
            }
            .onDisappear {
                if isEnabled { NSCursor.arrow.set() }
            }
    }
}

extension View {
    @MainActor
    func pointerHoverCursor(enabled: Bool = true) -> some View {
        modifier(PointerHoverCursor(isEnabled: enabled))
    }
}
