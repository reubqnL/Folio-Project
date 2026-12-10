import SwiftUI
import FolioCore

struct TaskEditorView: View {
    @Bindable var session: WorkspaceSession
    @Bindable var planning: RoadmapController
    let request: TaskEditRequest
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var detail = ""
    @State private var status: RoadmapStatus = .backlog
    @State private var kind: RoadmapItemKind = .task
    @State private var start = ""
    @State private var due = ""
    @State private var links = Set<UUID>()
    @State private var message: String?
    @State private var creating = false
    @State private var showAdvancedOptions = false
    @State private var newID = UUID()
    @FocusState private var titleFocused: Bool

    var body: some View {
        Group {
            if request.item == nil {
                quickCreate
            } else {
                editForm
            }
        }
        .interactiveDismissDisabled(creating)
        .onAppear {
            if let item = request.item {
                title = item.title
                detail = item.detail
                status = item.status
                kind = item.kind
                start = item.start.map(RoadmapDateFormat.display) ?? ""
                due = item.due.map(RoadmapDateFormat.display) ?? ""
                links = Set(item.linkedNoteIDs)
            }
            titleFocused = true
        }
    }

    /// The first task needs only a name. Advanced fields stay available, but
    /// they do not block someone from getting a useful roadmap started.
    private var quickCreate: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add a task")
                .font(.title2.weight(.semibold))
            Text("It’ll start in Backlog. Add dates, details or linked notes later if you need them.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if showAdvancedOptions {
                ScrollView { itemFields }
                    .frame(height: 360)
            } else {
                TextField("Task name", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocused)
            }

            if let message {
                Text(message).font(.caption).foregroundStyle(.orange)
            }

            HStack {
                Button(showAdvancedOptions ? "Fewer options" : "More options…") {
                    showAdvancedOptions.toggle()
                }
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(creating)
                Button(kind == .task ? "Add task" : "Add milestone") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(creating || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 520, height: showAdvancedOptions ? 590 : 250)
    }

    private var editForm: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit roadmap item")
                .font(.title2.weight(.semibold))
            ScrollView { itemFields }
            if let message {
                Text(message).font(.caption).foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(creating)
                Button("Save changes") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(creating || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 610, height: 660)
    }

    private var itemFields: some View {
        Form {
            TextField("Title", text: $title).focused($titleFocused)
            Picker("Type", selection: $kind) {
                Text("Task").tag(RoadmapItemKind.task)
                Text("Milestone").tag(RoadmapItemKind.milestone)
            }
            Picker("Status", selection: $status) {
                ForEach(RoadmapStatus.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            TextField("Start date · DD-MM-YYYY", text: formattedDateBinding($start))
            TextField("Due date · DD-MM-YYYY", text: formattedDateBinding($due))
            Text("Dates are optional. Leave both blank to keep the item unscheduled.")
                .font(.caption).foregroundStyle(.secondary)
            VStack(alignment: .leading) {
                Text("Details").font(.caption)
                TextEditor(text: $detail).font(.body).frame(height: 110)
            }
            Section("Linked notes") {
                if session.notes.isEmpty {
                    Text("Create a Markdown note first to link it.").foregroundStyle(.secondary)
                }
                ForEach(session.notes) { note in
                    Toggle(isOn: Binding(get: { links.contains(note.id) }, set: { selected in
                        if selected { links.insert(note.id) } else { links.remove(note.id) }
                    })) {
                        VStack(alignment: .leading) {
                            Text(note.title)
                            Text(note.relativePath).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func formattedDateBinding(_ value: Binding<String>) -> Binding<String> {
        Binding(
            get: { value.wrappedValue },
            set: { value.wrappedValue = RoadmapDateFormat.editing($0) }
        )
    }

    private func save() {
        do {
            let startDay = try RoadmapDateFormat.parse(start)
            let dueDay = try RoadmapDateFormat.parse(due)
            let item = RoadmapItem(
                id: request.item?.id ?? newID,
                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                detail: detail,
                status: status,
                kind: kind,
                start: startDay,
                due: dueDay,
                linkedNoteIDs: links.sorted { $0.uuidString < $1.uuidString }
            )
            let edit: RoadmapEdit = request.item == nil ? .create(item) : .update(item)
            creating = true
            Task { @MainActor in
                defer { creating = false }
                if await planning.submit(edit, base: request.base) {
                    planning.selectedIDs = [item.id]
                    dismiss()
                } else {
                    message = planning.failure
                }
            }
        } catch {
            message = error.localizedDescription
        }
    }
}
