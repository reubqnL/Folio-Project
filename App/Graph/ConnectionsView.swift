import SwiftUI
import FolioCore

struct ConnectionsView: View {
    @Bindable var session: WorkspaceSession
    @Bindable var graph: GraphController
    let isActive: Bool

    private var hasRelationships: Bool {
        graph.catalogue?.edges.isEmpty == false
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Connections")
                    .font(.title2.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 8)
                if hasRelationships {
                    Picker("Connection range", selection: Binding(get: { graph.hops }, set: { graph.setHops($0) })) {
                        Text("Direct").tag(1)
                        Text("Extended").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 150)
                    .fixedSize()
                    .help("Direct shows items one link away. Extended also includes items two links away.")
                    Button { graph.showList.toggle() } label: {
                        Label(graph.showList ? "Graph" : "List", systemImage: graph.showList ? "point.3.connected.trianglepath.dotted" : "list.bullet")
                    }
                    .help(graph.showList ? "Show the graph" : "Show connected items as a list")
                    .fixedSize()
                }
                Button { graph.rebuild() } label: { Image(systemName: "arrow.clockwise") }
                    .help("Refresh connections from your notes and roadmap")
                    .accessibilityLabel("Refresh connections")
                    .disabled(graph.isBuilding)
                    .fixedSize()
            }
            .padding(18)
            Divider()

            if graph.catalogue == nil {
                ContentUnavailableView {
                    Label(graph.isBuilding ? "Reading your links…" : "Preparing connections…", systemImage: "point.3.connected.trianglepath.dotted")
                } description: {
                    Text(graph.failure ?? "Folio checks the links in your notes and roadmap. It doesn’t invent connections.")
                } actions: {
                    if let failure = graph.failure {
                        Button("Try again") { graph.rebuild() }
                            .disabled(graph.isBuilding || !isActive)
                        Text(failure).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !hasRelationships {
                noConnectionsView
            } else {
                HStack(spacing: 14) {
                    Label("Notes", systemImage: "circle.fill").foregroundStyle(.blue).fixedSize()
                    Label("Roadmap", systemImage: "square.fill").foregroundStyle(FolioStyle.gold).fixedSize()
                    Text("Only links you create are shown.").foregroundStyle(.secondary).lineLimit(1)
                    Spacer(minLength: 8)
                    Text("\(graph.catalogue?.nodes.count ?? 0) items · \(graph.catalogue?.edges.count ?? 0) links")
                        .foregroundStyle(.secondary).lineLimit(1).fixedSize()
                }
                .font(.caption)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)

                if let failure = graph.failure {
                    HStack(spacing: 10) {
                        Text(failure).font(.caption).lineLimit(3).layoutPriority(-1)
                        Spacer(minLength: 8)
                        Button("Show list") { graph.showList = true }.fixedSize()
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.08))
                }

                HStack(spacing: 0) {
                    Group {
                        if graph.showList { connectionList }
                        else { spatialView }
                    }
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    Divider()
                    inspector
                        .frame(minWidth: 240, idealWidth: 265, maxWidth: 300)
                        .frame(maxHeight: .infinity)
                        .clipped()
                }

                Divider()
                HStack(spacing: 10) {
                    if let projection = graph.projection, projection.omittedNodes > 0 {
                        Text("Some items are grouped to keep the graph readable.")
                            .font(.caption).lineLimit(1).truncationMode(.tail).layoutPriority(-1)
                    } else {
                        Text("Select an item to inspect it; choose Open to navigate.")
                            .font(.caption).lineLimit(1).layoutPriority(-1)
                    }
                    Spacer(minLength: 8)
                    if let catalogue = graph.catalogue, catalogue.unresolvedLinks > 0 || catalogue.omittedNoteBodies > 0 {
                        Text("Some links or note contents need review")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                            .help("Ambiguous or missing link targets aren’t guessed. Very large or unreadable notes may be skipped.")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if isActive { graph.buildIfNeeded() } }
        .onChange(of: isActive) { _, active in if active { graph.buildIfNeeded() } }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in if isActive { graph.adaptBudget() } }
    }

    private var noConnectionsView: some View {
        let itemCount = graph.catalogue?.nodes.count ?? 0
        let itemDescription = itemCount == 1 ? "1 item" : "\(itemCount) items"
        return ContentUnavailableView {
            Label(itemCount == 0 ? "Nothing to connect yet" : "No links yet",
                  systemImage: "point.3.connected.trianglepath.dotted")
        } description: {
            Text(itemCount == 0
                 ? "Add a note or roadmap item first."
                 : "This project has \(itemDescription), but none are linked. Add a [[Note title]] link in a note, or link a roadmap item to a note. Connections only shows links you create.")
        } actions: {
            Button("Go to Notes") { session.setWorkspaceSection(.notes) }
                .buttonStyle(.borderedProminent)
            Button("Go to Roadmap") { session.setWorkspaceSection(.roadmap) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var spatialView: some View {
        VStack(spacing: 0) {
            // Icon buttons with tooltips rather than four text buttons: the row
            // has to survive a normal window without wrapping or clipping.
            HStack(spacing: 10) {
                Toggle("3D exploration", isOn: Binding(get: { graph.camera.threeDimensional }, set: { graph.camera.threeDimensional = $0 }))
                    .toggleStyle(.switch)
                    .lineLimit(1)
                    .fixedSize()
                    .help("Optional 3D view. The 2D graph stays the default.")
                Button { graph.resetCamera() } label: { Image(systemName: "arrow.counterclockwise") }
                    .help("Reset the graph view")
                    .accessibilityLabel("Reset view")
                    .fixedSize()
                Button { graph.resetClusters() } label: { Image(systemName: "square.grid.3x3") }
                    .help("Collapse expanded groups")
                    .accessibilityLabel("Collapse groups")
                    .disabled(graph.expanded.isEmpty)
                    .fixedSize()
                Spacer(minLength: 8)
                Button { graph.camera.zoom /= 1.15; graph.camera.sanitise() } label: { Image(systemName: "minus.magnifyingglass") }
                    .help("Zoom out")
                    .accessibilityLabel("Zoom out")
                    .fixedSize()
                Text("\(Int(graph.camera.zoom * 100))%").font(.caption.monospacedDigit()).lineLimit(1).fixedSize()
                Button { graph.camera.zoom *= 1.15; graph.camera.sanitise() } label: { Image(systemName: "plus.magnifyingglass") }
                    .help("Zoom in")
                    .accessibilityLabel("Zoom in")
                    .fixedSize()
            }.controlSize(.small).padding(12)
            GeometryReader { geometry in
                ZStack {
                    if isActive {
                        MetalGraphView(graph: graph, openSelection: { session.openGraphSelection() })
                    } else { FolioStyle.canvas }
                    ForEach(labelNodes) { node in
                        if let position = graph.positions[node.id] {
                            let point = graph.camera.project(position, width: geometry.size.width, height: geometry.size.height)
                            Text(node.title).font(.system(size: 11, weight: node.id == graph.focus ? .semibold : .regular))
                                .foregroundStyle(node.id == graph.selected ? FolioStyle.gold : .secondary)
                                .lineLimit(1).padding(.horizontal, 5).padding(.vertical, 2)
                                .background(FolioStyle.canvas.opacity(0.85))
                                .position(x: point.x, y: point.y + 22)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                }.clipped()
            }
            Text(graph.camera.threeDimensional ? "Drag to orbit · Shift-drag/two-finger scroll to pan · pinch to zoom" : "Drag/two-finger scroll to pan · pinch or Option-scroll to zoom · 3D is optional")
                .font(.caption2).foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .help("Drag or two-finger scroll to pan. Pinch, or Option-scroll, to zoom.")
                .padding(10)
        }
    }
    private var labelNodes: [GraphNode] {
        let nodes = graph.projection?.nodes ?? []
        if nodes.count <= 32 { return nodes }
        return nodes.filter { $0.id == graph.selected || $0.id == graph.focus || $0.kind == .cluster }
    }
    private var connectionList: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Filter connected items", text: $graph.listFilter).textFieldStyle(.roundedBorder)
            HStack(spacing: 8) {
                Text("Items connected within the selected range.")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(2).layoutPriority(-1)
                Spacer(minLength: 8)
                if !graph.listFilter.isEmpty {
                    Button("Clear Filter") { graph.listFilter = "" }.controlSize(.small).fixedSize()
                }
            }
            if graph.listNodes.isEmpty {
                // An empty list has to say why it is empty: a term that matches
                // nothing and a project with no links at all are different
                // situations and need different next steps.
                ContentUnavailableView {
                    Label(graph.listFilter.isEmpty ? "Nothing is linked yet" : "No connected item matches",
                          systemImage: graph.listFilter.isEmpty ? "point.3.connected.trianglepath.dotted" : "magnifyingglass")
                } description: {
                    Text(graph.listFilter.isEmpty
                         ? "No connected items are in this range. Link notes with [[Note title]], or link a roadmap item to a note."
                         : "No connected item matches \u{201C}\(graph.listFilter)\u{201D}. Clear the filter to see all \(graph.logical?.nodes.count ?? 0) items.")
                }
            } else {
                List(graph.listNodes) { node in
                    Button { graph.inspect(node.id) } label: {
                        HStack {
                            Image(systemName: node.kind == .note ? "doc.text" : "checklist")
                                .foregroundStyle(node.kind == .note ? Color.blue : FolioStyle.gold)
                            VStack(alignment: .leading, spacing: 4) { Text(node.title); Text(node.group).font(.caption).foregroundStyle(.secondary) }
                            Spacer()
                            if node.isMissing { Text("Missing").font(.caption).foregroundStyle(.orange) }
                            if node.id == graph.selected { Image(systemName: "checkmark") }
                        }.padding(.vertical, 5)
                    }.buttonStyle(.plain)
                }
            }
        }.padding(16)
    }
    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("SELECTED ITEM").font(.caption2.weight(.semibold)).tracking(1.3).foregroundStyle(.secondary)
                if let node = graph.selectedNode {
                    Text(node.title).font(.title3.weight(.semibold))
                    Text(node.group).font(.caption).foregroundStyle(.secondary)
                    if node.kind == .cluster {
                        Text("\(node.members.count) items are grouped here to keep the graph readable. Expanding changes only the view.").font(.callout).foregroundStyle(.secondary)
                        Button("Expand Group") { graph.expandSelectedCluster() }.buttonStyle(.borderedProminent)
                        Button("Show Full List") { graph.showList = true }
                    } else {
                        Button(node.kind == .note ? "Open Note" : "Open Roadmap Item") { session.openGraphSelection() }
                            .buttonStyle(.borderedProminent).disabled(node.isMissing)
                        Button("Explore from here") { graph.focusHere(node.id) }
                        Divider()
                        Text("DIRECT CONNECTIONS").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        ForEach(graph.selectedConnections) { edge in
                            let other = edge.from == node.id ? edge.to : edge.from
                            let related = graph.catalogue?.nodes[other]
                            Button { graph.inspect(other) } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(related?.title ?? "Unresolved entity").font(.callout)
                                    Text(relationLabel(edge, selected: node.id)).font(.caption2).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain).padding(.vertical, 4)
                        }
                    }
                } else { Text("Select an entity to inspect its relationships. The editor will not change until you choose Open.").font(.callout).foregroundStyle(.secondary) }
                if let notice = graph.notice { Text(notice).font(.caption).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
            }.padding(20).frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }.background(FolioStyle.sidebar)
    }
    private func relationLabel(_ edge: GraphEdge, selected: GraphEntityID) -> String {
        switch edge.kind {
        case .noteLink: return edge.from == selected ? "Links to this note" : "Backlink from this note"
        case .taskNote: return "Explicit task–note link"
        case .dependency: return edge.from == selected ? "Required before this successor" : "Depends on this prerequisite"
        }
    }
}
