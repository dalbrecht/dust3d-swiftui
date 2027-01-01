import Dust3DKit
import SwiftUI

/// One window-owned export menu; the workflow remains authoritative for busy/source admission.
struct EditorGeometryExportMenu: View {
    let canExport: Bool
    let onExport: (DocumentExportFormat) -> Void

    var body: some View {
        Menu {
            Button("OBJ Geometry…") { onExport(.obj) }
            Button("FBX Geometry…") { onExport(.fbx) }
            Button("Textured FBX…") { onExport(.fbxTextured) }
            Button("GLB Model…") { onExport(.glb) }
        } label: {
            Label("Export", systemImage: "square.and.arrow.up").frame(minHeight: 40)
        }
        .disabled(!canExport)
        .help("Export OBJ, FBX or GLB")
        .accessibilityLabel("Export model")
    }
}
