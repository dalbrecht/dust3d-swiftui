import Dust3DDocument
import Dust3DEditorModel
import SwiftUI

struct NodeInspector: View {
    let store: EditorStore
    private let isRigAssignmentPresented: @MainActor () -> Bool
    @State private var draft: InspectorNodeDraft
    @Binding private var rigInspectorDocumentID: UUID?
    @State private var isRigExpanded = false
    private enum Section { case rig }

    init(
        store: EditorStore, draft: InspectorNodeDraft = InspectorNodeDraft(),
        rigInspectorDocumentID: Binding<UUID?> = .constant(nil),
        isRigAssignmentPresented: @escaping @MainActor () -> Bool = { true }
    ) {
        self.store = store
        self.isRigAssignmentPresented = isRigAssignmentPresented
        _draft = State(initialValue: draft)
        _rigInspectorDocumentID = rigInspectorDocumentID
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView { content }
                .onChange(of: rigInspectorDocumentID, initial: true) { _, documentID in
                    guard let documentID else { return }
                    rigInspectorDocumentID = nil
                    guard store.snapshot?.documentIdentity == documentID else { return }
                    isRigExpanded = true
                    proxy.scrollTo(Section.rig, anchor: .top)
                }
        }
    }

    private var content: some View {
        let actionContext = store.snapshot.map { GraphInspectorActionContext(snapshot: $0) }
        let draftSource = store.inspectorNodeDraftSource
        return VStack(alignment: .leading, spacing: 16) {
            Text("Selection inspector").font(.headline)
            AddModeControls(store: store)
            OriginControls(store: store)
            RigSettingsControls(
                store: store, expansion: $isRigExpanded, isAssignmentPresented: isRigAssignmentPresented
            )
            .id(Section.rig)
            NodeClipboardMenu(store: store)
            if let snapshot = store.snapshot, !snapshot.selectedComponentIDs.isEmpty {
                ComponentDeletionButton(store: store, target: ComponentDeletionTarget(snapshot: snapshot))
                ComponentUngroupButton(store: store, target: ComponentUngroupTarget(snapshot: snapshot))
                ComponentReparentControls(store: store, selection: snapshot.selectedComponentIDs)
                ComponentBatchOrderMenu(store: store, snapshot: snapshot)
                if snapshot.selectedComponentIDs.count > 1 {
                    let stitching = ComponentStitchingBatchTarget(snapshot: snapshot)
                    if stitching.supportsBack {
                        let identity = "\(snapshot.documentIdentity)-\(snapshot.selectionRevision)"
                        ComponentStitchingBatchControls(store: store, target: stitching, identity: identity)
                            .id(identity)
                    }
                    let colorTarget = ComponentMeshSelectionTarget(snapshot: snapshot)
                    ComponentBatchPartStateMenu(store: store, target: colorTarget)
                    ComponentBatchColorControls(store: store, target: colorTarget)
                        .id(InspectorDraftIdentity(snapshot: snapshot, componentIDs: colorTarget.ids))
                }
            }
            if let snapshot = store.snapshot {
                let roleTarget = GraphPartRoleTarget(snapshot: snapshot)
                if let part = roleTarget.part {
                    DisclosureGroup("Owning Part Role") {
                        Text(part.title).font(.caption).foregroundStyle(.secondary)
                        PartTargetControls(store: store, part: part, graphTarget: roleTarget)
                            .disabled(!store.canEditGraphPartRole(roleTarget))
                    }
                }
                let target = GraphPartShapeTarget(snapshot: snapshot)
                if let part = target.part {
                    DisclosureGroup("Owning Part Shape") {
                        Text(part.title).font(.caption).foregroundStyle(.secondary)
                        PartModifierControls(part: part, properties: GraphPartShapeTarget.properties) {
                            property, value in
                            store.setGraphPartShape(property, value: value, target: target)
                        }
                        .disabled(!store.canEditGraphPartShape(target))
                    }
                    .help("Edit shape settings for \(part.title). Each edit is one Undo step.")
                }
                let loopTarget = GraphLoopInteriorTarget(snapshot: snapshot)
                if let part = loopTarget.part {
                    DisclosureGroup("Owning Stitching Loop") {
                        Text(part.title).font(.caption).foregroundStyle(.secondary)
                        PartLoopInteriorControls(part: part) { value in
                            store.setGraphLoopInterior(value, target: loopTarget)
                        }
                        .disabled(!store.canEditGraphLoopInterior(loopTarget))
                    }
                }
                let crossSectionTarget = GraphPartCrossSectionTarget(owner: roleTarget)
                if let component = crossSectionTarget.component,
                    let equipmentTarget = crossSectionTarget.equipmentSlotTarget
                {
                    DisclosureGroup("Owning Component Equipment") {
                        Text(component.name).font(.caption).foregroundStyle(.secondary)
                        ComponentEquipmentSlotControls(store: store, component: component, target: equipmentTarget)
                            .id(snapshot.selectionRevision)
                            .id(snapshot.documentIdentity)
                    }
                }
                if let part = crossSectionTarget.part {
                    DisclosureGroup("Owning Part Cross-section") {
                        Text(part.title).font(.caption).foregroundStyle(.secondary)
                        PartCutFaceControls(store: store, part: part, graphTarget: crossSectionTarget)
                            .id(snapshot.documentIdentity)
                            .disabled(!store.canEditGraphPartCrossSection(crossSectionTarget))
                        PartDeformationControls(store: store, part: part, graphTarget: crossSectionTarget)
                            .id(snapshot.selectionRevision)
                            .id(snapshot.documentIdentity)
                            .disabled(!store.canEditGraphPartCrossSection(crossSectionTarget))
                    }
                    DisclosureGroup("Owning Part Mirror") {
                        Text(part.title).font(.caption).foregroundStyle(.secondary)
                        PartMirrorControls(store: store, graphTarget: crossSectionTarget)
                    }
                    DisclosureGroup("Owning Part Material") {
                        Text(part.title).font(.caption).foregroundStyle(.secondary)
                        PartMaterialControls(store: store, part: part, graphTarget: crossSectionTarget)
                            .id(snapshot.selectionRevision)
                            .id(snapshot.documentIdentity)
                            .disabled(!store.canEditGraphPartMaterial(crossSectionTarget))
                    }
                }
            }
            ComponentMeshSelectionControls(store: store)
            if store.snapshot?.selectedComponentIDs.isEmpty == false {
                ComponentPartRoleControls(store: store)
                ComponentWrappingSelectionControls(store: store)
            }
            if let component = store.snapshot?.selectedComponent {
                ComponentInspector(store: store, component: component)
            }
            if let part = store.snapshot?.inspectedPart {
                PartInspector(store: store, part: part)
            } else if store.snapshot?.selectedEdgeIDs.isEmpty == false
                && (store.snapshot?.selectedIDs.isEmpty == false || (store.snapshot?.selectedEdgeIDs.count ?? 0) > 1)
            {
                GraphSelectionInspector(store: store)
            } else if let edge = store.snapshot?.selectedEdge {
                EdgeInspector(store: store, edge: edge)
            } else if (store.snapshot?.selectedIDs.count ?? 0) > 1 {
                GroupInspector(store: store)
            } else if let node = store.snapshot?.selectedNode {
                let targets = (store.snapshot?.connectionTargets ?? []).filter {
                    store.canPerformInspectorAction(actionContext?.target(for: .connect(from: node.id, to: $0.id)))
                }
                Text(node.title).font(.title3)
                Button("Select Whole Part", action: store.wholePartSelectionAction(.node(node.id)))
                    .disabled(!store.canSelectWholePart(.node(node.id)))
                SelectableNodeIdentifier(value: node.id)
                    .focusedValue(\.editorTextEditing, true)
                NodePropertyEditor(store: store, node: node, source: draftSource, draft: draft)
                NodeRadiusAdjustmentControls(store: store)
                CanvasRotationControls(store: store)
                EndpointBendControls(store: store, endpointID: node.id)

                CanvasPrecisionControls(store: store)
                GraphColorizeControls(store: store)
                NodeReductionControls(store: store)
                SelectionTransformMenu(store: store)
                DescendantRotationMenu(store: store)
                Divider()
                Menu("Connect to…") {
                    ForEach(targets) { target in
                        let intent = actionContext?.target(for: .connect(from: node.id, to: target.id))
                        Button(target.title, action: store.inspectorAction(intent))
                            .disabled(!store.canPerformInspectorAction(intent))
                    }
                }
                .disabled(store.isWorking || !node.isEditable || targets.isEmpty)
                .help("Joining parts uses the selected node's part settings. Undo restores both parts.")
                ForEach((store.snapshot?.edges ?? []).filter { $0.fromID == node.id || $0.toID == node.id }) { edge in
                    let from = store.snapshot?.nodes.first { $0.id == edge.fromID }?.title ?? edge.fromID
                    let to = store.snapshot?.nodes.first { $0.id == edge.toID }?.title ?? edge.toID
                    let reverse = actionContext?.target(for: .reverseEdge(id: edge.id))
                    let disconnect = actionContext?.target(for: .disconnectEdge(id: edge.id))
                    Menu("\(from) → \(to)") {
                        Button("Reverse Direction", action: store.inspectorAction(reverse))
                            .disabled(!store.canPerformInspectorAction(reverse))
                        Button("Disconnect", action: store.inspectorAction(disconnect))
                            .disabled(!store.canPerformInspectorAction(disconnect))
                    }
                    .accessibilityLabel("Edge from \(from) to \(to)")
                    .disabled(!store.canPerformInspectorAction(reverse) && !store.canPerformInspectorAction(disconnect))
                }
                let delete = actionContext?.target(for: .deleteNode(id: node.id))
                Button("Delete Node", role: .destructive, action: store.inspectorAction(delete))
                    .disabled(!store.canPerformInspectorAction(delete))
                Text("Coordinates use document units. Dragging moves in the selected canvas plane.")
                    .font(.caption).foregroundStyle(.secondary)
            } else if store.snapshot?.selectedComponent == nil {
                Text("Select a node, edge, part or component.").foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .environment(store)
        .onChange(of: draftSource, initial: true) { _, current in
            guard store.inspectorNodeDraftSource == current else { return }
            draft.synchronize(to: current)
        }
        .onChange(of: store.locks) { previous, current in
            guard let draftSource, draft.source == draftSource, store.inspectorNodeDraftSource == draftSource else {
                return
            }
            let geometry = draftSource.geometry
            if current.contains(.x) && !previous.contains(.x) { draft.x = geometry.position.x }
            if current.contains(.y) && !previous.contains(.y) { draft.y = geometry.position.y }
            if current.contains(.z) && !previous.contains(.z) { draft.z = geometry.position.z }
            if current.contains(.radius) && !previous.contains(.radius) { draft.radius = geometry.radius }
        }
    }

}

private struct GroupInspector: View {
    let store: EditorStore

    var body: some View {
        let selected = store.snapshot?.selectedNodes ?? []
        let editable = selected.filter(\.isEditable).count
        VStack(alignment: .leading, spacing: 12) {
            Text("\(selected.count) selected").font(.title3)
            Text("\(editable) editable · \(selected.count - editable) read-only").font(.caption)
            SelectionTransformControls(store: store)
            NodeRadiusAdjustmentControls(store: store)
            CanvasRotationControls(store: store)
            CanvasPrecisionControls(store: store)
            GraphColorizeControls(store: store)
            NodeReductionControls(store: store)
            NodeConnectionControls(store: store)
            SelectionTransformMenu(store: store)
            Button("Reverse Edges Between Selected Nodes") { store.reverseSelectedEdges() }
                .disabled(!store.canReverseEdgesBetweenSelectedNodes)
            Divider()
            Button("Delete Selected Nodes", role: .destructive) { store.deleteSelection() }
                .disabled(!store.canDeleteGraphSelection)
            Text("Read-only nodes stay fixed. Each move or deletion is one undo step.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .disabled(store.isWorking || editable == 0)
    }
}

private struct SelectionTransformMenu: View {
    let store: EditorStore
    var body: some View {
        Menu("Transform Selected Nodes") {
            ForEach(SelectionTransform.allCases, id: \.self) { transform in
                Button(transform.rawValue) { store.transformSelection(transform) }
                    .disabled(!store.canTransformSelection(transform))
            }
        }
        .disabled(!store.canTransform)
    }
}
