import SwiftUI

struct PartSidebar: View {
    let store: EditorStore

    var body: some View {
        let parts = store.snapshot?.parts ?? []
        let componentIDs = Dictionary(
            (store.snapshot?.componentTree.rows ?? []).compactMap { row in
                row.component.partID.map { ($0, row.id) }
            }, uniquingKeysWith: { first, _ in first })
        if !parts.isEmpty {
            Divider()
            Text("Parts").font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(12)
            ScrollView {
                LazyVStack(alignment: .leading) {
                    ForEach(parts) { part in
                        Button {
                            store.selectPart(part.id)
                        } label: {
                            let image = componentIDs[part.id].flatMap { store.componentPictures.images[$0] }
                            let stateSymbol: String? =
                                part.isDisabled ? "nosign" : part.isLocked ? "lock" : part.isVisible ? nil : "eye.slash"
                            HStack(spacing: 6) {
                                ComponentPictureIcon(
                                    image: image, symbolName: stateSymbol ?? "square.stack.3d.up")
                                Text(part.title)
                                // A picture leaves no room in the icon for the part's state.
                                if image != nil, let stateSymbol {
                                    Spacer(minLength: 0)
                                    Image(systemName: stateSymbol).accessibilityHidden(true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.bordered)
                        .tint(store.snapshot?.selectedPartID == part.id ? .accentColor : .secondary)
                        .accessibilityLabel("Select part \(part.title)")
                        .accessibilityValue(
                            [
                                store.snapshot?.selectedPartID == part.id ? "Selected" : "Not selected",
                                part.isVisible ? "Visible" : "Hidden", part.isLocked ? "Locked" : "Unlocked",
                                part.isDisabled ? "Disabled" : "Enabled",
                            ].joined(separator: ", ")
                        )
                        .help(part.id)
                    }
                }.padding(.horizontal, 12).padding(.bottom, 12)
            }
            .frame(maxHeight: 120)
            .disabled(store.isWorking)
        }
    }
}
