import SwiftUI
import AppKit
import FolioCore

private let timelineDayWidth: CGFloat = 32

private struct TimelineMonthSegment: Identifiable {
    let key: String
    let label: String
    var dayCount: Int
    var id: String { key }
}

struct RoadmapView: View {
    @Bindable var session: WorkspaceSession
    @Bindable var planning: RoadmapController
    @State private var prerequisite: UUID?
    @State private var filter = ""
    @State private var showingTimelineCalendar = false
    @State private var hoveringDeleteItemID: UUID?
    @State private var hoveringViewPicker = false
    @State private var hoveringAddTask = false

    var body: some View {
        VStack(spacing: 0) {
            // Single-line text plus fixed-size controls: when the column is
            // narrow the label truncates instead of wrapping vertically, and no
            // control is compressed or pushed out of the window.
            HStack(spacing: 14) {
                Text("Roadmap").font(.title2.weight(.semibold)).lineLimit(1)
                Picker("Roadmap view", selection: $planning.presentation) {
                    Text("Timeline").tag(RoadmapPresentation.timeline)
                    Text("Kanban").tag(RoadmapPresentation.kanban)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 200)
                .fixedSize()
                .onHover { hoveringViewPicker = $0 }
                .shadow(color: .white.opacity(hoveringViewPicker ? 0.14 : 0), radius: 5)
                .handHoverCursor()
                Spacer(minLength: 8)
                    .overlay {
                        Rectangle()
                            .fill(.clear)
                            .contentShape(Rectangle())
                            .pointerHoverCursor()
                    }
                Button { Task { await planning.undo() } } label: { Image(systemName: "arrow.uturn.backward") }.help("Undo roadmap change")
                    .accessibilityLabel("Undo roadmap change")
                    .disabled(!planning.history.canUndo || planning.hasUnwrittenChanges)
                    .fixedSize()
                    .handHoverCursor()
                Button { Task { await planning.redo() } } label: { Image(systemName: "arrow.uturn.forward") }.help("Redo roadmap change")
                    .accessibilityLabel("Redo roadmap change")
                    .disabled(!planning.history.canRedo || planning.hasUnwrittenChanges)
                    .fixedSize()
                    .handHoverCursor()
                Button("Add task") { planning.beginNew() }
                    .buttonStyle(.borderedProminent)
                    .disabled(planning.snapshot == nil || planning.isSaving)
                    .fixedSize()
                    .onHover { hoveringAddTask = $0 }
                    .shadow(color: FolioStyle.gold.opacity(hoveringAddTask ? 0.24 : 0), radius: 6)
                    .handHoverCursor()
            }
            .padding(18)
            Divider()
            if let failure = planning.failure {
                HStack { Label(failure, systemImage: "exclamationmark.triangle").font(.caption); Spacer(); Button("Reload") { Task { await planning.reload() } } }
                    .padding(10).background(Color.orange.opacity(0.08))
            }
            if let proposal = planning.pendingProposal { repairPanel(proposal) }
            if !planning.selectedIDs.isEmpty {
                HStack(spacing: 10) {
                    Text("\(planning.selectedIDs.count) selected").font(.caption).lineLimit(1)
                        .layoutPriority(-1)
                    Menu("Move…") { ForEach(RoadmapStatus.allCases, id: \.self) { status in Button(status.title) { Task { await planning.moveSelection(to: status) } } } }
                        .fixedSize()
                        .handHoverCursor()
                    Button("−1 day") { shift(-1) }.fixedSize().handHoverCursor()
                    Button("+1 day") { shift(1) }.fixedSize().handHoverCursor()
                    Button("Delete…") { confirmDelete() }.fixedSize().handHoverCursor()
                    Spacer(minLength: 8)
                    Button("Clear Selection") { planning.selectedIDs = [] }.fixedSize().handHoverCursor()
                }
                .controlSize(.small)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                Divider()
            }
            if planning.snapshot == nil {
                ContentUnavailableView("Roadmap unavailable", systemImage: "calendar", description: Text("Open a project or resolve its metadata error. No empty replacement file is created automatically."))
            } else if planning.document.items.isEmpty {
                ContentUnavailableView {
                    Label("Start your roadmap", systemImage: "calendar")
                } description: {
                    Text("Add one task to begin. You can add dates, details or note links later.")
                } actions: {
                    Button("Add your first task") { planning.beginNew() }
                        .buttonStyle(.borderedProminent)
                        .disabled(planning.isSaving)
                        .handHoverCursor()
                }
            } else {
                HStack(spacing: 0) {
                    Group { if planning.presentation == .timeline { timeline } else { board } }
                        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                    if let selected = planning.selectedItem {
                        Divider()
                        inspector(selected)
                            .frame(minWidth: 240, idealWidth: 270, maxWidth: 300)
                            .frame(maxHeight: .infinity)
                            .clipped()
                    }
                }
            }
            Divider()
            HStack(spacing: 10) {
                if planning.isSaving { ProgressView().controlSize(.small) }
                Text(planning.status).font(.caption).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 8)
                Text("\(planning.document.items.count) items · \(planning.document.dependencies.count) dependencies")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            }.padding(.horizontal, 16).padding(.vertical, 8)
        }
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        .transaction {
            $0.animation = nil
            $0.disablesAnimations = true
        }
        .sheet(item: $planning.editRequest) { request in TaskEditorView(session: session, planning: planning, request: request) }
        .onChange(of: planning.selectedIDs) { _, _ in prerequisite = nil }
    }

    private var timelineMonthSegments: [TimelineMonthSegment] {
        var segments: [TimelineMonthSegment] = []
        for offset in 0..<planning.windowDays {
            guard let day = try? planning.windowStart.adding(days: offset) else { continue }
            let key = "\(day.year)-\(day.month)"
            if segments.last?.key == key {
                segments[segments.count - 1].dayCount += 1
            } else {
                segments.append(.init(
                    key: key,
                    label: String(format: "%02d %04d", day.month, day.year),
                    dayCount: 1
                ))
            }
        }
        return segments
    }

    private var timeline: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { planning.shiftWindow(-14) } label: { Image(systemName: "chevron.left") }
                    .help("Show earlier dates")
                    .accessibilityLabel("Show earlier dates")
                    .handHoverCursor()
                Button {
                    showingTimelineCalendar.toggle()
                } label: {
                    Label(RoadmapDateFormat.display(planning.windowStart), systemImage: "calendar")
                        .font(.callout.monospacedDigit())
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(.bordered)
                .popover(isPresented: $showingTimelineCalendar, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        DatePicker(
                            "Timeline starts",
                            selection: Binding(
                                get: { RoadmapDateFormat.foundationDate(planning.windowStart) },
                                set: { planning.windowStart = RoadmapDateFormat.civilDay(from: $0) }
                            ),
                            displayedComponents: .date
                        )
                        .datePickerStyle(.graphical)
                        .environment(\.locale, Locale(identifier: "en_GB"))
                        Text("Date format: DD MM YYYY")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Spacer()
                            Button("Today") {
                                planning.windowStart = .today()
                                showingTimelineCalendar = false
                            }
                            .handHoverCursor()
                        }
                    }
                    .padding(12)
                    .frame(width: 310)
                }
                .help("Choose the first day shown in the timeline")
                .handHoverCursor()
                Button { planning.shiftWindow(14) } label: { Image(systemName: "chevron.right") }
                    .help("Show later dates")
                    .accessibilityLabel("Show later dates")
                    .handHoverCursor()
                Button("Today") { planning.windowStart = .today() }
                    .handHoverCursor()
                Spacer()
                Picker("Window", selection: $planning.windowDays) {
                    Text("6 weeks").tag(42)
                    Text("12 weeks").tag(84)
                    Text("Year").tag(365)
                }
                .labelsHidden()
                .frame(width: 115)
            }
            .controlSize(.small)
            .padding(12)
            HStack(alignment: .top, spacing: 0) {
                if let projection = try? TimelineProjection(document: planning.document, start: planning.windowStart, days: planning.windowDays) {
                    ScrollView([.horizontal, .vertical]) {
                        LazyVStack(spacing: 0) {
                            HStack(spacing: 0) {
                                Text("SCHEDULED")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 210, alignment: .leading)
                                HStack(spacing: 0) {
                                    ForEach(timelineMonthSegments) { segment in
                                        Text(segment.label)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .frame(width: CGFloat(segment.dayCount) * timelineDayWidth, alignment: .leading)
                                            .clipped()
                                    }
                                }
                            }
                            .frame(height: 24)
                            HStack(spacing: 0) {
                                Text("DAY")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 210, alignment: .leading)
                                HStack(spacing: 0) {
                                    ForEach(0..<planning.windowDays, id: \.self) { offset in
                                        let day = try? planning.windowStart.adding(days: offset)
                                        Text(day.map { String(format: "%02d", $0.day) } ?? "")
                                            .font(.system(size: 10, weight: offset % 7 == 0 ? .semibold : .regular).monospacedDigit())
                                            .foregroundStyle(offset % 7 == 0 ? .primary : .secondary)
                                            .frame(width: timelineDayWidth, alignment: .leading)
                                            .help(day.map(RoadmapDateFormat.display) ?? "Date unavailable")
                                    }
                                }
                            }
                            .frame(height: 22)
                            ForEach(projection.rows) { row in
                                if let item = planning.document.items.first(where: { $0.id == row.id }) {
                                    HStack(spacing: 0) {
                                        Button { planning.select(item.id, extending: true) } label: {
                                            HStack { Image(systemName: planning.selectedIDs.contains(item.id) ? "checkmark.circle.fill" : "circle"); Text(item.title).lineLimit(1); Spacer(minLength: 0) }
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                        .handHoverCursor()
                                        .frame(width: 210, alignment: .leading)
                                        ZStack(alignment: .leading) {
                                            HStack(spacing: 0) {
                                                ForEach(0..<planning.windowDays, id: \.self) { _ in
                                                    Rectangle().fill(Color.white.opacity(0.04)).frame(width: 1)
                                                    Color.clear.frame(width: timelineDayWidth - 1)
                                                }
                                            }
                                            Button { planning.select(item.id) } label: {
                                                if row.mark == .span {
                                                    RoundedRectangle(cornerRadius: 4).fill(statusColor(item.status).opacity(0.75))
                                                        .overlay(Text(item.title).font(.caption2).foregroundStyle(Color.black).lineLimit(1).padding(.horizontal, 5).allowsHitTesting(false))
                                                        .frame(width: max(12, CGFloat(row.lengthDays) * timelineDayWidth - 4), height: 24)
                                                } else {
                                                    Image(systemName: row.mark == .milestone ? "diamond.fill" : "circle.dotted")
                                                        .foregroundStyle(statusColor(item.status)).frame(width: timelineDayWidth, height: 24)
                                                }
                                            }
                                            .contentShape(Rectangle())
                                            .buttonStyle(.plain)
                                            .handHoverCursor()
                                            .offset(x: CGFloat(row.offsetDays) * timelineDayWidth)
                                            .help(scheduleLabel(item))
                                        }
                                        .frame(width: CGFloat(planning.windowDays) * timelineDayWidth, height: 43)
                                    }
                                    .background(planning.selectedIDs.contains(item.id) ? Color.white.opacity(0.04) : .clear)
                                    Divider()
                                }
                            }
                            if !projection.outsideWindowIDs.isEmpty {
                                Text("\(projection.outsideWindowIDs.count) scheduled items are outside this visible date window.")
                                    .font(.caption).foregroundStyle(.secondary).padding(12)
                            }
                        }.padding(12)
                    }
                } else {
                    // `try?` used to render nothing at all here, so a window
                    // that could not be projected produced a silently empty
                    // timeline with no way to tell that anything was wrong.
                    ContentUnavailableView {
                        Label("Timeline unavailable", systemImage: "calendar.badge.exclamationmark")
                    } description: {
                        Text("This date window cannot be shown. Press Today with a 6-week window to restore it. No dates in your roadmap have been changed.")
                    } actions: {
                        Button("Show Today") { planning.windowStart = .today(); planning.windowDays = 42 }
                    }
                }
                Divider()
                VStack(alignment: .leading, spacing: 10) {
                    HStack { Text("UNSCHEDULED").font(.caption.weight(.semibold)); Spacer(); Text("\(planning.document.unscheduled.count)").foregroundStyle(.secondary) }
                    Text("No dates invented. Select an item to schedule it.").font(.caption).foregroundStyle(.secondary)
                    ScrollView { LazyVStack(spacing: 9) { ForEach(planning.document.unscheduled) { item in card(item) } } }
                }.padding(12).frame(width: 235)
            }
            // The editor stays mounted underneath Roadmap, so its NSTextView can
            // otherwise leak an I-beam into empty timeline space. Scope arrow
            // feedback to the non-editable timeline content; child card actions
            // keep their own hand-cursor modifiers.
            .pointerHoverCursor()
        }
    }

    /// The items a board column actually displays. The column header used to
    /// count every item in that status while the body showed only the filtered
    /// ones, so a filter made the count contradict what was on screen.
    private func boardItems(_ status: RoadmapStatus) -> [RoadmapItem] {
        let all = planning.document.items(in: status)
        guard !filter.isEmpty else { return all }
        return all.filter { ($0.title + " " + $0.detail).localizedStandardContains(filter) }
    }
    private func boardCountLabel(_ status: RoadmapStatus) -> String {
        let total = planning.document.items(in: status).count
        let shown = boardItems(status).count
        return filter.isEmpty ? "\(total)" : "\(shown) of \(total)"
    }
    private var board: some View {
        VStack(spacing: 10) {
            TextField("Filter roadmap items", text: $filter).textFieldStyle(.roundedBorder).padding(.horizontal, 14).padding(.top, 12)
            if !filter.isEmpty, RoadmapStatus.allCases.allSatisfy({ boardItems($0).isEmpty }) {
                HStack(spacing: 8) {
                    Text("No roadmap item’s title or detail contains “\(filter)”.")
                        .font(.callout).foregroundStyle(.secondary).lineLimit(2).layoutPriority(-1)
                    Spacer(minLength: 8)
                    Button("Clear") { filter = "" }.controlSize(.small).fixedSize()
                }.padding(.horizontal, 14)
            }
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(RoadmapStatus.allCases, id: \.self) { status in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Circle().fill(statusColor(status)).frame(width: 7,height: 7)
                                Text(status.title).font(.headline)
                                Spacer()
                                Text(boardCountLabel(status)).foregroundStyle(.secondary).fixedSize()
                                    .help(filter.isEmpty ? "Items in this status" : "Shown of total, with a title filter applied")
                            }
                            ScrollView {
                                LazyVStack(spacing: 9) {
                                    ForEach(boardItems(status)) { item in card(item) }
                                }
                            }
                        }
                        .padding(12)
                        .frame(width: 245)
                        .frame(maxHeight: .infinity)
                        .background(Color.white.opacity(0.025))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .dropDestination(for: String.self) { payloads, _ in
                            guard let rawID = payloads.first, let id = UUID(uuidString: rawID),
                                  planning.document.items.contains(where: { $0.id == id }) else { return false }
                            Task { _ = await planning.submit(.move(ids: [id], status: status, before: nil)) }
                            return true
                        }
                    }
                }.padding(14)
            }
        }
    }
    private func card(_ item: RoadmapItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top) {
                Button { planning.select(item.id, extending: true) } label: {
                    Image(systemName: planning.selectedIDs.contains(item.id) ? "checkmark.square.fill" : "square")
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Select \(item.title) for bulk actions")
                Button { planning.select(item.id) } label: {
                    Text(item.title).font(.callout.weight(.semibold))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                if item.kind == .milestone { Image(systemName: "diamond").font(.caption) }
            }
            Text(scheduleLabel(item)).font(.caption2).foregroundStyle(.secondary)
            HStack {
                if !item.linkedNoteIDs.isEmpty { Label("\(item.linkedNoteIDs.count)", systemImage: "link").font(.caption2).foregroundStyle(.secondary) }
                Spacer()
                Menu("Move") {
                    ForEach(RoadmapStatus.allCases, id: \.self) { status in Button(status.title) { Task { _ = await planning.submit(.move(ids: [item.id], status: status, before: nil)) } } }
                    Divider()
                    Button("Move Up") { Task { await planning.moveItem(item.id, direction: -1) } }
                    Button("Move Down") { Task { await planning.moveItem(item.id, direction: 1) } }
                }.controlSize(.mini)
                Button { planning.beginEdit(item.id) } label: { Image(systemName: "pencil") }.buttonStyle(.plain).help("Edit item")
                    .accessibilityLabel("Edit \(item.title)")
                Button(role: .destructive) { confirmDelete([item.id]) } label: {
                    Image(systemName: "trash")
                        .padding(5)
                        .background {
                            Circle()
                                .fill(Color.red.opacity(hoveringDeleteItemID == item.id ? 0.14 : 0))
                                .shadow(color: Color.red.opacity(hoveringDeleteItemID == item.id ? 0.42 : 0), radius: 7)
                        }
                }
                .buttonStyle(.plain)
                .handHoverCursor()
                .onHover { hoveringDeleteItemID = $0 ? item.id : nil }
                .animation(.easeOut(duration: 0.14), value: hoveringDeleteItemID)
                .help("Delete item")
                .accessibilityLabel("Delete \(item.title)")
                .disabled(planning.isSaving || planning.pendingProposal != nil)
            }
        }.padding(11).background(planning.selectedIDs.contains(item.id) ? FolioStyle.gold.opacity(0.12) : FolioStyle.editor)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.08)))
            .contentShape(RoundedRectangle(cornerRadius: 6))
            .draggable(item.id.uuidString)
            .handHoverCursor()
    }
    private func inspector(_ item: RoadmapItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                Text("SELECTED ITEM").font(.caption2.weight(.semibold)).tracking(1.4).foregroundStyle(.secondary)
                Text(item.title).font(.title3.weight(.semibold))
                Text(item.status.title).foregroundStyle(statusColor(item.status))
                Text(scheduleLabel(item)).font(.caption).foregroundStyle(.secondary)
                if !item.detail.isEmpty { Text(item.detail).font(.callout) }
                Button("Edit Item…") { planning.beginEdit(item.id) }
                    .pointerHoverCursor()
                Button("Inspect Connections") { session.focusGraph(.task(item.id)) }
                    .pointerHoverCursor()
                Divider()
                Text("LINKED NOTES").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(item.linkedNoteIDs, id: \.self) { id in
                    let note = session.notes.first { $0.id == id }
                    Button(note?.title ?? "Missing linked note") { Task { await session.openNoteFromPlanning(id) } }
                        .handHoverCursor(enabled: note != nil)
                        .disabled(note == nil)
                }
                Divider()
                Text("MUST HAPPEN FIRST").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(planning.document.dependencies.filter { $0.successor == item.id }) { dependency in
                    HStack {
                        Text(planning.document.items.first { $0.id == dependency.predecessor }?.title ?? "Missing item").font(.callout)
                        Spacer()
                        Button { Task { _ = await planning.submit(.removeDependency(dependency.id)) } } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain)
                            .pointerHoverCursor()
                            .help("Remove prerequisite")
                            .accessibilityLabel("Remove prerequisite \(planning.document.items.first { $0.id == dependency.predecessor }?.title ?? "missing item")")
                    }
                }
                Text("Choose a task that must finish before \(item.title) can start.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Picker("Task to finish first", selection: $prerequisite) {
                    Text("Choose item…").tag(UUID?.none)
                    ForEach(planning.document.items.filter { candidate in
                        candidate.id != item.id && !planning.document.dependencies.contains {
                            $0.predecessor == candidate.id && $0.successor == item.id
                        }
                    }) { candidate in
                        Text(candidate.title).tag(Optional(candidate.id))
                    }
                }
                .pickerStyle(.menu)
                .pointerHoverCursor()
                Button("Add prerequisite") {
                    guard let prerequisite else { return }
                    let edit = RoadmapEdit.addDependency(.init(predecessor: prerequisite, successor: item.id))
                    Task {
                        if await planning.submit(edit), planning.pendingProposal == nil {
                            self.prerequisite = nil
                        }
                    }
                }
                .pointerHoverCursor()
                .help(prerequisite == nil ? "Choose a task to finish first" : "Add the selected prerequisite")
                .disabled(prerequisite == nil || planning.isSaving || planning.pendingProposal != nil)
                Text("Day-level finish-to-start: same-day handoff is allowed. Changes are never automatically cascaded through the project.")
                    .font(.caption2).foregroundStyle(.secondary)
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(FolioStyle.sidebar)
    }
    private func repairPanel(_ proposal: RoadmapProposal) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Review this change").font(.headline)
            let changed = proposal.document.items.filter { item in planning.document.items.first { $0.id == item.id } != item }
            Text("Tasks changed: \(changed.count) · Prerequisite rules after change: \(proposal.document.dependencies.count). Nothing is saved until you apply it.")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(proposal.issues.enumerated()), id: \.offset) { _, issue in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(issue.message).font(.caption).foregroundStyle(.orange)
                            ForEach(Array(RoadmapEngine.repairs(for: issue, in: proposal).enumerated()), id: \.offset) { _, repair in
                                Button(repairLabel(repair, document: proposal.document)) { planning.repair(repair) }.controlSize(.small)
                            }
                        }
                    }
                    ForEach(changed.prefix(20)) { item in Text(item.title + " · " + scheduleLabel(item) + " · " + item.status.title).font(.caption) }
                    if changed.count > 20 { Text("Additional changed items are retained in the proposal.").font(.caption2) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(maxHeight: 150)
            HStack {
                Button("Apply Reviewed Change") { Task { _ = await planning.applyPending() } }.disabled(!proposal.mayApply || planning.isSaving)
                Button("Rebase on Current File") { Task { await planning.rebasePending() } }.disabled(planning.isSaving)
                Button("Cancel Change") { planning.cancelProposal() }.disabled(planning.isSaving)
            }.controlSize(.small)
        }.padding(14).background(FolioStyle.gold.opacity(0.08))
    }
    private func repairLabel(_ repair: RoadmapRepair, document: RoadmapDocument) -> String {
        func title(_ id: UUID) -> String { document.items.first { $0.id == id }?.title ?? "Missing item" }
        switch repair {
        case .removeDependency(let id):
            if let edge = document.dependencies.first(where: { $0.id == id }) { return "Preview removal: \(title(edge.predecessor)) → \(title(edge.successor))" }
            return "Preview removing invalid dependency"
        case .startNoEarlier(let id, let day): return "Preview moving \(title(id)) to \(RoadmapDateFormat.display(day)) or later"
        case .swapDates(let id): return "Preview swapping dates for \(title(id))"
        case .collapseMilestone(let id): return "Preview making \(title(id)) a single-day milestone"
        }
    }
    private func scheduleLabel(_ item: RoadmapItem) -> String {
        if let start = item.start, let due = item.due { return start == due ? RoadmapDateFormat.display(start) : RoadmapDateFormat.display(start) + " → " + RoadmapDateFormat.display(due) }
        if let start = item.start { return "Start " + RoadmapDateFormat.display(start) + " · no due date" }
        if let due = item.due { return "Due " + RoadmapDateFormat.display(due) + " · no start date" }
        return "Unscheduled"
    }
    private func statusColor(_ status: RoadmapStatus) -> Color {
        switch status { case .backlog: .gray; case .ready: .blue; case .inProgress: FolioStyle.gold; case .blocked: .orange; case .done: .green }
    }
    private func shift(_ days: Int) { let ids = Array(planning.selectedIDs); Task { _ = await planning.submit(.shiftDates(ids: ids, days: days)) } }
    private func confirmDelete() {
        confirmDelete(Array(planning.selectedIDs))
    }
    private func confirmDelete(_ ids: [UUID]) {
        guard !ids.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = "Delete \(ids.count) roadmap item(s)?"
        alert.informativeText = "Associated dependency edges are removed. Linked Markdown notes are not deleted. The roadmap change can be undone in this session."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Delete Items")
        if alert.runModal() == .alertSecondButtonReturn {
            Task { _ = await planning.submit(.delete(ids)) }
        }
    }
}
