import AppKit
import SwiftUI

/// Adds a native AppKit cursor rectangle above the SwiftUI control. Using
/// onHover with NSCursor.push/pop is unreliable inside SwiftUI because the
/// underlying text label can restore the I-beam immediately afterward.
@MainActor
struct PointerHoverCursor: ViewModifier {
    var isEnabled = true

    func body(content: Content) -> some View {
        if isEnabled {
            content.overlay {
                PointerCursorRectView(cursor: .pointingHand)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        } else {
            content
        }
    }
}

@MainActor
private struct PointerCursorRectView: NSViewRepresentable {
    let cursor: NSCursor

    func makeNSView(context: Context) -> CursorRectNSView {
        let view = CursorRectNSView()
        view.cursor = cursor
        return view
    }

    func updateNSView(_ view: CursorRectNSView, context: Context) {
        view.cursor = cursor
        view.window?.invalidateCursorRects(for: view)
    }
}

@MainActor
private final class CursorRectNSView: NSView {
    var cursor: NSCursor = .pointingHand

    override func resetCursorRects() {
        super.resetCursorRects()
        guard !bounds.isEmpty else { return }
        addCursorRect(bounds, cursor: cursor)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

extension View {
    @MainActor
    func pointerHoverCursor(enabled: Bool = true) -> some View {
        modifier(PointerHoverCursor(isEnabled: enabled))
    }
}
