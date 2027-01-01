import Dust3DDocument
import Dust3DEditorModel
import Dust3DKit
import Foundation
import XCTest

@testable import Dust3DEditor

private actor HeldPartModels: PartModelServing {
    private var pending: CheckedContinuation<Data, any Error>?
    private var waiter: CheckedContinuation<Void, Never>?

    func importModel(url: URL) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            pending = continuation
            waiter?.resume()
            waiter = nil
        }
    }
    func waitUntilStarted() async {
        if pending != nil { return }
        await withCheckedContinuation { waiter = $0 }
    }
    func finish(_ data: Data) {
        pending?.resume(returning: data)
        pending = nil
    }
}

@MainActor
final class PartModelImportTests: XCTestCase {
    private let partID = "{aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa}"
    private let nodeIDs = ["{11111111-1111-4111-8111-111111111111}", "{22222222-2222-4222-8222-222222222222}"]

    private func document() throws -> Dust3DDocument {
        try Dust3DDocument(data: Dust3DDocument.emptyArchive())
            .applying(
                .addNode(
                    id: nodeIDs[0], partID: partID, componentID: "{cccccccc-cccc-4ccc-8ccc-cccccccccccc}",
                    position: .init(x: 0.5, y: 0.3, z: 0.5), radius: 0.1)
            )
            .applying(
                .addNode(
                    id: nodeIDs[1], partID: partID, componentID: nil,
                    position: .init(x: 0.5, y: 0.7, z: 0.5), radius: 0.1)
            )
            .applying(.addEdge(id: "{33333333-3333-4333-8333-333333333333}", from: nodeIDs[0], to: nodeIDs[1]))
    }

    private func model() throws -> Data {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Dust3DKitTests/Fixtures/ImportedSurface.ds3")
        let archive = try Dust3DDocument(data: Data(contentsOf: url))
        return try XCTUnwrap(archive.asset(named: "models/{00000300-0000-4000-8000-000000000300}.glb"))
    }

    /// Add top-level members to the model's JSON chunk, whose bytes are four-byte aligned.
    private func model(adding members: String) throws -> Data {
        let source = try model()
        let size = source[12..<16].enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
        var json = Data("{\(members),".utf8) + source[21..<(20 + size)]
        while json.count % 4 != 0 { json.append(0x20) }
        let rest = source[(20 + size)...]
        var result = Data(source[..<8])
        for value in [UInt32(20 + json.count + rest.count), UInt32(json.count)] {
            withUnsafeBytes(of: value.littleEndian) { result.append(contentsOf: $0) }
        }
        return result + source[16..<20] + json + rest
    }

    private func file(_ name: String, _ data: Data) throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    private func settle(_ store: EditorStore) async throws {
        for _ in 0..<1000 {
            if !store.isWorking && !store.isPreparingPartModel && !store.isGenerating { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Model import did not settle")
    }

    private func choose(_ url: URL, in store: EditorStore) throws {
        let target = CanvasAdjustmentTarget(snapshot: try XCTUnwrap(store.snapshot))
        store.choosePartModel(partID, target: target)
        store.finishPartModelChoice(
            requestID: try XCTUnwrap(store.partModelChoiceRequestID), result: .success([url]))
        XCTAssertNil(store.partModelChoiceRequestID)
    }

    func testChosenFileIsDrawnOnThePartAndUndoesExactly() async throws {
        let source = try document()
        let glb = try model()
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: source.encoded())
        try await settle(store)
        try choose(file("Crate.glb", glb), in: store)
        XCTAssertTrue(store.isPreparingPartModel)
        try await settle(store)
        await store.materialGeneration?.value

        XCTAssertNil(store.errorMessage)
        let changed = try XCTUnwrap(store.snapshot?.document)
        let part = try XCTUnwrap(store.snapshot?.parts.first)
        XCTAssertTrue(part.isImportedModel)
        let xml = try XMLDocument(data: changed.modelXML)
        XCTAssertEqual(try xml.nodes(forXPath: "//component/@combineMode").first?.stringValue, "Uncombined")
        let modelID = try XCTUnwrap(try xml.nodes(forXPath: "//part/@importedModelId").first?.stringValue)
        XCTAssertEqual(changed.asset(named: "models/\(modelID).glb"), glb)
        XCTAssertNotNil(store.mesh)
        XCTAssertNotNil(store.importedMaterials)

        store.undo()
        try await settle(store)
        XCTAssertEqual(store.snapshot?.document.encoded(), source.encoded())
        XCTAssertFalse(store.canUndo)
    }

    func testRiggedSceneImportsItsGeometryAndNamesWhatIsLeftOut() async throws {
        let scene =
            #""nodes":[{"mesh":0,"skin":0},{"children":[2],"scale":[-1,1,1]},{"mesh":0,"translation":[3,0,0]}],"#
            + #""skins":[{"joints":[0]}],"animations":[{}]"#
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: try document().encoded())
        try await settle(store)
        try choose(file("Rigged.glb", model(adding: scene)), in: store)
        try await settle(store)
        await store.materialGeneration?.value

        XCTAssertNil(store.errorMessage)
        let changed = try XCTUnwrap(store.snapshot?.document)
        let single = try document()
            .applying(
                .importPartModel(id: partID, modelID: "{44444444-4444-4444-8444-444444444444}", glb: model()))
        XCTAssertEqual(
            try MeshLoader.load(data: changed.encoded()).triangleCount,
            try MeshLoader.load(data: single.encoded()).triangleCount * 2)
        let warning = try XCTUnwrap(store.previewCompatibilityWarning)
        XCTAssertTrue(warning.hasSuffix("Left out of the imported models: animation, skeleton."), warning)
    }

    func testUnreadableModelsNameTheFileAndKeepTheDocument() async throws {
        let source = try document()
        var damaged = try model()
        damaged.replaceSubrange(20..<24, with: Data("????".utf8))
        let store = EditorStore()
        defer { store.stop() }
        await store.load(data: source.encoded())
        try await settle(store)
        for (name, data, cause) in [
            ("Notes.glb", Data("not a model".utf8), "Choose a complete glTF 2.0 binary file."),
            ("Damaged.glb", damaged, "GLB: "),
        ] {
            try choose(file(name, data), in: store)
            try await settle(store)
            let message = try XCTUnwrap(store.errorMessage)
            XCTAssertTrue(message.hasPrefix("Could not import \(name): "), message)
            XCTAssertTrue(message.contains(cause), message)
            XCTAssertEqual(store.snapshot?.document.encoded(), source.encoded())
            XCTAssertFalse(store.canUndo)
        }
    }

    func testCancelledOrOutdatedImportsNeverChangeTheDocument() async throws {
        let source = try document()
        let service = HeldPartModels()
        let store = EditorStore(partModels: service)
        defer { store.stop() }
        await store.load(data: source.encoded())
        try await settle(store)
        let url = URL(fileURLWithPath: "/unused.glb")

        try choose(url, in: store)
        let cancelled = try XCTUnwrap(store.partModelPreparation)
        await service.waitUntilStarted()
        store.cancelPartModelPreparation()
        XCTAssertFalse(store.isPreparingPartModel)
        await service.finish(try model())
        await cancelled.value
        XCTAssertEqual(store.snapshot?.document.encoded(), source.encoded())

        try choose(url, in: store)
        let outdated = try XCTUnwrap(store.partModelPreparation)
        await service.waitUntilStarted()
        store.renamePart(partID, name: "Renamed")
        XCTAssertFalse(store.isPreparingPartModel)
        await service.finish(try model())
        await outdated.value
        try await settle(store)
        XCTAssertEqual(store.snapshot?.parts.first?.name, "Renamed")
        XCTAssertEqual(store.snapshot?.parts.first?.isImportedModel, false)
        XCTAssertNil(store.errorMessage)
    }
}
