import SwiftUI

/// A focused project chooser: start with the kind of project you want, rather
/// than a wall of modules that are not all ready to use.
struct LauncherView: View {
    @Bindable var session: WorkspaceSession
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 32)

            Image("FolioLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityLabel("Folio")

            VStack(spacing: 8) {
                Text("Choose a workspace")
                    .font(.system(size: 32, weight: .semibold))
                Text("Open your notes or choose a project type.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 14) {
                projectChoice(
                    title: "FolioNotes",
                    subtitle: "Write in a plain local Markdown folder. Other apps can read these files.",
                    detail: "Open or create a plain project",
                    symbol: "folder",
                    isPrimary: true
                ) {
                    Task { await session.chooseProject() }
                }

                projectChoice(
                    title: "Encrypted project",
                    subtitle: "An encrypted-notes preview in one .rdm file. Experimental; not for sensitive material.",
                    detail: "Open or create an encrypted project",
                    symbol: "lock.doc",
                    isPrimary: false
                ) {
                    session.openEncryptedWorkspace()
                }

                projectChoice(
                    title: "FolioDev",
                    subtitle: "Connect your plans to the code.",
                    detail: "Coming later",
                    symbol: "chevron.left.forwardslash.chevron.right",
                    isPrimary: false,
                    isEnabled: false
                ) {}
            }
            .frame(maxWidth: 620)

            Spacer(minLength: 32)

            Text("Folio · Local projects · Development build")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FolioStyle.canvas)
    }

    private func projectChoice(
        title: String,
        subtitle: String,
        detail: String,
        symbol: String,
        isPrimary: Bool,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 18) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(FolioStyle.gold)
                    .frame(width: 38)

                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(FolioStyle.gold)
                        .padding(.top, 2)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isPrimary ? FolioStyle.gold.opacity(0.075) : Color.white.opacity(0.025))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isPrimary ? FolioStyle.gold.opacity(contrast == .increased ? 1 : 0.55) : .white.opacity(contrast == .increased ? 0.55 : 0.16))
            }
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.56)
        .pointerHoverCursor(enabled: isEnabled)
        .accessibilityLabel("\(title). \(detail)")
        .accessibilityHint(isEnabled ? subtitle : "Coming in a future release")
    }
}
