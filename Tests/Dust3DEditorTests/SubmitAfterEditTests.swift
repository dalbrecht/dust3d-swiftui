import AppKit
import Dust3DDocument
import Dust3DEditorModel
import SwiftUI
import XCTest

@testable import Dust3DEditor

/// Type into each mounted field, make another edit, then press Return.
///
/// Store tests cannot cover this, because a focused field can keep a submit handler with an outdated edit target.
@MainActor final class SubmitAfterEditTests: XCTestCase {
    private let partID = "{00000000-0000-4000-8000-000000000010}"
    private let nodeID = "{00000000-0000-4000-8000-000000000011}"
    private let componentID = "{00000000-0000-4000-8000-000000000001}"

    func testInspectorRotation() async throws {
        try await assertReturnApplies(
            "0.25", over: "0.0", select: { $0.selectPart(self.partID) },
            result: { $0.parts.first?.cutRotation.map { String($0) } },
            content: { store, snapshot in
                PartCutFaceControls(
                    store: store, part: snapshot.parts[0], inspectorTarget: CanvasAdjustmentTarget(snapshot: snapshot))
            })
    }

    func testGraphRotation() async throws {
        try await assertReturnApplies(
            "0.25", over: "0.0", select: { $0.select(self.nodeID) },
            result: { $0.parts.first?.cutRotation.map { String($0) } },
            content: { store, snapshot in
                PartCutFaceControls(
                    store: store, part: snapshot.parts[0], graphTarget: GraphPartCrossSectionTarget(snapshot: snapshot))
            })
    }

    func testInspectorWidthScale() async throws {
        try await assertReturnApplies(
            "1.5", over: "0.75", select: { $0.selectPart(self.partID) },
            result: { $0.parts.first?.deformationScale(.width).map { String($0) } },
            content: { store, _ in self.selectionInspector(store) })
    }

    func testGraphThicknessScale() async throws {
        try await assertReturnApplies(
            "1.5", over: "1.25", select: { $0.select(self.nodeID) },
            result: { $0.parts.first?.deformationScale(.thickness).map { String($0) } },
            content: { store, snapshot in
                PartDeformationControls(
                    store: store, part: snapshot.parts[0], graphTarget: GraphPartCrossSectionTarget(snapshot: snapshot))
            })
    }

    func testPartName() async throws {
        try await assertReturnApplies(
            "Torso", over: "Tube", select: { $0.selectPart(self.partID) },
            result: { $0.parts.first?.name }, content: { store, _ in self.selectionInspector(store) })
    }

    func testReturnDuringAnotherEdit() async throws {
        try await assertReturnApplies(
            "1.5", over: "0.75", whileWorking: true, select: { $0.selectPart(self.partID) },
            result: { $0.parts.first?.deformationScale(.width).map { String($0) } },
            content: { store, _ in self.selectionInspector(store) })
    }

    func testReturnDuringSelectionChangeKeepsBothNames() async throws {
        let document = try Dust3DDocument(
            snapshotXML: Data(
                """
                <canvas><parts><part id='a' name='Tube'/><part id='b' name='Arm'/></parts>
                <components><component id='first' linkDataType='partId' linkData='a'/>
                <component id='second' linkDataType='partId' linkData='b'/></components></canvas>
                """.utf8))
        try await assertReturnApplies(
            "Torso", over: "Tube", whileWorking: true, in: document, select: { $0.selectPart("a") },
            anotherEdit: { $0.selectPart("b") },
            result: { $0.parts.map(\.name).joined(separator: ",") }, expected: "Tube,Arm",
            content: { store, _ in self.selectionInspector(store) })
    }

    func testInspectorMaterial() async throws {
        try await assertReturnApplies(
            "0.5", over: "0.25", select: { $0.selectPart(self.partID) },
            result: { $0.parts.first?.materialValue(.metallic).map { String($0) } },
            content: { store, _ in self.selectionInspector(store) })
    }

    func testGraphMaterial() async throws {
        try await assertReturnApplies(
            "0.5", over: "0.25", select: { $0.select(self.nodeID) },
            result: { $0.parts.first?.materialValue(.metallic).map { String($0) } },
            content: { store, snapshot in
                PartMaterialControls(
                    store: store, part: snapshot.parts[0], graphTarget: GraphModelPartTarget(snapshot: snapshot))
            })
    }

    func testNodeTaper() async throws {
        try await assertReturnApplies(
            "1.5", over: "1.0", select: { $0.select(self.nodeID) },
            result: { $0.selectedNode?.deformationScale(.width).map { String($0) } },
            content: { store, snapshot in
                if let node = snapshot.selectedNode {
                    NodeDeformationField(
                        store: store, node: node, property: .width, target: CanvasAdjustmentTarget(snapshot: snapshot))
                }
            })
    }

    func testComponentSmoothing() async throws {
        try await assertReturnApplies(
            "45", over: "30.0", select: { $0.selectComponent(self.componentID) },
            result: { $0.selectedComponent?.smoothCutoffDegrees.map { String($0) } }, expected: "45.0",
            content: { store, _ in self.selectionInspector(store) })
    }

    func testEquipmentSlot() async throws {
        try await assertReturnApplies(
            "armor/3", over: "armor/2", select: { $0.selectComponent(self.componentID) },
            result: { $0.selectedComponent?.equipmentSlot },
            content: { store, _ in self.selectionInspector(store) })
    }

    func testComponentName() async throws {
        try await assertReturnApplies(
            "Torso", over: "Body", select: { $0.selectComponent(self.componentID) },
            result: { $0.selectedComponent?.name }, expected: "Torso @armor/2",
            content: { store, _ in self.selectionInspector(store) })
    }

    func testBatchStitching() async throws {
        let groups: Set<String> = ["line-a", "line-b"]
        let document = try Dust3DDocument(
            snapshotXML: Data(
                """
                <canvas><parts><part id='a' target='StitchingLine'/><part id='b' target='StitchingLine'/></parts>
                <components><component id='line-a' targetSegments='2'>
                <component id='leaf-a' linkDataType='partId' linkData='a'/></component>
                <component id='line-b' targetSegments='2'>
                <component id='leaf-b' linkDataType='partId' linkData='b'/></component></components></canvas>
                """.utf8))
        try await assertReturnApplies(
            "24", over: "2", in: document, select: { $0.selectComponents(groups) },
            anotherEdit: { $0.renamePart("a", name: "Front") },
            result: { snapshot in
                snapshot.selectedComponentRows.map { String($0.component.stitching.targetSegments ?? -1) }
                    .joined(separator: ",")
            }, expected: "24,24",
            content: { store, snapshot in
                let target = ComponentStitchingBatchTarget(snapshot: snapshot)
                StitchingNumberControl(title: "Segments", identifier: "segments", identity: "groups", source: "2") {
                    store.setBatchStitchingSegments($0, target: target)
                }
            })
    }

    func testSurfaceScalar() async throws {
        try await assertReturnApplies(
            "0.8", over: "0.35", in: try groups(), select: { $0.selectComponent("group-a") },
            anotherEdit: { $0.renamePart("a", name: "Front") },
            result: { $0.selectedComponent?.wrapping.scalarText(.belly) },
            content: { store, _ in self.selectionInspector(store) })
    }

    func testSurfaceInk() async throws {
        try await assertReturnApplies(
            "#ABCDEF", over: "#123456", in: try groups(), select: { $0.selectComponent("group-a") },
            anotherEdit: { $0.renamePart("a", name: "Front") },
            result: { $0.selectedComponent?.wrapping.inkText },
            content: { store, _ in self.selectionInspector(store) })
    }

    func testBatchSmoothing() async throws {
        try await assertBatchReturnApplies("45", over: "30.0", expected: "45.0") {
            $0.smoothCutoffDegrees.map { String($0) }
        }
    }

    func testBatchColor() async throws {
        try await assertBatchReturnApplies("#ABCDEF", over: "", leaves: "") {
            if case .value(let color) = $0.color { color.archiveValue } else { nil }
        }
    }

    func testBatchWrapping() async throws {
        // The color field is the first blank field and Target Faces is the second.
        try await assertBatchReturnApplies("500", over: "", at: 1, leaves: "") {
            $0.wrapping.targetFaces.map { String($0) }
        }
    }

    func testBatchInk() async throws {
        try await assertBatchReturnApplies("#ABCDEF", over: "#123456") { $0.wrapping.inkText }
    }

    func testMixedBatchDraftClearsWhenOneGroupChanges() async throws {
        try await assertReturnApplies(
            "500", over: "", at: 1, keepsDraft: false, in: try groups(faces: ("200", "300")),
            select: { $0.selectComponents(["group-a", "group-b"]) },
            anotherEdit: { $0.setComponentWrapFaces("group-a", faces: "250") },
            result: { $0.selectedComponentRows.first?.component.wrapping.targetFaces.map { String($0) } },
            content: { store, _ in self.selectionInspector(store) })
    }

    private func assertBatchReturnApplies(
        _ draft: String, over initial: String, at index: Int = 0, expected: String? = nil, leaves: String? = nil,
        value: @escaping (DocumentComponent) -> String?
    ) async throws {
        try await assertReturnApplies(
            draft, over: initial, at: index, in: try groups(), select: { $0.selectComponents(["group-a", "group-b"]) },
            anotherEdit: { $0.renamePart("a", name: "Front") },
            result: { snapshot in
                let values = Set(snapshot.selectedComponentRows.map { value($0.component) })
                return values.count == 1 ? values.first.flatMap { $0 } : "mixed"
            }, expected: expected, leaves: leaves,
            content: { store, _ in self.selectionInspector(store) })
    }

    private func groups(faces: (String, String) = ("100", "100")) throws -> Dust3DDocument {
        let finish = "wrap='Skin' wrapPattern='Spots' wrapPatternColor='#123456' wrapBelly='0.35'"
        return try Dust3DDocument(
            snapshotXML: Data(
                """
                <canvas originX='.5' originY='.5' originZ='.5'><parts><part id='a'/><part id='b'/></parts><components>
                <component id='group-a' wrapFaces='\(faces.0)' smoothCutoffDegrees='30' \(finish)>
                <component id='leaf-a' linkDataType='partId' linkData='a'/></component>
                <component id='group-b' wrapFaces='\(faces.1)' smoothCutoffDegrees='30' \(finish)>
                <component id='leaf-b' linkDataType='partId' linkData='b'/></component></components></canvas>
                """.utf8))
    }

    private func selectionInspector(_ store: EditorStore) -> some View {
        NodeInspector(store: store).environment(EditorPasteboard())
    }

    private func assertReturnApplies<Content: View>(
        _ draft: String, over initial: String, at index: Int = 0, whileWorking: Bool = false,
        keepsDraft: Bool = true, in document: Dust3DDocument? = nil,
        select: (EditorStore) -> Void, anotherEdit: ((EditorStore) -> Void)? = nil,
        result: (EditorSnapshot) -> String?, expected: String? = nil, leaves: String? = nil,
        @ViewBuilder content: @escaping (EditorStore, EditorSnapshot) -> Content
    ) async throws {
        _ = NSApplication.shared
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: try (document ?? tube()).encoded())
        try await settle(store)
        select(store)
        try await settle(store)
        if !whileWorking { XCTAssertNotEqual(store.snapshot.flatMap(result), expected ?? draft) }

        let host = NSHostingView(rootView: MountedControls(store: store, content: content))
        let window = NSWindow(
            contentRect: NSRect(x: -10000, y: -10000, width: 320, height: 640),
            styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderBack(nil)
        defer { window.close() }
        try await wait("The field never mounted") {
            host.layoutSubtreeIfNeeded()
            return self.field(showing: initial, at: index, in: host) != nil
        }
        let field = try XCTUnwrap(self.field(showing: initial, at: index, in: host))
        window.makeKey()

        field.selectText(nil)
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        editor.insertText(draft, replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
        host.layoutSubtreeIfNeeded()
        let revision = store.snapshot?.documentRevision
        if let anotherEdit {
            anotherEdit(store)
        } else {
            store.setPartModifier(partID, property: .hardJoin, value: true)
        }
        if whileWorking {
            XCTAssertTrue(store.isWorking, "Return must arrive during the other edit")
        } else {
            try await settle(store)
            host.layoutSubtreeIfNeeded()
            XCTAssertNotEqual(store.snapshot?.documentRevision, revision, "The other edit must change the document")
            guard keepsDraft else {
                XCTAssertEqual(field.stringValue, "", "A change to the same setting must clear the draft")
                return
            }
            XCTAssertEqual(editor.string, draft, "Another edit must keep the unapplied draft")
            XCTAssertTrue(window.firstResponder === editor, "Another edit must keep the field focused")
        }

        window.sendEvent(
            try XCTUnwrap(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: "\r",
                    charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36)))
        try await settle(store)
        if whileWorking {
            // Let the view see the finished edit, then wait for the submission it held.
            for _ in 0..<20 {
                host.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(10))
            }
            try await settle(store)
        }
        XCTAssertEqual(store.snapshot.flatMap(result), expected ?? draft)
        host.layoutSubtreeIfNeeded()
        XCTAssertFalse(window.firstResponder === editor, "Undo must reach the document after Return")
        if let leaves { XCTAssertEqual(field.stringValue, leaves, "An applied draft must clear") }
    }

    private func tube() throws -> Dust3DDocument {
        let second = "{00000000-0000-4000-8000-000000000012}"
        return try Dust3DDocument(
            snapshotXML: Data(
                """
                <canvas originX='.5' originY='.5' originZ='.5'><nodes>
                <node id='\(nodeID)' partId='\(partID)' x='.3' y='0' z='0' radius='.2'/>
                <node id='\(second)' partId='\(partID)' x='.3' y='1' z='0' radius='.3'/>
                </nodes><edges>
                <edge id='{00000000-0000-4000-8000-000000000013}' partId='\(partID)' from='\(nodeID)' to='\(second)'/>
                </edges><parts>
                <part id='\(partID)' name='Tube' target='Model' deformWidth='0.75' deformThickness='1.25'
                metallic='0.25'/>
                </parts><components>
                <component id='\(componentID)' name='Body @armor/2' smoothCutoffDegrees='30' linkDataType='partId'
                linkData='\(partID)'/>
                </components></canvas>
                """.utf8))
    }

    /// Find a field by its text, counting from the top when several match.
    private func field(showing text: String, at index: Int, in host: NSView) -> NSTextField? {
        let matches = fields(in: host).filter { $0.isEditable && $0.stringValue == text }
        let top = { (field: NSTextField) in field.convert(field.bounds, to: host).minY }
        let ordered = matches.sorted { top($0) < top($1) }
        return ordered.indices.contains(index) ? ordered[index] : nil
    }

    private func fields(in view: NSView) -> [NSTextField] {
        (view as? NSTextField).map { [$0] } ?? view.subviews.flatMap { fields(in: $0) }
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

extension ComponentWrappingSettings {
    fileprivate func scalarText(_ property: ComponentSurfaceScalar) -> String? {
        surfaceDetails.scalarValue(property).map { String($0) }
    }

    fileprivate var inkText: String? {
        if case .value(let color) = surfaceDetails.ink { color.archiveValue } else { nil }
    }
}

/// Rebuild the controls for every accepted snapshot and disable them during an edit, as the inspectors do.
private struct MountedControls<Content: View>: View {
    let store: EditorStore
    @ViewBuilder let content: (EditorStore, EditorSnapshot) -> Content

    var body: some View {
        if let snapshot = store.snapshot {
            content(store, snapshot).disabled(store.isWorking).environment(store)
        }
    }
}
