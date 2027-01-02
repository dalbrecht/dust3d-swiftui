import SwiftUI

/// The line below the canvas. Its height never changes: a taller row would resize the canvas, which cancels add mode.
struct EditorStatusRow: View {
    let nodeCount: Int
    let isWorking: Bool
    let isMovingOrigin: Bool

    var body: some View {
        HStack {
            Text("\(nodeCount) nodes")
            Spacer()
            if isWorking {
                ProgressView().controlSize(.small)
                Text("Applying edit…")
            } else {
                Text(
                    isMovingOrigin
                        ? "Drag the origin marker · Escape cancels · Axis locks apply"
                        : "Drag empty canvas to select · Shift-drag to add · Drag nodes to move")
            }
        }
        .frame(height: 16)
        .font(.caption).foregroundStyle(.secondary).padding(10)
    }
}
