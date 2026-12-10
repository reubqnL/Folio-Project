import AppKit
import SwiftUI

/// Apply AppKit's native cursor-rect management to interactive SwiftUI views.
/// The native modifier composes correctly with text fields and nested controls;
/// manually pushing/popping NSCursor from onHover can leave the I-beam active.
@MainActor
struct PointerHoverCursor: ViewModifier {
    var isEnabled = true

    func body(content: Content) -> some View {
        content.cursor(isEnabled ? .pointingHand : .arrow)
    }
}

extension View {
    @MainActor
    func pointerHoverCursor(enabled: Bool = true) -> some View {
        modifier(PointerHoverCursor(isEnabled: enabled))
    }
}
