import Dust3DDocument
import Dust3DEditorModel
import SwiftUI

struct PartCutFaceControls: View {
    let store: EditorStore
    let part: DocumentPart
    var graphTarget: GraphPartCrossSectionTarget? = nil
    var inspectorTarget: CanvasAdjustmentTarget? = nil
    @State private var rotation = ""
    // A focused field can keep an older submit handler, so read the edit target from state when it runs.
    @State private var currentTarget: RotationTarget?

    private struct RotationTarget {
        let partID: String
        let graph: GraphPartCrossSectionTarget?
        let inspector: CanvasAdjustmentTarget?
    }

    private var rotationTarget: RotationTarget {
        RotationTarget(partID: part.id, graph: graphTarget, inspector: inspectorTarget)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if part.isImportedModel {
                Text("Imported model orientation").font(.headline)
            } else {
                profileControls
            }
            if !presets.isEmpty {
                LabeledContent("Quick rotation") {
                    HStack {
                        ForEach(presets, id: \.self) { preset in
                            let applyPreset = presetAction(preset)
                            Button(action: { applyPreset() }) {
                                Text("\(preset.rawValue)°").monospacedDigit()
                            }
                            .accessibilityLabel(
                                part.isImportedModel
                                    ? "Reset imported model rotation"
                                    : "Set cross-section rotation to \(preset.rawValue) degrees"
                            )
                            .disabled(part.cutRotation == preset.halfTurns)
                        }
                    }
                }
            }
            Text("Rotation (half-turns)").font(.callout)
            TextField("Rotation (half-turns)", text: $rotation)
                .accessibilityIdentifier("part-cut-rotation")
                .focusedValue(\.editorTextEditing, true)
                .onSubmit { applyRotation() }
                .onExitCommand { resetRotation() }
            if part.cutRotation == nil {
                Text("Unsupported source rotation. Enter a value to replace it.")
                    .font(.caption).foregroundStyle(.primary)
            }
            HStack {
                Button("Reset Draft") { resetRotation() }
                    .accessibilityLabel("Reset rotation draft")
                Spacer()
                Button("Apply") { applyRotation() }
                    .accessibilityLabel("Apply rotation")
            }
            Text(
                part.isImportedModel
                    ? "Rotation ranges from −1 to 1; 1 is 180°. Each applied rotation is one undo step."
                    : "Rotation ranges from −1 to 1; 1 is 180°. Each profile choice or applied rotation is one undo step."
            )
            .font(.caption).foregroundStyle(.primary)
        }
        .onChange(of: store.snapshot.map(CanvasAdjustmentTarget.init(snapshot:)), initial: true) { _, _ in
            currentTarget = rotationTarget
        }
        .onChange(of: part.id, initial: true) { _, _ in resetRotation() }
        .onChange(of: part.cutRotation) { _, _ in resetRotation() }
    }

    private var presets: [PartCutRotationPreset] {
        if graphTarget != nil { return PartCutRotationPreset.allCases }
        return store.snapshot?.cutRotationPresets(for: part.id) ?? []
    }

    @ViewBuilder private var profileControls: some View {
        Text("Cross-section profile").font(.headline)
        Picker(
            "Cut-face preset",
            selection: Binding<CutFaceSelection?>(
                get: { part.cutFace },
                set: { if let value = $0 { applyProfile(value) } }
            )
        ) {
            ForEach(PartCutFaceOptions.selections(current: part.cutFace), id: \.self) { selection in
                Group {
                    if case .preset(let preset) = selection {
                        Label {
                            Text(title(selection))
                        } icon: {
                            CutFacePresetIcon(preset: preset)
                        }
                    } else {
                        Text(title(selection))
                    }
                }
                .tag(selection)
                .disabled(selection == nil)
            }
        }
        .labelsHidden().pickerStyle(.menu)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Cut-face preset")
        .accessibilityIdentifier("part-cut-face")
        if case .linkedPart(let id) = part.cutFace {
            if let snapshot = store.snapshot,
                let profile = snapshot.parts.first(where: { $0.id.utf8.elementsEqual(id.utf8) })
            {
                Text(profile.title).font(.callout)
                LinkedCutFacePreviewView(snapshot: snapshot, partID: profile.id, title: profile.title)
            } else {
                Text("Unresolved profile").font(.callout)
            }
            Text(id).font(.caption).textSelection(.enabled)
                .focusedValue(\.editorTextEditing, true)
        }
        DisclosureGroup("Link profile…") {
            PartProfileChooser(store: store, part: part, choose: { applyProfile($0) })
        }
    }

    private func title(_ selection: CutFaceSelection?) -> String {
        switch selection {
        case .preset(let preset): return preset.rawValue
        case .linkedPart: return "Linked profile"
        case nil: return "Unsupported source value"
        }
    }

    private func resetRotation() { rotation = part.cutRotation.map { String($0) } ?? "" }
    private func applyProfile(_ selection: CutFaceSelection) {
        if let graphTarget {
            store.editGraphPartCrossSection(.profile(selection), target: graphTarget)
        } else if let inspectorTarget {
            store.setPartCutFace(part.id, selection: selection, target: inspectorTarget)
        }
    }

    private func applyRotation() {
        let target = currentTarget ?? rotationTarget
        if let graph = target.graph {
            store.setGraphPartCutRotation(rotation, target: graph)
        } else if let inspector = target.inspector {
            store.setPartCutRotation(target.partID, rotation: rotation, target: inspector)
        }
    }

    private func presetAction(_ preset: PartCutRotationPreset) -> @MainActor () -> Void {
        if let graphTarget {
            return { store.editGraphPartCrossSection(.rotation(preset.halfTurns), target: graphTarget) }
        }
        return store.partCutRotationPresetAction(preset, partID: part.id)
    }
}
