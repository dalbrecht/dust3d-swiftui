import Dust3DDocument
import Foundation
import XCTest

final class PartModelImportTests: XCTestCase {
    private let modelID = "{44444444-4444-4444-8444-444444444444}"
    private var assetName: String { "models/\(modelID).glb" }

    private func document() throws -> Dust3DDocument {
        let model = Data(
            """
            <canvas><nodes><node id='n' partId='p' x='.5' y='.5' z='.5' radius='.1'/></nodes><edges/>
            <parts><part id='p' locked='true' cutRotation='.25' future='keep'/><part id='q'/></parts>
            <components><component id='c' linkDataType='partId' linkData='p' inverse='true'/>
            <component id='d' linkDataType='partId' linkData='q' combineMode='Inversion'/></components></canvas>
            """.utf8)
        let header =
            "<ds3><model name='model.xml' offset='0' size='\(model.count)'/><asset name='opaque.bin' offset='\(model.count)' size='4'/></ds3>"
        let prefix = "DUST3D 1.0 xml "
        return try Dust3DDocument(
            data: Data((prefix + String(format: "%010d\r\n", prefix.utf8.count + 12 + header.utf8.count) + header).utf8)
                + model + Data([0, 255, 10, 128]))
    }

    private func envelope(version: UInt8 = 2, declared: UInt8 = 24) -> Data {
        Data("glTF".utf8) + Data([version, 0, 0, 0, declared, 0, 0, 0]) + Data(repeating: 7, count: 12)
    }

    private func element(_ document: Dust3DDocument, _ path: String) throws -> XMLElement {
        try XCTUnwrap(try XMLDocument(data: document.modelXML).nodes(forXPath: path).first as? XMLElement)
    }

    func testImportEmbedsModelAndLeavesBooleanCombinationInOneExactUndoStep() throws {
        let source = try document()
        var history = DocumentHistory(document: source)
        try history.apply(.importPartModel(id: "p", modelID: modelID, glb: envelope()))
        let changed = history.document

        let part = try element(changed, "//part[@id='p']")
        XCTAssertEqual(part.attribute(forName: "target")?.stringValue, "ImportedModel")
        XCTAssertEqual(part.attribute(forName: "importedModelId")?.stringValue, modelID)
        XCTAssertEqual(part.attribute(forName: "future")?.stringValue, "keep")
        XCTAssertEqual(part.attribute(forName: "cutRotation")?.stringValue, ".25")
        XCTAssertEqual(changed.asset(named: assetName), envelope())
        XCTAssertEqual(changed.asset(named: "opaque.bin"), source.asset(named: "opaque.bin"))
        XCTAssertEqual(
            try element(changed, "//component[@id='c']").attribute(forName: "combineMode")?.stringValue, "Uncombined")
        XCTAssertEqual(
            try element(changed, "//component[@id='d']").attribute(forName: "combineMode")?.stringValue, "Inversion")
        XCTAssertEqual(try Dust3DDocument(data: changed.encoded()).encoded(), changed.encoded())

        XCTAssertTrue(history.undo())
        XCTAssertEqual(history.document.encoded(), source.encoded())
        XCTAssertFalse(history.canUndo)
        XCTAssertTrue(history.redo())
        XCTAssertEqual(history.document.encoded(), changed.encoded())
    }

    func testReplacingModelKeepsTheEarlierAssetAndAChosenCombination() throws {
        let first = try document().applying(.importPartModel(id: "p", modelID: modelID, glb: envelope()))
            .applying(.setComponentCombineMode(id: "c", mode: .normal))
        let nextID = "55555555-5555-4555-8555-555555555555"
        let replaced = try first.applying(.importPartModel(id: "p", modelID: nextID, glb: envelope()))
        XCTAssertEqual(
            try element(replaced, "//part[@id='p']").attribute(forName: "importedModelId")?.stringValue, "{\(nextID)}")
        XCTAssertNotNil(replaced.asset(named: assetName))
        XCTAssertNotNil(replaced.asset(named: "models/{\(nextID)}.glb"))
        XCTAssertEqual(
            try element(replaced, "//component[@id='c']").attribute(forName: "combineMode")?.stringValue, "Normal")
    }

    func testInvalidInputRejectsWithoutChangingHistory() throws {
        let source = try document()
        let used = try source.applying(.importPartModel(id: "q", modelID: modelID, glb: envelope()))
        let cases: [(Dust3DDocument, DocumentCommand, DocumentError)] = [
            (source, .importPartModel(id: "p", modelID: modelID, glb: Data("glTF".utf8)), .invalidPartModel),
            (source, .importPartModel(id: "p", modelID: modelID, glb: envelope(version: 1)), .invalidPartModel),
            (source, .importPartModel(id: "p", modelID: modelID, glb: envelope(declared: 25)), .invalidPartModel),
            (source, .importPartModel(id: "p", modelID: "../model", glb: envelope()), .invalidPartModel),
            (source, .importPartModel(id: "x", modelID: modelID, glb: envelope()), .missingPart("x")),
            (used, .importPartModel(id: "p", modelID: modelID, glb: envelope()), .conflictingAsset(assetName)),
        ]
        for (document, command, expected) in cases {
            var history = DocumentHistory(document: document)
            XCTAssertThrowsError(try history.apply(command)) { XCTAssertEqual($0 as? DocumentError, expected) }
            XCTAssertEqual(history.document.encoded(), document.encoded())
            XCTAssertFalse(history.canUndo)
        }
    }
}
