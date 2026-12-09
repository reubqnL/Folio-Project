import SwiftUI

struct LauncherView: View {
    @Bindable var session: WorkspaceSession
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoRotates = false
    @State private var logoBreathes = false

    var body: some View {
        VStack(spacing: 26) {
            Spacer(minLength: 24)
            ZStack {
                Circle()
                    .fill(AngularGradient(colors: [
                        FolioStyle.gold.opacity(0.9), .orange, .pink.opacity(0.85),
                        .purple.opacity(0.8), .cyan.opacity(0.8), FolioStyle.gold.opacity(0.9)
                    ], center: .center))
                    .frame(width: 164, height: 164)
                    .blur(radius: logoBreathes ? 29 : 20)
                    .opacity(logoBreathes ? 0.42 : 0.22)
                    .scaleEffect(logoBreathes ? 1.07 : 0.94)
                    .rotationEffect(.degrees(logoRotates ? 360 : 0))
                    .animation(.linear(duration: 36).repeatForever(autoreverses: false), value: logoRotates)
                    .animation(.easeInOut(duration: 7).repeatForever(autoreverses: true), value: logoBreathes)
                Image("FolioLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.3), radius: 14, y: 8)
            }
            .frame(width: 132, height: 132)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Folio")
            VStack(spacing: 11) {
                Text("A PLACE FOR WHAT COMES NEXT")
                    .font(.system(size: 10, weight: .semibold)).tracking(2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("Good ideas deserve a place.")
                    .font(.system(size: 34, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)
                Text("Write freely. Connect the dots. Make a plan.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 18) {
                moduleCard(
                    title: "FolioNotes", symbol: "book.closed",
                    subtitle: "Your notes, connections and roadmaps.",
                    badge: "Plain local projects", enabled: true
                ) { session.destination = .notes }
                moduleCard(
                    title: "Encrypted projects", symbol: "lock.doc",
                    subtitle: "Experimental encrypted project files (.rdm) with local working drafts.",
                    badge: "Experimental", enabled: true
                ) {
                    if session.project == nil { session.openEncryptedWorkspace() }
                    else { session.preparePlainProjectForEncryptedCopy() }
                }
                moduleCard(
                    title: "FolioDev", symbol: "chevron.left.forwardslash.chevron.right",
                    subtitle: "Connect the plan to the code. Coming later.",
                    badge: "Unavailable", enabled: false
                ) {}
            }
            .frame(maxWidth: 1120)
            VStack(spacing: 6) {
                Text("Native development build · Increment 09")
                    .font(.caption).foregroundStyle(FolioStyle.gold)
                Text("Notes, planning, connections and reviewed capture are in development. Encrypted projects are an experimental preview with persistent local working drafts; native AI/speech execution and collaboration still need validation or implementation.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 24)
            Text("Local first  ·  Markdown underneath  ·  Made for Mac")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(36)
        .onAppear {
            guard !reduceMotion else { return }
            logoRotates = true
            logoBreathes = true
        }
    }

    private func moduleCard(
        title: String, symbol: String, subtitle: String,
        badge: String, enabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 17) {
                HStack {
                    Image(systemName: symbol).font(.system(size: 22))
                    Spacer()
                    Text(badge).font(.caption)
                }
                .foregroundStyle(enabled ? FolioStyle.gold : .secondary)
                Text(title).font(.system(size: 23, weight: .semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(24)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 170, alignment: .leading)
            .background(enabled ? FolioStyle.gold.opacity(0.045) : Color.white.opacity(0.02))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(enabled ? FolioStyle.gold.opacity(contrast == .increased ? 1 : 0.5) : .white.opacity(contrast == .increased ? 0.5 : 0.1)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .pointerHoverCursor(enabled: enabled)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityLabel(title)
        .accessibilityHint(enabled ? "Open FolioNotes and choose a local project folder" : "Unavailable in the initial release")
    }
}
