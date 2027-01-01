import Dust3DEditorModel
import SwiftUI

extension ComponentTreeRow {
    var sidebarSymbolName: String { component.isGroup ? "folder" : "square.stack.3d.up" }

    var sidebarAccessibilityLabel: String {
        component.isGroup ? "Group \(title)" : "Component \(title)"
    }
}

struct ComponentSidebar: View {
    let store: EditorStore
    @State private var disclosure: ComponentSidebarDisclosure

    init(store: EditorStore, disclosure: ComponentSidebarDisclosure = ComponentSidebarDisclosure()) {
        self.store = store
        _disclosure = State(initialValue: disclosure)
    }

    var body: some View {
        let deletionSnapshot = store.snapshot
        return Group {
            if let sidebarSnapshot = deletionSnapshot,
                !sidebarSnapshot.componentTree.rows.isEmpty || sidebarSnapshot.componentTree.failureDescription != nil
            {
                let tree = sidebarSnapshot.componentTree
                let browse = store.componentGroupBrowse
                let visibleRows = browse?.children ?? tree.visibleRows(collapsing: disclosure.collapsedIDs)
                let visibleKeys = Set(visibleRows.map { Data($0.id.utf8) })
                let stitching = ComponentStitchingOrder(snapshot: sidebarSnapshot)
                let scopeEpoch = store.componentBrowseEpoch
                let disclosureEpoch = disclosure.epoch
                let admitsScope: @MainActor () -> Bool = {
                    store.componentBrowseEpoch == scopeEpoch && disclosure.epoch == disclosureEpoch
                }
                Divider()
                HStack {
                    ComponentParentDropZone(store: store, parent: .root, scopeEpoch: scopeEpoch) {
                        Text("Components").font(.headline)
                    }
                    .help("Drop here to move components to the document root.")
                    Spacer()
                    Menu {
                        Menu("Select Only…") {
                            ForEach(store.snapshot?.selectedComponentRows ?? []) { row in
                                Button(row.title) { store.selectOnlyComponent(row.id) }
                                    .accessibilityLabel("Select only \(row.title)")
                                    .help(row.id)
                            }
                        }
                        .disabled(store.snapshot?.selectedComponentIDs.count ?? 0 < 2)
                        if let deletionSnapshot {
                            ComponentDeletionButton(
                                store: store, target: ComponentDeletionTarget(snapshot: deletionSnapshot),
                                admitsInput: {
                                    admitsScope()
                                        && store.componentSidebarSelectionIsVisible(
                                            deletionSnapshot, disclosure: disclosure)
                                }
                            )
                            .disabled(
                                !store.componentSidebarSelectionIsVisible(deletionSnapshot, disclosure: disclosure))
                        }
                        Button("Clear Component Selection") { store.clearComponentSelection() }
                            .disabled(store.snapshot?.selectedComponentIDs.isEmpty != false)
                        Divider()
                        if let snapshot = store.snapshot {
                            selectInCanvasButton(
                                snapshot: snapshot, ids: snapshot.selectedComponentIDs, admitsInput: admitsScope)
                        }
                        if let group = sidebarSnapshot.selectedComponent, group.isGroup {
                            browseButton(group.id, snapshot: sidebarSnapshot)
                        }
                        if sidebarSnapshot.selectedComponentIDs.allSatisfy({ visibleKeys.contains(Data($0.utf8)) }),
                            let target = ComponentPlacementTarget(snapshot: sidebarSnapshot)
                        {
                            ComponentSidebarOrderMenu(store: store, target: target, scopeEpoch: scopeEpoch)
                        }
                        ComponentPartRoleMenu(store: store)
                        if let snapshot = store.snapshot {
                            ComponentBatchPartStateMenu(
                                store: store, target: ComponentMeshSelectionTarget(snapshot: snapshot))
                        }
                        Group {
                            if let groupID = sidebarSnapshot.selectedComponentID,
                                sidebarSnapshot.addPlacementGroup(groupID) != nil
                            {
                                Button(
                                    "Set Working Group",
                                    action: store.workingGroupAction(.group(groupID), snapshot: sidebarSnapshot)
                                )
                                .disabled(store.addPlacementDestination == .group(groupID))
                            }
                            Button(
                                "Use Document Root",
                                action: store.workingGroupAction(.documentRoot, snapshot: sidebarSnapshot)
                            )
                            .disabled(store.addPlacementDestination == .documentRoot)
                            Button(
                                "Use Automatic Placement",
                                action: store.workingGroupAction(.selection, snapshot: sidebarSnapshot)
                            )
                            .disabled(store.addPlacementDestination == .selection)
                        }
                        .disabled(!store.canChooseAddPlacementDestination)
                        Divider()
                        Button(
                            "Group Selected Components",
                            action: store.componentGroupingAction(snapshot: sidebarSnapshot, scopeEpoch: scopeEpoch)
                        )
                        .disabled(!store.canGroupComponents)
                        if let snapshot = store.snapshot {
                            ComponentUngroupButton(
                                store: store, target: ComponentUngroupTarget(snapshot: snapshot),
                                admitsInput: admitsScope)
                        }
                        Divider()
                        let collapse = sidebarSnapshot.selectedComponentID.map {
                            store.componentDisclosureAction(
                                $0, collapsed: true, snapshot: sidebarSnapshot, disclosure: disclosure)
                        }
                        let expand = sidebarSnapshot.selectedComponentID.map {
                            store.componentDisclosureAction(
                                $0, collapsed: false, snapshot: sidebarSnapshot, disclosure: disclosure)
                        }
                        Button("Collapse Selected Group") {
                            collapse?()
                        }
                        .disabled(
                            browse != nil || store.snapshot?.selectedComponent?.childIDs.isEmpty != false
                                || store.snapshot?.selectedComponentID.map { disclosure.collapsedIDs.contains($0) }
                                    != false
                        )
                        Button("Expand Selected Group") {
                            expand?()
                        }
                        .disabled(
                            browse != nil || store.snapshot?.selectedComponent?.childIDs.isEmpty != false
                                || store.snapshot?.selectedComponentID.map { disclosure.collapsedIDs.contains($0) }
                                    != true
                        )
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("Component tree actions")
                    .disabled(store.isWorking)
                }.padding(12)
                Label("Add destination: \(store.addPlacementDestinationTitle)", systemImage: "folder.badge.plus")
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
                    .help(
                        "Automatic placement puts new parts and pasted components in the browsed group. Outside Browse, pointer Add can use the selected group and other actions use the root. Explicit destinations override Browse. Extending a chain keeps its part."
                    )
                if let count = store.snapshot?.selectedComponentIDs.count, count > 1 {
                    Text("\(count) components selected")
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
                }
                if let browse {
                    browsePath(browse, snapshot: sidebarSnapshot)
                    if browse.children.isEmpty {
                        Text("No components in this group.").font(.caption).foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                    }
                }
                if stitching.hasLineOrder(in: browse?.path.last?.id) {
                    Text("Stitching follows line order. Drag the lines or use the Move commands to reorder.")
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
                }
                if browse == nil, stitching.hasUngroupedStitching {
                    Text("Group stitching lines and loops to configure stitching parameters.")
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12)
                }
                if let failure = tree.failureDescription {
                    Label(
                        "Hierarchy unavailable: \(failure). Source data is preserved.",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.bottom, 12)
                } else {
                    ScrollViewReader { proxy in
                        let revealKey = revealScrollKey(visibleRows: visibleRows)
                        let documentIdentity = sidebarSnapshot.documentIdentity
                        let context = PartGraphSelectionContext(snapshot: sidebarSnapshot)
                        let admitsRows: @MainActor () -> Bool = {
                            admitsScope() && store.admitsComponentSidebarInput(context: context, scopeEpoch: scopeEpoch)
                        }
                        let visibleKeys = Set(visibleRows.map { Data($0.id.utf8) })
                        let deleteSelection = store.componentSidebarDeleteAction(
                            snapshot: sidebarSnapshot, disclosure: disclosure)
                        let activateRow = store.componentSidebarPrimaryAction(
                            snapshot: sidebarSnapshot, rows: visibleRows, scopeEpoch: scopeEpoch, disclosure: disclosure
                        )

                        List(
                            selection: Binding(
                                get: { store.snapshot?.selectedComponentIDs ?? [] },
                                set: {
                                    if admitsRows(), $0 != store.snapshot?.selectedComponentIDs,
                                        $0.allSatisfy({ visibleKeys.contains(Data($0.utf8)) })
                                    {
                                        store.selectBrowsedComponents($0, scopeEpoch: scopeEpoch)
                                    }
                                }
                            )
                        ) {
                            ForEach(visibleRows) { row in
                                componentRow(
                                    row, snapshot: sidebarSnapshot, scoped: browse != nil, scopeEpoch: scopeEpoch,
                                    stitchingOrdinal: stitching.ordinal(for: row.id))
                            }
                            if !visibleRows.isEmpty {
                                ComponentListEndDropZone(
                                    receive: store.componentListEndDropAction(
                                        snapshot: sidebarSnapshot, disclosure: disclosure)
                                )
                                .selectionDisabled()
                                .listRowSeparator(.hidden)
                            }
                        }
                        .contextMenu(forSelectionType: String.self) { ids in
                            if admitsRows(), !ids.isEmpty, ids.allSatisfy({ visibleKeys.contains(Data($0.utf8)) }) {
                                if ids.count == 1, let id = ids.first,
                                    visibleRows.contains(where: {
                                        $0.id.utf8.elementsEqual(id.utf8) && $0.component.isGroup
                                    })
                                {
                                    browseButton(id, snapshot: sidebarSnapshot)
                                }
                                if let target = ComponentPlacementTarget(
                                    snapshot: sidebarSnapshot, componentIDs: ids)
                                {
                                    ComponentSidebarOrderMenu(store: store, target: target, scopeEpoch: scopeEpoch)
                                }
                                selectInCanvasButton(snapshot: sidebarSnapshot, ids: ids, admitsInput: admitsRows)
                                ComponentDeletionButton(
                                    store: store,
                                    target: ComponentDeletionTarget(
                                        snapshot: sidebarSnapshot, componentIDs: Array(ids)),
                                    admitsInput: admitsRows)
                                ComponentUngroupButton(
                                    store: store,
                                    target: ComponentUngroupTarget(snapshot: sidebarSnapshot, componentIDs: Array(ids)),
                                    admitsInput: admitsRows)
                            }
                        } primaryAction: { ids in
                            guard admitsRows() else { return }
                            activateRow(ids)
                        }
                        .focusedValue(\.editorComponentSidebarFocus, true)
                        .focusedValue(
                            \.editorComponentSidebarBrowseSelection,
                            store.componentSidebarBrowseSelectionAction(
                                snapshot: sidebarSnapshot, disclosure: disclosure)
                        )
                        .focusedValue(
                            \.editorComponentSidebarSelectAll,
                            ComponentSidebarSelectAllTarget(
                                snapshot: sidebarSnapshot, visibleIDs: Set(visibleRows.map(\.id)),
                                scopeEpoch: scopeEpoch)
                        )
                        .onDeleteCommand { deleteSelection() }
                        .listStyle(.sidebar)
                        .frame(maxHeight: 160)
                        .disabled(store.isWorking)
                        .onChange(of: store.snapshot?.componentRevealHint?.revision, initial: true) { _, _ in
                            guard let snapshot = store.snapshot, let hint = snapshot.componentRevealHint else { return }
                            disclosure.reveal(hint, documentIdentity: snapshot.documentIdentity)
                        }
                        .task(id: revealKey) { @MainActor in
                            guard revealKey != nil, let hint = store.snapshot?.componentRevealHint else { return }
                            await Task.yield()
                            guard !Task.isCancelled, admitsScope(),
                                store.snapshot?.documentIdentity == documentIdentity,
                                store.snapshot?.componentRevealHint?.revision == hint.revision
                            else { return }
                            proxy.scrollTo(hint.componentID, anchor: .center)
                        }
                    }
                }
            }
        }
        .onChange(of: store.snapshot?.documentIdentity, initial: true) { _, _ in
            disclosure.restore(from: store.snapshot)
        }
    }
    private func componentRow(
        _ row: ComponentTreeRow, snapshot: EditorSnapshot, scoped: Bool, scopeEpoch: UUID,
        stitchingOrdinal: ComponentStitchingOrder.Ordinal?
    ) -> some View {
        HStack(spacing: 4) {
            if !scoped && row.hasChildren {
                let isCollapsed = disclosure.collapsedIDs.contains(row.id)
                let toggle = store.componentDisclosureAction(
                    row.id, collapsed: !isCollapsed, snapshot: snapshot, disclosure: disclosure)
                Button(action: { toggle() }) {
                    Image(
                        systemName: isCollapsed ? "chevron.right" : "chevron.down"
                    )
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    "\(isCollapsed ? "Expand" : "Collapse") \(row.title)"
                )
            } else {
                Color.clear.frame(width: 20, height: 1).accessibilityHidden(true)
            }
            Label {
                Text(row.title).lineLimit(1)
            } icon: {
                ComponentPictureIcon(
                    image: store.componentPictures.images[row.id], symbolName: row.sidebarSymbolName,
                    isGroup: row.component.isGroup)
            }
            if let stitchingOrdinal {
                Spacer(minLength: 4)
                Text("Line \(stitchingOrdinal.position)/\(stitchingOrdinal.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, !scoped ? CGFloat(min(row.depth, 6) * 10) : 0)
        .modifier(
            ComponentRowDrag(
                store: store, id: row.id, isGroup: row.component.isGroup, scopeEpoch: scopeEpoch
            )
        )
        .tag(row.id)
        .id(row.id)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.sidebarAccessibilityLabel)
        .accessibilityValue(
            stitchingOrdinal.map { Text("Stitching line \($0.position) of \($0.count)") } ?? Text("")
        )
        .help("\(row.title) · \(row.id)")
    }

    private func browseButton(_ id: String, snapshot: EditorSnapshot) -> some View {
        Button("Browse Group", action: store.componentBrowseAction(id, snapshot: snapshot))
            .disabled(!store.canBrowseComponents)
    }

    private func browsePath(_ browse: ComponentGroupBrowse, snapshot: EditorSnapshot) -> some View {
        let ancestors = browse.path.dropLast()
        let parent = ancestors.last
        let scopeEpoch = store.componentBrowseEpoch
        let destination = parent?.title ?? "Full Component Tree"
        return VStack(alignment: .leading, spacing: 4) {
            ComponentParentDropZone(
                store: store, parent: parent.map { .component($0.id) } ?? .root, scopeEpoch: scopeEpoch
            ) {
                Button(action: store.componentBrowseAction(parent?.id, snapshot: snapshot)) {
                    Label {
                        Text(destination)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "chevron.up")
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 20)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Go to \(destination)")
                .help("Go to \(destination).")
            }
            HStack(alignment: .top, spacing: 4) {
                Text(browse.path.last?.title ?? "Group")
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                Menu {
                    Button("Full Component Tree", action: store.componentBrowseAction(nil, snapshot: snapshot))
                    ForEach(browse.path.dropLast()) { row in
                        Button(row.title, action: store.componentBrowseAction(row.id, snapshot: snapshot))
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(minWidth: 20, minHeight: 20)
                }
                .accessibilityLabel("Go to Ancestor Group")
                .accessibilityValue(browse.path.map(\.title).joined(separator: " › "))
                .help("Go to an ancestor group or the full component tree.")
            }
            if ancestors.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 4) {
                        ForEach(ancestors.dropLast()) { row in
                            ComponentParentDropZone(store: store, parent: .component(row.id), scopeEpoch: scopeEpoch) {
                                Button(row.title, action: store.componentBrowseAction(row.id, snapshot: snapshot))
                            }
                            .help("Browse or drop components into \(row.title).")
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .focusedValue(\.editorComponentSidebarFocus, true)
        .focusedValue(
            \.editorComponentSidebarSelectAll,
            ComponentSidebarSelectAllTarget(
                snapshot: snapshot, visibleIDs: Set(browse.children.map(\.id)), scopeEpoch: store.componentBrowseEpoch)
        )
        .controlSize(.small)
        .disabled(!store.canBrowseComponents)
        .padding(.horizontal, 12)
    }

    private func selectInCanvasButton(
        snapshot: EditorSnapshot, ids: Set<String>, admitsInput: @escaping @MainActor () -> Bool = { true }
    ) -> some View {
        let target = ComponentGraphSelectionTarget(snapshot: snapshot, componentIDs: ids)
        return Button("Select in Canvas") { if admitsInput() { store.selectComponentGraph(target) } }
            .disabled(store.isSelectingRigEdges || !snapshot.canSelectComponentGraph(target))
            .help("Select editable nodes and edges in these components and their descendants.")
    }

    private func revealScrollKey(visibleRows: [ComponentTreeRow]) -> String? {
        guard let snapshot = store.snapshot, let hint = snapshot.componentRevealHint,
            visibleRows.contains(where: { $0.id == hint.componentID })
        else { return nil }
        return "\(snapshot.documentIdentity)-\(hint.revision)"
    }

}
