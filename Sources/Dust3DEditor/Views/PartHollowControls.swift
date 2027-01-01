import Dust3DDocument
import Dust3DEditorModel
import SwiftUI

struct PartHollowControls: View {
    let store: EditorStore
    let partID: String
    let target: CanvasAdjustmentTarget
    @State private var draft = ""
    @State private var savedThickness = ""
    // A focused field can keep an older submit handler, so read the edit target from state when it runs.
    @State private var currentTarget: CanvasAdjustmentTarget?

    var body: some View {
        let guidance = Text("Enter a value from 0 to 1. Both 0 and 1 make the tube solid.")
        VStack(alignment: .leading, spacing: 4) {
            Text("Hollow thickness").font(.callout)
            TextField("Hollow thickness", text: $draft)
                .accessibilityIdentifier("part-hollow-thickness")
                .accessibilityHint(guidance)
                .focusedValue(\.editorTextEditing, true)
                .onSubmit(apply)
                .onExitCommand { draft = savedThickness }
            HStack {
                Button("Reset Draft") { draft = savedThickness }
                    .accessibilityLabel("Reset hollow thickness draft")
                Spacer()
                Button("Apply", action: apply)
                    .accessibilityLabel("Apply hollow thickness")
            }
            guidance.font(.caption)
            if let endpoint = PartHollowThickness.solidEndpointAfterQtSave(draft) {
                Text(
                    "Qt saves this thickness as \(endpoint), which makes the part solid. Mote3D keeps the entered value."
                )
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: target, initial: true) { _, target in currentTarget = target }
        .onChange(of: store.snapshot?.documentIdentity, initial: true) { _, _ in refreshDraft(reset: true) }
        .onChange(of: store.snapshot?.documentRevision) { _, _ in refreshDraft() }
    }

    private func refreshDraft(reset: Bool = false) {
        let thickness = (try? store.snapshot?.document.partHollowThicknessSource(id: partID)) ?? "0"
        guard reset || thickness != savedThickness else { return }
        savedThickness = thickness
        draft = thickness
    }

    private func apply() {
        store.setPartHollowThickness(partID, value: draft, target: currentTarget ?? target)
    }
}
