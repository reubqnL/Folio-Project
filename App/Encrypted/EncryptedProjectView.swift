import SwiftUI
import FolioCore

struct EncryptedProjectView: View {
    @Bindable var controller: EncryptedProjectController
    @FocusState private var isCredentialFocused: Bool
    let onBack: () -> Void
    let onHome: () -> Void
    let onImportCurrent: (() -> Void)?
    let copyIsPreparing: Bool
    let copyCompleted: Int
    let copyTotal: Int
    let copyMessage: String
    let onCancelCopy: (() -> Void)?

    init(controller: EncryptedProjectController, onBack: @escaping () -> Void,
         onHome: @escaping () -> Void, onImportCurrent: (() -> Void)? = nil,
         copyIsPreparing: Bool = false,
         copyCompleted: Int = 0, copyTotal: Int = 0, copyMessage: String = "",
         onCancelCopy: (() -> Void)? = nil) {
        self.controller = controller
        self.onBack = onBack
        self.onHome = onHome
        self.onImportCurrent = onImportCurrent
        self.copyIsPreparing = copyIsPreparing
        self.copyCompleted = copyCompleted
        self.copyTotal = copyTotal
        self.copyMessage = copyMessage
        self.onCancelCopy = onCancelCopy
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .background {
            FolioStyle.canvas
                .contentShape(Rectangle())
                .onTapGesture {
                    if controller.phase == .opening {
                        isCredentialFocused = false
                    }
                }
        }
        .alert("Encrypted project", isPresented: Binding(
            get: { controller.errorMessage != nil },
            set: { if !$0 { controller.errorMessage = nil } }
        )) {
            Button("OK") { controller.errorMessage = nil }
        } message: {
            Text(controller.errorMessage ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Label("Projects", systemImage: "chevron.left")
                    .font(.callout)
                    .foregroundStyle(FolioStyle.gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointerHoverCursor()
            .help("Back to FolioNotes project choices")
            .disabled(controller.isUnlocking)
            Button(action: onHome) {
                Label("Home", systemImage: "house")
                    .font(.callout)
                    .foregroundStyle(FolioStyle.gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointerHoverCursor()
            .help("Go to the Folio home page")
            .disabled(controller.isUnlocking)
            Image(systemName: "lock.doc.fill").foregroundStyle(FolioStyle.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text(controller.isUnlocked ? controller.displayName : "Encrypted project").font(.headline)
                Text("FolioNotes · Encrypted project (.rdm) · experimental")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if controller.isUnlocked {
                Button("Lock") { Task { await controller.lock() } }
                    .keyboardShortcut("l", modifiers: [.command, .option])
                    .disabled(controller.isCheckpointing)
            }
        }
        .padding(.horizontal, 22).padding(.vertical, 14)
    }

    @ViewBuilder
    private var content: some View {
        switch controller.phase {
        case .idle: idleView
        case .creating: createView
        case .opening: openView
        case .recoveryReview: recoveryReview
        case .unlocked: unlockedView
        }
    }

    private var idleView: some View {
        VStack(spacing: 16) {
            Spacer()
            EncryptedLockHero()
                .frame(height: 170)
            Text(controller.fileURL == nil ? "Open an encrypted project" : "Project locked")
                .font(.largeTitle.weight(.semibold))
            Text("Choose the folder containing the encrypted .rdm file. Folio asks for your passphrase before showing its notes.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)

            if copyIsPreparing {
                VStack(alignment: .leading, spacing: 9) {
                    ProgressView(value: copyTotal > 0 ? Double(copyCompleted) : nil,
                                 total: copyTotal > 0 ? Double(copyTotal) : 1)
                    HStack {
                        Text(copyTotal > 0 ? "Read \(copyCompleted) of \(copyTotal) notes" : copyMessage)
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if let onCancelCopy {
                            Button("Cancel", action: onCancelCopy)
                                .buttonStyle(.borderless)
                        }
                    }
                }
                .frame(maxWidth: 520)
            } else {
                Button(controller.fileURL == nil ? "Choose encrypted project…" : "Choose project to unlock…") {
                    controller.chooseToOpen()
                }
                .buttonStyle(.borderedProminent)
                .pointerHoverCursor()
            }

            Text("Experimental preview · not for sensitive material")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var createView: some View {
        credentialCard(title: "Create encrypted project", subtitle: "The passphrase unlocks this .rdm file. It is not saved by Folio.") {
            TextField("Project name", text: $controller.projectName)
                .textFieldStyle(.roundedBorder)
            if let folder = controller.chosenFolder {
                // Names the exact folder and file rather than leaving the user
                // to infer it, since the file is written beside a hidden
                // working folder that Folio also creates.
                Text("Creates “\(controller.plannedArchiveName)” in \(folder.path), with its encrypted working copy in a .folio folder beside it.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            SecureField("Passphrase", text: $controller.passphrase)
                .textFieldStyle(.roundedBorder)
                .textContentType(.newPassword)
            SecureField("Confirm passphrase", text: $controller.confirmation)
                .textFieldStyle(.roundedBorder)
                .textContentType(.newPassword)
            Toggle("Save passphrase in this Mac’s Keychain", isOn: $controller.rememberPassphrase)
                .toggleStyle(.checkbox)
                .pointerHoverCursor()
                .help("When selected, Folio saves this passphrase for this exact file location. This is optional convenience storage; recovery codes are never saved.")
            Text("This is optional convenience storage bound to this exact file path. Recovery codes are never stored there.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Cancel") { Task { await controller.close() } }
                Spacer()
                Button("Create") { Task { await controller.create() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(controller.passphrase.isEmpty || controller.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    @ViewBuilder
    private var openView: some View {
        if controller.rdmChoices.isEmpty {
            credentialCard(
                title: "Unlock encrypted project",
                subtitle: "Enter the passphrase to unlock your notes.",
                width: 560,
                showLockHero: true,
                onBackgroundTap: { isCredentialFocused = false }
            ) {
                if let notice = controller.notice {
                    Text(notice).font(.caption).foregroundStyle(FolioStyle.gold)
                        .fixedSize(horizontal: false, vertical: true)
                        .onTapGesture { isCredentialFocused = false }
                }
                if controller.credentialMode == .passphrase {
                    SecureField("Passphrase", text: $controller.passphrase)
                        .textFieldStyle(.roundedBorder)
                        .textContentType(.password)
                        .focused($isCredentialFocused)
                        .disabled(controller.isUnlocking)
                    Toggle("Save passphrase in this Mac’s Keychain", isOn: $controller.rememberPassphrase)
                        .toggleStyle(.checkbox)
                        .help("When selected, Folio saves this passphrase for this exact file location.")
                        .pointerHoverCursor(enabled: !controller.isUnlocking)
                        .disabled(controller.isUnlocking)
                        .onChange(of: controller.rememberPassphrase) { isCredentialFocused = false }
                    HStack(spacing: 18) {
                        Button("Use saved passphrase") {
                            isCredentialFocused = false
                            Task { await controller.useSavedPassphrase() }
                        }
                            .buttonStyle(.borderless)
                            .foregroundStyle(FolioStyle.gold)
                            .pointerHoverCursor(enabled: !controller.isUnlocking)
                            .disabled(controller.isUnlocking)
                        Button("Forget saved passphrase") {
                            isCredentialFocused = false
                            controller.forgetSavedPassphrase()
                        }
                            .buttonStyle(.borderless)
                            .foregroundStyle(FolioStyle.gold)
                            .pointerHoverCursor(enabled: !controller.isUnlocking)
                            .disabled(controller.isUnlocking)
                    }
                    .onTapGesture { isCredentialFocused = false }
                    HStack {
                        Button("Use recovery code instead") {
                            isCredentialFocused = false
                            controller.useRecoveryCode()
                        }
                            .buttonStyle(.borderless)
                            .foregroundStyle(FolioStyle.gold)
                            .pointerHoverCursor(enabled: !controller.isUnlocking)
                            .disabled(controller.isUnlocking)
                        Spacer()
                        Button {
                            isCredentialFocused = false
                            Task { await controller.unlock() }
                        } label: {
                            HStack(spacing: 8) {
                                if controller.isUnlocking { ProgressView().controlSize(.small) }
                                Text(controller.isUnlocking ? "Unlocking…" : "Unlock")
                            }
                            .frame(minWidth: 96)
                        }
                        .buttonStyle(.borderedProminent)
                        .pointerHoverCursor(enabled: !controller.isUnlocking)
                        .keyboardShortcut(.defaultAction)
                        .disabled(controller.passphrase.isEmpty || controller.isUnlocking)
                    }
                    .onTapGesture { isCredentialFocused = false }
                } else {
                    TextField("Recovery code", text: $controller.recoveryCode)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .focused($isCredentialFocused)
                        .disabled(controller.isUnlocking)
                    HStack {
                        Button("Use passphrase instead") {
                            isCredentialFocused = false
                            controller.usePassphrase()
                        }
                            .buttonStyle(.borderless)
                            .foregroundStyle(FolioStyle.gold)
                            .pointerHoverCursor(enabled: !controller.isUnlocking)
                            .disabled(controller.isUnlocking)
                        Spacer()
                        Button {
                            isCredentialFocused = false
                            Task { await controller.unlock() }
                        } label: {
                            HStack(spacing: 8) {
                                if controller.isUnlocking { ProgressView().controlSize(.small) }
                                Text(controller.isUnlocking ? "Recovering…" : "Recover and unlock")
                            }
                            .frame(minWidth: 136)
                        }
                        .buttonStyle(.borderedProminent)
                        .pointerHoverCursor(enabled: !controller.isUnlocking)
                        .keyboardShortcut(.defaultAction)
                        .disabled(controller.recoveryCode.isEmpty || controller.isUnlocking)
                    }
                    .onTapGesture { isCredentialFocused = false }
                }
            }
            .task(id: controller.credentialMode) {
                await Task.yield()
                isCredentialFocused = true
            }
        } else {
            archiveChooser
        }
    }

    /// Shown when the chosen folder holds more than one `.rdm`.
    ///
    /// Folio asks for a folder rather than a file because a project needs its
    /// neighbouring working folder, and a folder can hold several projects. It
    /// asks which one instead of picking for the user.
    private var archiveChooser: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Which encrypted project?").font(.title2.weight(.semibold))
            Text("This folder holds more than one .rdm file. Choose the one to unlock.")
                .font(.callout).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(controller.rdmChoices, id: \.self) { url in
                    Button {
                        controller.selectArchive(url)
                    } label: {
                        HStack {
                            Image(systemName: "lock.doc")
                            Text(url.lastPathComponent)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.bordered)
                }
            }
            Button("Cancel") { Task { await controller.close() } }
                .buttonStyle(.borderless)
        }
        .padding(26).frame(width: 520).background(FolioStyle.editor)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.12)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var recoveryReview: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Label("Store this recovery code securely", systemImage: "exclamationmark.triangle.fill")
                .font(.title2.weight(.semibold)).foregroundStyle(FolioStyle.gold)
            Text("Folio will not save this code, put it in the archive, or copy it automatically. If you lose both the passphrase and this code, the project cannot be opened.")
                .foregroundStyle(.secondary)
            if let notice = controller.notice {
                Text(notice).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(controller.pendingRecoveryCode ?? "Unavailable")
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(FolioStyle.editor)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            HStack {
                Button("Lock and discard") { Task { await controller.lock() } }
                Spacer()
                Button("I stored it securely") { controller.acknowledgeRecoveryCode() }
                    .buttonStyle(.borderedProminent)
            }
            Spacer()
        }
        .padding(32).frame(maxWidth: 700, maxHeight: .infinity, alignment: .center)
    }

    /// The drafts the encrypted working copy is holding that are not the one
    /// open in the editor.
    ///
    /// Without this the store's other drafts were unreachable: Folio said more
    /// were preserved and offered no way to see, open or discard them, and
    /// because discarding removes a draft from the store, the only way to reach
    /// an older one was to destroy the newer ones first.
    private var preservedDraftsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("Preserved drafts (\(controller.preservedDrafts.count))", systemImage: "doc.on.doc")
                    .font(.callout.weight(.semibold))
                Spacer()
            }
            Text("Folio keeps unfinished drafts here if you leave them open. Save a note to add its changes to the project.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(controller.preservedDraftsNewestFirst) { draft in
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draft.path).font(.callout.weight(.medium))
                            .lineLimit(1).truncationMode(.middle)
                        Text(preservedDraftSummary(draft))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if draft.id == controller.openDraftID {
                        // Shown so the list is the complete set, but it is
                        // already open: there is nothing to switch to and
                        // discarding it is what Discard in the editor does.
                        Label("In editor", systemImage: "pencil")
                            .font(.caption2).foregroundStyle(FolioStyle.gold)
                    } else {
                        Button("Open") { controller.openPreservedDraft(draft.id) }
                            .disabled(controller.draftSwitchBlockedReason != nil)
                        // Removing a draft is a write to the working store, and
                        // the store refuses writes until inconsistent copies
                        // are reviewed. Disable rather than fail with an error.
                        Button("Discard") { Task { await controller.discardPreservedDraft(draft.id) } }
                            .disabled(controller.needsWorkingReview)
                    }
                }
                .padding(10)
                .background(FolioStyle.editor)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.08)))
            }
            if let reason = controller.draftSwitchBlockedReason {
                Text(reason)
                    .font(.caption).foregroundStyle(FolioStyle.gold)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.1)))
    }

    private func preservedDraftSummary(_ draft: RDMWorkingDraft) -> String {
        let characters = draft.markdown.count
        let saved = Date(timeIntervalSince1970: Double(draft.updatedAt) / 1000)
        return "\(characters) character(s) · last written \(saved.formatted(date: .abbreviated, time: .shortened))"
    }

    private var unlockedView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Notes").font(.title2.weight(.semibold))
                    Text(controller.displayName).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("New note") { controller.beginNewNote() }
                    .buttonStyle(.borderedProminent)
                    .disabled(controller.isCheckpointing || controller.hasDraft)
            }

            // This short status stays visible; the technical explanation is
            // tucked away unless someone needs to understand storage details.
            Text(controller.userFacingSaveStatus)
                .font(.caption).foregroundStyle(FolioStyle.gold)
                .help(controller.durabilityExplanation)
            if let notice = controller.notice {
                Text(notice).font(.caption).foregroundStyle(.secondary)
            }
            if controller.needsWorkingReview {
                Button("Review local working copies") { Task { await controller.resolveWorkingStateNow() } }
                    .buttonStyle(.bordered)
            }
            if !controller.draftsPendingReview.isEmpty {
                preservedDraftsCard
            }

            HStack {
                TextField("Filter notes (optional)", text: $controller.query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await controller.search() } }
                    .onChange(of: controller.query) { controller.searchQueryDidChange() }
                Button("Search") { Task { await controller.search() } }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(controller.hasSearched ? "Search results" : "All notes")
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    List(controller.visibleNotes, selection: $controller.selectedNoteID) { note in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(note.path)
                                .lineLimit(1)
                                .help(note.path)
                            if let excerpt = controller.searchHits.first(where: { $0.id == note.id })?.excerpt {
                                Text(excerpt)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .tag(note.id)
                    }
                    .overlay {
                        if controller.visibleNotes.isEmpty {
                            ContentUnavailableView {
                                Label(
                                    controller.hasSearched ? "No matching notes" : "No notes yet",
                                    systemImage: "doc.text"
                                )
                            } description: {
                                Text(controller.hasSearched
                                     ? "Change or clear the filter to see other notes."
                                     : "Choose New note above to create your first note.")
                            } actions: {
                                if controller.hasSearched {
                                    Button("Clear filter") {
                                        controller.query = ""
                                        controller.searchQueryDidChange()
                                    }
                                }
                            }
                        }
                    }
                    .frame(minWidth: 240)
                }
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Note").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    notePreview
                }
            }

            DisclosureGroup("Storage and draft details") {
                Text(controller.durabilityExplanation + "\n\nDrafts and the search index are held in encrypted local storage. Search uses decrypted content in memory while the project is unlocked. This experimental build has not completed independent security review; do not use it for sensitive material.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            .font(.caption.weight(.medium))
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var notePreview: some View {
        Group {
            if controller.hasDraft {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("Note path", text: $controller.draftPath)
                            .textFieldStyle(.roundedBorder)
                            .font(.headline)
                            .onChange(of: controller.draftPath) { controller.draftTextDidChange() }
                        Spacer()
                        Button("Discard") { controller.cancelEditing() }
                        Button(controller.isCheckpointing ? "Saving…" : "Save note") {
                            Task { await controller.checkpointDraft() }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(controller.isCheckpointing)
                    }
                    Text("Folio keeps a protected local draft as you edit. Save note writes your changes into the project file.")
                        .font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: $controller.draftMarkdown)
                        .font(.system(.body, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(10).background(FolioStyle.editor)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .onChange(of: controller.draftMarkdown) { controller.draftTextDidChange() }
                }
                .padding(18)
            } else if let note = controller.selectedNote {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(note.path).font(.headline)
                        Spacer()
                        Button("Edit reviewed draft") { controller.beginEditingSelectedNote() }
                    }
                    ScrollView {
                        Text(note.markdown).font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.padding(22)
            } else {
                ContentUnavailableView("No note selected", systemImage: "doc.text")
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func credentialCard<Content: View>(title: String, subtitle: String,
                                               width: CGFloat = 520,
                                               showLockHero: Bool = false,
                                               onBackgroundTap: (() -> Void)? = nil,
                                               @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if showLockHero {
                EncryptedLockHero()
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)
            }
            Text(title).font(.title2.weight(.semibold))
                .onTapGesture { onBackgroundTap?() }
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
                .onTapGesture { onBackgroundTap?() }
            content()
        }
        .padding(26).frame(width: width)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(FolioStyle.editor)
                .contentShape(Rectangle())
                .onTapGesture { onBackgroundTap?() }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.12)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
