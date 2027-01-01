import CoreGraphics
import Dust3DDocument
import Dust3DKit
import Foundation
import SwiftUI
import XCTest

@testable import Dust3DEditor

private actor RecordedPictures: ComponentPictureServing {
    private(set) var requests: [[String]] = []
    private var fails = false

    func fail() { fails = true }

    func pictures(data: Data, componentIDs: [String], side: Int) async throws -> [String: ComponentPicture] {
        requests.append(componentIDs)
        if fails { throw ComponentPictureError.invalidGeometry }
        return try await ComponentPictureService().pictures(data: data, componentIDs: componentIDs, side: side)
    }
}

final class ComponentPicturesTests: XCTestCase {
    @MainActor private func settle(_ store: EditorStore) async throws {
        for _ in 0..<1000 {
            if !store.isWorking && !store.isGenerating { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Editing did not settle")
    }

    @MainActor func testPicturesFollowGeometryAndStayOutOfTheDocument() async throws {
        let source = try StitchingFixture.document(loop: false)
        let service = RecordedPictures()
        let pictures = ComponentPictures(service: service, delay: .zero)
        let store = EditorStore(componentPictures: pictures)
        defer { store.stop() }
        await store.load(data: source.encoded())
        try await settle(store)
        await pictures.refresh(store.snapshot, isPreviewBusy: true)
        var requests = await service.requests
        XCTAssertTrue(requests.isEmpty)

        await pictures.refresh(store.snapshot, isPreviewBusy: false)
        let ids = try source.components().map(\.id)
        XCTAssertNotNil(pictures.images[StitchingFixture.groupID])
        XCTAssertTrue(Set(pictures.images.keys).isSubset(of: ids))
        XCTAssertEqual(store.snapshot?.document.encoded(), source.encoded())
        XCTAssertFalse(store.snapshot?.canUndo == true)

        // Selection leaves the geometry alone, so nothing is drawn again.
        store.selectComponents(Set(ids.suffix(1)))
        try await settle(store)
        await pictures.refresh(store.snapshot, isPreviewBusy: false)
        requests = await service.requests
        XCTAssertEqual(requests, [ids])

        await service.fail()
        store.selectComponents(Set(try source.components().filter { $0.partID != nil }.map(\.id)))
        try await settle(store)
        store.componentPartRoleAction(.model)()
        try await settle(store)
        await pictures.refresh(store.snapshot, isPreviewBusy: false)
        XCTAssertTrue(pictures.images.isEmpty)
    }

    @MainActor func testAnotherDocumentDropsOldPictures() async throws {
        let pictures = ComponentPictures(service: RecordedPictures(), delay: .zero)
        let store = EditorStore(componentPictures: pictures)
        defer { store.stop() }
        await store.load(data: try StitchingFixture.document(loop: false).encoded())
        try await settle(store)
        await pictures.refresh(store.snapshot, isPreviewBusy: false)
        XCTAssertFalse(pictures.images.isEmpty)
        await pictures.refresh(nil, isPreviewBusy: false)
        XCTAssertTrue(pictures.images.isEmpty)
    }

    @MainActor func testIconRendersPictureAndSymbol() async throws {
        let source = try StitchingFixture.document(loop: false)
        let ids = try source.components().map(\.id)
        let drawn = try await ComponentPictureService().pictures(
            data: source.encoded(), componentIDs: ids, side: ComponentPictures.pixelSide)
        let image = try XCTUnwrap(drawn.values.first?.makeCGImage())
        for scheme in [ColorScheme.light, .dark] {
            let picture = try InspectorRenderer.png(
                ComponentPictureIcon(image: image, symbolName: "folder", isGroup: true), width: 100, scheme: scheme)
            let symbol = try InspectorRenderer.png(
                ComponentPictureIcon(image: nil, symbolName: "folder"), width: 100, scheme: scheme)
            XCTAssertNotEqual(picture, symbol)
        }
    }
}
