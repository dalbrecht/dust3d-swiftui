import Dust3DDocument
import Foundation
import XCTest

final class HollowArchiveTests: XCTestCase {
    func testPartRenameAndReopenPreserveHollowThickness() throws {
        let xml = "<canvas><parts><part id='p' hollowThickness='0.625'/></parts></canvas>"
        let document = try Dust3DDocument(snapshotXML: Data(xml.utf8))
        let renamed = try document.applying(.setPartName(id: "p", name: "Tube"))
        let reopened = try Dust3DDocument(data: renamed.encoded())
        let model = try XMLDocument(data: reopened.modelXML)
        let part = try XCTUnwrap(model.nodes(forXPath: "/canvas/parts/part").first as? XMLElement)
        XCTAssertEqual(part.attribute(forName: "name")?.stringValue, "Tube")
        XCTAssertEqual(try reopened.partHollowThicknessSource(id: "p"), "0.625")
    }

    func testHollowEditStoresValueAndSolidEndpoint() throws {
        let xml = "<canvas><parts><part id='p'/></parts></canvas>"
        let original = try Dust3DDocument(snapshotXML: Data(xml.utf8))
        XCTAssertNil(try original.partHollowThicknessSource(id: "p"))
        XCTAssertThrowsError(try original.partHollowThicknessSource(id: "missing"))
        let command = DocumentCommand.setPartHollowThickness(id: "p", thickness: 0.5)
        let edited = try original.applying(command)
        let model = try XMLDocument(data: edited.modelXML)
        let part = try XCTUnwrap(model.nodes(forXPath: "/canvas/parts/part").first as? XMLElement)
        XCTAssertEqual(part.attribute(forName: "hollowThickness")?.stringValue, "0.5")
        XCTAssertEqual(try edited.applying(command).modelXML, edited.modelXML)
        let solid = try edited.applying(.setPartHollowThickness(id: "p", thickness: 1))
        let reopened = try Dust3DDocument(data: solid.encoded())
        XCTAssertEqual(try reopened.partHollowThicknessSource(id: "p").flatMap(Double.init), 1)
        XCTAssertEqual(try solid.applying(.setPartHollowThickness(id: "p", thickness: 1)).encoded(), solid.encoded())
    }

    func testLegacyEndpointSurvivesUnrelatedEdit() throws {
        let xml = "<canvas><parts><part id='p' hollowThickness='1'/></parts></canvas>"
        let document = try Dust3DDocument(snapshotXML: Data(xml.utf8))
        let renamed = try document.applying(.setPartName(id: "p", name: "Tube"))
        let reopened = try Dust3DDocument(data: renamed.encoded())
        XCTAssertEqual(try reopened.partHollowThicknessSource(id: "p"), "1")
    }

    func testClearHollowAndRejectInvalidValues() throws {
        let xml = "<canvas><parts><part id='p' hollowThickness='0.5'/></parts></canvas>"
        let document = try Dust3DDocument(snapshotXML: Data(xml.utf8))
        for value in [Double.nan, .infinity, -0.1, 1.1, 1e-20] {
            XCTAssertThrowsError(try document.applying(.setPartHollowThickness(id: "p", thickness: value))) {
                XCTAssertEqual($0 as? DocumentError, .invalidPartHollowThickness)
            }
        }
        let cleared = try document.applying(.setPartHollowThickness(id: "p", thickness: 0))
        XCTAssertNil(try cleared.partHollowThicknessSource(id: "p"))
    }

    func testReapplyingCommaDecimalKeepsExactArchive() throws {
        let xml = "<canvas><parts><part id='p' hollowThickness='0,5'/></parts></canvas>"
        let document = try Dust3DDocument(snapshotXML: Data(xml.utf8))
        let same = try document.applying(.setPartHollowThickness(id: "p", thickness: 0.5))
        XCTAssertEqual(same.encoded(), document.encoded())
        let changed = try document.applying(.setPartHollowThickness(id: "p", thickness: 0.25))
        XCTAssertEqual(try changed.partHollowThicknessSource(id: "p"), "0.25")
    }

    func testInputRejectsCollapsedWallsAndReportsQtSaveThreshold() {
        for (text, value) in [("0", 0), (" 0.5 ", 0.5), ("0,5", 0.5), ("1", 1), ("0.001", 0.001)] {
            XCTAssertEqual(PartHollowThickness.parse(text), value, text)
        }
        for text in ["", "nan", "-0.1", "1.1", "1e-20", "1e-9"] {
            XCTAssertNil(PartHollowThickness.parse(text), text)
        }
        for (text, endpoint) in [("0.001", 0), ("0.005", 0), ("0.01", 0), ("0.9999996", 1), ("0.99999999", 1)] {
            XCTAssertEqual(PartHollowThickness.solidEndpointAfterQtSave(text), endpoint, text)
        }
        for text in ["0", "0.011", "0.5", "0.999999", "1", "invalid"] {
            XCTAssertNil(PartHollowThickness.solidEndpointAfterQtSave(text), text)
        }
    }
}
