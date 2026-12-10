import AppKit
import SwiftUI

/// Set the native macOS cursor only while the pointer is over the control.
/// Buttons use the standard arrow; handHoverCursor is reserved for navigation
/// links. Text inputs are deliberately not given either cursor override.
@MainActor
private struct HoverCursorModifier: ViewModifier {
    let cursor: NSCursor
    var isEnabled = true

    func body(content: Content) -> some View {
        content
            .onContinuousHover { phase in
                guard isEnabled else { return }
                switch phase {
                case .active(_): cursor.set()
                case .ended: NSCursor.arrow.set()
                }
            }
            .onDisappear {
                if isEnabled { NSCursor.arrow.set() }
            }
    }
}

extension View {
    @MainActor
    func pointerHoverCursor(enabled: Bool = true) -> some View {
        modifier(HoverCursorModifier(cursor: .arrow, isEnabled: enabled))
    }

    @MainActor
    func handHoverCursor(enabled: Bool = true) -> some View {
        modifier(HoverCursorModifier(cursor: .pointingHand, isEnabled: enabled))
    }
}
