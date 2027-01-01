import AppKit
import Dust3DDocument
import Dust3DEditorModel
import SwiftUI
import XCTest
import simd

@testable import Dust3DEditor

/// Drive the mounted native field, because the store tests cannot prove that typed input reaches the mesh.
@MainActor final class PartHollowControlsTests: XCTestCase {
    private let partID = "{00000000-0000-4000-8000-000000000010}"

    private func tube(secondComponent: String = "") throws -> Dust3DDocument {
        let first = "{00000000-0000-4000-8000-000000000011}"
        let second = "{00000000-0000-4000-8000-000000000012}"
        return try Dust3DDocument(
            snapshotXML: Data(
                """
                <canvas originX='.5' originY='.5' originZ='.5'><nodes>
                <node id='\(first)' partId='\(partID)' x='.3' y='0' z='0' radius='.2'/>
                <node id='\(second)' partId='\(partID)' x='.3' y='1' z='0' radius='.3'/>
                </nodes><edges>
                <edge id='{00000000-0000-4000-8000-000000000013}' partId='\(partID)' from='\(first)' to='\(second)'/>
                </edges><parts>
                <part id='\(partID)' target='Model' interpolated='false' rounded='false'/>
                </parts><components>
                <component id='{00000000-0000-4000-8000-000000000001}' linkDataType='partId' linkData='\(partID)'/>
                \(secondComponent)
                </components></canvas>
                """.utf8))
    }

    func testFieldAppliesResetsRejectsAndFollowsUndo() async throws {
        _ = NSApplication.shared
        let original = try tube()
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: original.encoded())
        try await settle(store)
        store.selectPart(partID)
        try await settle(store)
        XCTAssertEqual(store.mesh?.triangleCount, 16)

        let host = NSHostingView(rootView: MountedHollowControls(store: store, partID: partID))
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: 240),
            styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderBack(nil)
        defer { window.close() }
        try await wait("The field never mounted") {
            host.layoutSubtreeIfNeeded()
            return self.editableField(in: host)?.stringValue == "0"
        }
        let field = try XCTUnwrap(editableField(in: host))
        window.makeKey()

        try type("0.25", into: field, in: window)
        try press("\u{1b}", keyCode: 53, in: window)
        try await wait("Escape did not restore the stored value") { self.text(of: field) == "0" }
        XCTAssertEqual(store.snapshot?.document.encoded(), original.encoded())
        XCTAssertFalse(store.canUndo)

        try type("0.5", into: field, in: window)
        try press("\r", keyCode: 36, in: window)
        try await settle(store)
        XCTAssertEqual(try store.snapshot?.document.partHollowThicknessSource(id: partID), "0.5")
        XCTAssertEqual(store.mesh?.triangleCount, 32, "The typed thickness must cut a cavity in the preview")

        let hollow = store.snapshot?.document.encoded()
        try type("1.5", into: field, in: window)
        try press("\r", keyCode: 36, in: window)
        XCTAssertFalse(store.isWorking, "Invalid input must not start an edit")
        try await settle(store)
        XCTAssertEqual(store.errorMessage, EditorStore.message(DocumentError.invalidPartHollowThickness))
        XCTAssertEqual(store.snapshot?.document.encoded(), hollow)

        store.undo()
        try await settle(store)
        try await wait("Undo did not refresh the field") { self.text(of: field) == "0" }
        XCTAssertEqual(store.mesh?.triangleCount, 16)
    }

    func testReturnAppliesDraftTypedBeforeAnotherEdit() async throws {
        _ = NSApplication.shared
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: try tube().encoded())
        try await settle(store)
        store.selectPart(partID)
        try await settle(store)

        let host = NSHostingView(rootView: MountedHollowControls(store: store, partID: partID))
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: 240),
            styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderBack(nil)
        defer { window.close() }
        try await wait("The field never mounted") {
            host.layoutSubtreeIfNeeded()
            return self.editableField(in: host)?.stringValue == "0"
        }
        let field = try XCTUnwrap(editableField(in: host))
        window.makeKey()

        try type("0.5", into: field, in: window)
        store.setPartDeformationScale(partID, property: .width, value: "1.5")
        try await settle(store)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(text(of: field), "0.5", "Another edit must keep the unapplied draft")
        try press("\r", keyCode: 36, in: window)
        try await settle(store)
        XCTAssertEqual(try store.snapshot?.document.partHollowThicknessSource(id: partID), "0.5")
    }

    func testApplyWorksWhenSelectedComponentsShareThePart() async throws {
        let shared = "{00000000-0000-4000-8000-000000000002}"
        let original = try tube(
            secondComponent: "<component id='\(shared)' linkDataType='partId' linkData='\(partID)'/>")
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: original.encoded())
        try await settle(store)
        store.selectComponents(["{00000000-0000-4000-8000-000000000001}", shared])
        try await settle(store)
        let snapshot = try XCTUnwrap(store.snapshot)
        XCTAssertEqual(snapshot.inspectedPart?.id, partID)
        store.setPartHollowThickness(partID, value: "0.5", target: CanvasAdjustmentTarget(snapshot: snapshot))
        try await settle(store)
        XCTAssertEqual(try store.snapshot?.document.partHollowThicknessSource(id: partID), "0.5")
    }

    func testThinWallGeneratesACavityWithoutCollapsedTriangles() async throws {
        let thin = try tube().applying(.setPartHollowThickness(id: partID, thickness: 0.001))
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: thin.encoded())
        try await settle(store)
        let mesh = try XCTUnwrap(store.mesh)
        XCTAssertEqual(mesh.triangleCount, 32)
        for corner in stride(from: 0, to: mesh.indices.count, by: 3) {
            let points = (corner..<corner + 3).map { mesh.vertices[Int(mesh.indices[$0])].position }
            XCTAssertGreaterThan(simd_length(simd_cross(points[1] - points[0], points[2] - points[0])), 0)
        }
    }

    func testControlsRenderInBothAppearancesWithoutEditing() async throws {
        let original = try tube().applying(.setPartHollowThickness(id: partID, thickness: 0.5))
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: original.encoded())
        try await settle(store)
        store.selectPart(partID)
        try await settle(store)
        for scheme in [ColorScheme.light, .dark] {
            let png = try InspectorRenderer.png(
                MountedHollowControls(store: store, partID: partID), width: 250, scheme: scheme)
            XCTAssertGreaterThan(png.count, 100)
            if let path = ProcessInfo.processInfo.environment["DUST3D_UI_QA_OUTPUT_DIR"] {
                let name = "part-hollow-" + (scheme == .dark ? "dark" : "light") + ".png"
                try png.write(to: URL(fileURLWithPath: path, isDirectory: true).appendingPathComponent(name))
            }
            XCTAssertEqual(store.snapshot?.document.encoded(), original.encoded())
            XCTAssertFalse(store.canUndo)
        }
    }

    private func type(_ text: String, into field: NSTextField, in window: NSWindow) throws {
        field.selectText(nil)
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        editor.insertText(text, replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
        // A real key press arrives in a later event, after SwiftUI has refreshed the focused field's handlers.
        window.contentView?.layoutSubtreeIfNeeded()
    }

    private func press(_ characters: String, keyCode: UInt16, in window: NSWindow) throws {
        window.sendEvent(
            try XCTUnwrap(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode)))
    }

    private func text(of field: NSTextField) -> String { field.currentEditor()?.string ?? field.stringValue }

    private func editableField(in view: NSView) -> NSTextField? {
        if let field = view as? NSTextField, field.isEditable { return field }
        return view.subviews.lazy.compactMap { self.editableField(in: $0) }.first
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

/// Recapture the edit target on every accepted snapshot, as the part inspector does.
private struct MountedHollowControls: View {
    let store: EditorStore
    let partID: String

    var body: some View {
        if let snapshot = store.snapshot {
            PartHollowControls(store: store, partID: partID, target: CanvasAdjustmentTarget(snapshot: snapshot))
        }
    }
}
