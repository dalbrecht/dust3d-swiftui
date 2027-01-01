import Dust3DDocument
import Dust3DEditorModel
import SwiftUI

struct PartTargetControls: View {
    let store: EditorStore
    let part: DocumentPart
    var graphTarget: GraphPartRoleTarget? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Part role").font(.headline)
            Picker(
                "Part role",
                selection: Binding<PartTarget?>(
                    get: { part.target }, set: { apply($0) }
                )
            ) {
                if part.target == nil {
                    Text(part.isImportedModel ? "Imported model" : "Unsupported source role")
                        .tag(nil as PartTarget?).disabled(true)
                }
                ForEach(PartTarget.allCases, id: \.self) { target in
                    Text(title(target)).tag(Optional(target))
                }
            }
            .labelsHidden().pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Part role")
            .accessibilityIdentifier("part-target")
            if part.target == .cutFace {
                CutFaceReferenceCountLabel(count: part.cutFaceReferenceCount)
            }
            modelImport
            Text(
                "Profiles supply cross-sections without joining the mesh. Stitching roles supply component boundaries; stitching settings are separate. Each choice is one undo step."
            )
            .font(.caption).foregroundStyle(.primary)
        }
    }

    @ViewBuilder private var modelImport: some View {
        let target = store.snapshot.map(CanvasAdjustmentTarget.init(snapshot:))
        Button {
            guard let target else { return }
            store.choosePartModel(part.id, target: target)
        } label: {
            Label(part.isImportedModel ? "Replace GLB File…" : "Import GLB File…", systemImage: "square.and.arrow.down")
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .help("Show a GLB model in place of this part's tube. The model follows the part's nodes.")
        .accessibilityIdentifier("part-model-import")
        .disabled(
            store.isPreparingPartModel || store.partModelChoiceRequestID != nil
                || target.map { store.canImportPartModel(part.id, target: $0) } != true
        )
        if store.isPreparingPartModel {
            HStack {
                ProgressView().controlSize(.small)
                Text("Checking model…").font(.caption)
                Spacer(minLength: 4)
                Button("Cancel") { store.cancelPartModelPreparation() }
                    .accessibilityLabel("Cancel GLB import")
            }
        }
    }

    private func apply(_ role: PartTarget?) {
        guard let role else { return }
        if let graphTarget {
            store.setGraphPartRole(role, target: graphTarget)
        } else {
            store.setPartTarget(part.id, target: role)
        }
    }

    private func title(_ target: PartTarget) -> String {
        switch target {
        case .model: return "Model"
        case .cutFace: return "Cross-section profile"
        case .stitchingLine: return "Stitching line"
        case .stitchingLoop: return "Stitching loop"
        }
    }
}

struct CutFaceReferenceCountLabel: View {
    let count: Int

    var body: some View {
        LabeledContent("Linked references", value: count.formatted())
            .font(.caption)
            .accessibilityIdentifier("cut-face-reference-count")
    }
}
