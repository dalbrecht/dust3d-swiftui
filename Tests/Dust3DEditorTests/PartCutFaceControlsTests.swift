import AppKit
import Dust3DDocument
import Dust3DEditorModel
import SwiftUI
import XCTest

@testable import Dust3DEditor

/// Drive the mounted rotation field, because the store tests cannot prove that Return reaches the current target.
@MainActor final class PartCutFaceControlsTests: XCTestCase {
    private let partID = "{00000000-0000-4000-8000-000000000010}"
    private let nodeID = "{00000000-0000-4000-8000-000000000011}"

    func testReturnAppliesInspectorDraftTypedBeforeAnotherEdit() async throws {
        try await assertReturnAppliesDraftAfterAnotherEdit(graph: false) { $0.selectPart(self.partID) }
    }

    func testReturnAppliesGraphDraftTypedBeforeAnotherEdit() async throws {
        try await assertReturnAppliesDraftAfterAnotherEdit(graph: true) { $0.select(self.nodeID) }
    }

    private func assertReturnAppliesDraftAfterAnotherEdit(graph: Bool, select: (EditorStore) -> Void) async throws {
        _ = NSApplication.shared
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: try document().encoded())
        try await settle(store)
        select(store)
        try await settle(store)

        let host = NSHostingView(rootView: MountedCutFaceControls(store: store, graph: graph))
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: 480),
            styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderBack(nil)
        defer { window.close() }
        try await wait("The rotation field never mounted") {
            host.layoutSubtreeIfNeeded()
            return self.rotationField(in: host) != nil
        }
        let field = try XCTUnwrap(rotationField(in: host))
        window.makeKey()

        field.selectText(nil)
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        editor.insertText("0.25", replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
        host.layoutSubtreeIfNeeded()
        store.setPartDeformationScale(partID, property: .width, value: "1.5")
        try await settle(store)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(store.snapshot?.parts.first?.deformationScale(.width), 1.5)
        XCTAssertEqual(editor.string, "0.25", "Another edit must keep the unapplied draft")

        window.sendEvent(
            try XCTUnwrap(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: "\r",
                    charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)))
        try await settle(store)
        XCTAssertEqual(store.snapshot?.parts.first?.cutRotation, 0.25)
        XCTAssertNil(store.errorMessage)
    }

    private func document() throws -> Dust3DDocument {
        let second = "{00000000-0000-4000-8000-000000000012}"
        return try Dust3DDocument(
            snapshotXML: Data(
                """
                <canvas originX='.5' originY='.5' originZ='.5'><nodes>
                <node id='\(nodeID)' partId='\(partID)' x='.3' y='0' z='0' radius='.2'/>
                <node id='\(second)' partId='\(partID)' x='.3' y='1' z='0' radius='.3'/>
                </nodes><edges>
                <edge id='{00000000-0000-4000-8000-000000000013}' partId='\(partID)' from='\(nodeID)' to='\(second)'/>
                </edges><parts><part id='\(partID)' target='Model'/></parts><components>
                <component id='{00000000-0000-4000-8000-000000000001}' linkDataType='partId' linkData='\(partID)'/>
                </components></canvas>
                """.utf8))
    }

    private func rotationField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable, field.stringValue == "0.0" { return field }
        return view.subviews.lazy.compactMap { self.rotationField(in: $0) }.first
    }

    private func settle(_ store: EditorStore) async throws {
        try await wait("The edit or preview did not settle") {
            !store.isWorking && !store.isGenerating && !store.isBakingMaterials
        }
    }

    private func wait(_ failure: String, until condition: () -> Bool) async throws {
        for _ in 0..<1000 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail(failure)
    }
}

/// Recapture the edit target on every accepted snapshot, as the part and node inspectors do.
private struct MountedCutFaceControls: View {
    let store: EditorStore
    let graph: Bool

    var body: some View {
        if let snapshot = store.snapshot, let part = snapshot.parts.first {
            if graph {
                PartCutFaceControls(
                    store: store, part: part, graphTarget: GraphPartCrossSectionTarget(snapshot: snapshot)
                )
            } else {
                PartCutFaceControls(
                    store: store, part: part, inspectorTarget: CanvasAdjustmentTarget(snapshot: snapshot)
                )
            }
        }
    }
}
