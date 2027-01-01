import SwiftUI
import UniformTypeIdentifiers

/// A file chooser completion belongs to the window request that presented it.
struct PartModelPicker: View {
    let store: EditorStore
    let requestID: UUID
    @State private var isPresented = false

    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .fileImporter(
                isPresented: $isPresented,
                allowedContentTypes: [UTType(filenameExtension: "glb", conformingTo: .data) ?? .data],
                allowsMultipleSelection: false
            ) { result in
                store.finishPartModelChoice(requestID: requestID, result: result)
            } onCancellation: {
                store.cancelPartModelChoice(requestID: requestID)
            }
            .onAppear { isPresented = true }
    }
}
