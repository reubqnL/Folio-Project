import SwiftUI

/// Compact, shared navigation buttons for project screens. Back returns to
/// project choices; the filled house always returns to the Folio launcher.
struct ProjectsBackButton: View {
    let action: () -> Void
    var isEnabled = true
    var isInToolbar = false

    var body: some View {
        Button(action: action) {
            if isInToolbar {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
            } else {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.11)))
                    .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 1))
                    .contentShape(Circle())
            }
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
    var isInToolbar = false

    var body: some View {
        Button(action: action) {
            if isInToolbar {
                Image(systemName: "house.fill")
                    .font(.system(size: 15, weight: .semibold))
            } else {
                Image(systemName: "house.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.11)))
                    .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 1))
                    .contentShape(Circle())
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(FolioStyle.gold)
        .pointerHoverCursor(enabled: isEnabled)
        .help("Go to the Folio home page")
        .accessibilityLabel("Home")
        .disabled(!isEnabled)
    }
}
