import SwiftUI

/// Shared navigation at the top of plain and encrypted project workspaces.
/// Back returns to the project choices; Home always returns to the launcher.
struct ProjectNavigationControls: View {
    let onBack: () -> Void
    let onHome: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                Label("Projects", systemImage: "chevron.left")
            }
            .help("Back to FolioNotes project choices")

            Button(action: onHome) {
                Label("Home", systemImage: "house")
            }
            .help("Go to the Folio home page")
        }
        .buttonStyle(.plain)
        .foregroundStyle(FolioStyle.gold)
        .pointerHoverCursor()
        .frame(minHeight: 44)
    }
}
