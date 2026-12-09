import AppKit
import SwiftUI

/// Gives an interactive SwiftUI element the familiar pointing-hand cursor on Mac.
@MainActor
struct PointerHoverCursor: ViewModifier {
    var isEnabled = true
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .onHover { hovering in
                guard isEnabled, hovering != isHovering else { return }
                isHovering = hovering
                if hovering {
                    NSCursor.pointingHand.push()
                } else {
                    NSCursor.pop()
                }
            }
            .onDisappear {
                guard isHovering else { return }
                NSCursor.pop()
                isHovering = false
            }
    }
}

extension View {
    @MainActor
    func pointerHoverCursor(enabled: Bool = true) -> some View {
        modifier(PointerHoverCursor(isEnabled: enabled))
    }
}
