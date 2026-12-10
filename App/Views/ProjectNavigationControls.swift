import SwiftUI

/// Compact, shared navigation buttons for project screens. Back returns to
/// project choices; the filled house always returns to the Folio launcher.
struct ProjectsBackButton: View {
    let action: () -> Void
    var isEnabled = true

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(FolioStyle.gold)
        .pointerHoverCursor(enabled: isEnabled)
        .help("Back to FolioNotes project choices")
        .accessibilityLabel("Back to projects")
        .disabled(!isEnabled)
    }
}

struct FolioHomeButton: View {
    let action: () -> Void
    var isEnabled = true

    var body: some View {
        Button(action: action) {
            Image(systemName: "house.fill")
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(FolioStyle.gold)
        .pointerHoverCursor(enabled: isEnabled)
        .help("Go to the Folio home page")
        .accessibilityLabel("Home")
        .disabled(!isEnabled)
    }
}
