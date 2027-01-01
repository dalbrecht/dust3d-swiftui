import Dust3DDocument
import Dust3DEditorModel
import SwiftUI

struct PartMaterialControls: View {
    let store: EditorStore
    let part: DocumentPart
    var graphTarget: GraphModelPartTarget? = nil
    var inspectorTarget: CanvasAdjustmentTarget? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Material").font(.headline)
            ForEach(PartMaterialProperty.allCases, id: \.self) { property in
                PartMaterialScalarControl(
                    store: store, part: part, property: property, graphTarget: graphTarget,
                    inspectorTarget: inspectorTarget
                )
            }
            Text(
                "Apply saves one undo step and updates the material preview. Materials update in the background."
            )
            .font(.caption).foregroundStyle(.primary)
        }
    }
}

private struct PartMaterialScalarControl: View {
    let store: EditorStore
    let part: DocumentPart
    let property: PartMaterialProperty
    let graphTarget: GraphModelPartTarget?
    let inspectorTarget: CanvasAdjustmentTarget?
    @State private var draft = ""

    private var title: String {
        switch property {
        case .metallic: "Metallic"
        case .roughness: "Roughness"
        case .emissive: "Glow"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.callout)
            TextField(title, text: $draft)
                .monospacedDigit()
                .frame(minHeight: 40)
                .accessibilityIdentifier("part-material-\(property.rawValue)")
                .focusedValue(\.editorTextEditing, true)
                .onCurrentSubmit { apply() }
                .onExitCommand { reset() }
            if part.materialValue(property) == nil {
                Text("Unsupported source value. Apply a value to replace it.")
                    .font(.caption).foregroundStyle(.primary)
            }
            Text("0–\(Int(property.bounds.upperBound)); default \(Int(property.defaultValue))")
                .font(.caption).foregroundStyle(.primary).monospacedDigit()
            HStack {
                Button(action: reset) { Text("Reset Draft").frame(minHeight: 32) }
                    .accessibilityLabel("Reset \(title.lowercased()) draft")
                Spacer()
                Button(action: apply) { Text("Apply").frame(minHeight: 32) }
                    .accessibilityLabel("Apply \(title.lowercased())")
            }
            if graphTarget != nil || inspectorTarget != nil {
                Button("Restore Default", action: restoreDefault)
                    .accessibilityLabel("Restore \(title.lowercased()) default")
                    .disabled(part.materialValue(property) == property.defaultValue)
            }
        }
        .onChange(of: part.id, initial: true) { _, _ in reset() }
        .onChange(of: part.materialValue(property)) { _, _ in reset() }
    }

    private func reset() { draft = part.materialValue(property).map { String($0) } ?? "" }
    private func restoreDefault() {
        if let graphTarget {
            store.resetGraphPartMaterial(property, target: graphTarget)
        } else if let inspectorTarget {
            store.resetInspectedPartMaterial(part.id, property: property, target: inspectorTarget)
        }
    }
    private func apply() {
        if let graphTarget {
            store.setGraphPartMaterial(property, value: draft, target: graphTarget)
        } else if let inspectorTarget {
            store.setPartMaterial(part.id, property: property, value: draft, target: inspectorTarget)
        }
    }
}
