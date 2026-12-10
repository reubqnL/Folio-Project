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

            HStack(alignment: .top, spacing: 18) {
                projectChoice(
                    title: "FolioNotes",
                    subtitle: "Write in a plain local Markdown folder. Other apps can read these files.",
                    detail: "Open or create a plain project",
                    badge: nil,
                    symbol: "folder",
                    isPrimary: true
                ) {
                    session.destination = .projectChooser
                }

                projectChoice(
                    title: "FolioDev",
                    subtitle: "Connect your plans to the code.",
                    detail: "Development workspace",
                    badge: "Coming later",
                    symbol: "chevron.left.forwardslash.chevron.right",
                    isPrimary: false,
                    isEnabled: false
                ) {}
            }
            .frame(maxWidth: 800)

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
        badge: String?,
        symbol: String,
        isPrimary: Bool,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 23, weight: .medium))
                    .foregroundStyle(isEnabled ? FolioStyle.gold : .secondary)
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(title)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        if let badge {
                            Spacer(minLength: 4)
                            Text(badge)
                                .font(.caption)
                                .foregroundStyle(isEnabled ? FolioStyle.gold : .secondary)
                                .lineLimit(1)
                        }
                    }

                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(detail)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(isEnabled ? FolioStyle.gold : .secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)
                Image(systemName: "chevron.right")
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(18)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 144, alignment: .leading)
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
