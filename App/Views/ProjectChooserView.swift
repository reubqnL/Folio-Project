import SwiftUI

/// The four project actions in one place, entered from the FolioNotes card.
/// Plain and encrypted storage remain visibly distinct, without making
/// encryption a separate top-level app module.
struct ProjectChooserView: View {
    @Bindable var session: WorkspaceSession
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                FolioHomeButton { session.destination = .launcher }
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)

            Divider()

            VStack(spacing: 24) {
                Spacer(minLength: 28)

                VStack(spacing: 8) {
                    Image("FolioLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 76, height: 76)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .accessibilityLabel("Folio")

                    Text("FolioNotes")
                        .font(.system(size: 30, weight: .semibold))
                    Text("Open a project or start a new one.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 18) {
                    actionCard(
                        title: "Plain project",
                        subtitle: "A folder of Markdown notes. Other apps can read these files.",
                        symbol: "folder",
                        badge: "Plain Markdown",
                        openTitle: "Open a project…",
                        createTitle: "Create a project…",
                        isEncrypted: false
                    )

                    actionCard(
                        title: "Encrypted project",
                        subtitle: "A password-protected .rdm file. Experimental; not for sensitive material.",
                        symbol: "lock.doc",
                        badge: "Experimental",
                        openTitle: "Open encrypted project…",
                        createTitle: "Create encrypted project…",
                        isEncrypted: true
                    )
                }
                .frame(maxWidth: 820)

                Spacer(minLength: 28)

                Text("Folio doesn’t sync project data. Plain notes are not encrypted; encrypted projects are experimental.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 700)
            }
            .padding(36)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(FolioStyle.canvas)
    }

    private func actionCard(
        title: String,
        subtitle: String,
        symbol: String,
        badge: String,
        openTitle: String,
        createTitle: String,
        isEncrypted: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(FolioStyle.gold)
                Spacer()
                Text(badge)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(title)
                .font(.title2.weight(.semibold))
            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            Button(openTitle) {
                if isEncrypted {
                    session.openEncryptedWorkspace(startingWith: .open)
                } else {
                    Task { await session.chooseProject() }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(session.isOpening)
            .handHoverCursor(enabled: !session.isOpening)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(createTitle) {
                if isEncrypted {
                    session.openEncryptedWorkspace(startingWith: .create)
                } else {
                    Task { await session.createProject() }
                }
            }
            .buttonStyle(.bordered)
            .disabled(session.isOpening)
            .handHoverCursor(enabled: !session.isOpening)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(18)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 240, alignment: .topLeading)
        .background(isEncrypted ? Color.white.opacity(0.025) : FolioStyle.gold.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(isEncrypted
                        ? .white.opacity(contrast == .increased ? 0.55 : 0.16)
                        : FolioStyle.gold.opacity(contrast == .increased ? 1 : 0.5))
        }
        .pointerHoverCursor()
    }
}
