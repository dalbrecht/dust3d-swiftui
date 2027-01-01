import SwiftUI

/// A component's picture, or its symbol until a picture is available.
struct ComponentPictureIcon: View {
    let image: CGImage?
    let symbolName: String
    var isGroup = false

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2)
                    .resizable()
                    .frame(width: 28, height: 28)
                    .overlay(alignment: .bottomTrailing) {
                        if isGroup {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(Color.secondary)
                        }
                    }
            } else {
                Image(systemName: symbolName).foregroundStyle(Color.primary)
            }
        }
        .accessibilityHidden(true)
    }
}
