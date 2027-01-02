import Foundation
import Metal
import XCTest

@testable import Dust3DKit
@testable import Dust3DRendering

final class SourceMipRoutingTests: XCTestCase {
    func testMapsOwnedRolesToCanonicalSlotsWithoutInventingMissingChains() throws {
        XCTAssertTrue(SourceBakedMipmaps().materialUploadSlots.isEmpty)
        let chains = try (0..<5).map { value in
            try TextureMipChain(
                levels: [
                    image(side: 2, rgba: [UInt8(value), 0, 0, 255]), image(side: 1, rgba: [UInt8(value), 0, 0, 255]),
                ],
                maximumSamplingLod: 1)
        }
        let maps = SourceBakedMipmaps(
            color: chains[0], normal: chains[1], metallic: chains[2], roughness: chains[3], emissive: chains[4])
        XCTAssertEqual(
            maps.materialUploadSlots,
            Dictionary(uniqueKeysWithValues: chains.enumerated().map { ($0.offset, $0.element) }))
        XCTAssertEqual(
            SourceBakedMipmaps(normal: chains[1], roughness: chains[3]).materialUploadSlots,
            [1: chains[1], 3: chains[3]])
    }

    @MainActor
    func testPublicFilePreviewUsesOwnedSourceMipsAndRetainsMissingChainFailure() async throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("No Metal device is available") }
        let color = image(side: 512, rgba: [255, 0, 0, 255])
        let baked = try BakedMetalFixture.quad(color: color)
        let base = BakedMetalFixture.source(
            baked, policy: .init(alphaMode: .opaque, alphaCutoff: 0.5, isDoubleSided: true))
        let chain = try TextureMipChain(
            levels: [color, image(side: 256, rgba: [0, 255, 0, 255]), image(side: 128, rgba: [0, 0, 255, 255])],
            maximumSamplingLod: 2)
        let ordinary = IndexedMesh(
            vertices: base.geometry.vertices, indices: base.geometry.vertices.indices.map { UInt32($0) }, nodeCount: 0,
            partCount: 0, warning: "")
        for retainsMips in [true, false] {
            let source = SourceBakedMesh(
                geometry: base.geometry, triangles: base.triangles, modelIDs: [], components: [],
                textures: base.textures, mipmaps: SourceBakedMipmaps(color: retainsMips ? chain : nil),
                maximumSamplingLod: 2, nativePayloadBytes: 0, copiedPayloadBytes: 0)
            let document = FilePreviewDocument(mesh: ordinary, materials: .sourceBaked(source), materialError: nil)
            let result = try await FilePreviewRenderer.render(
                document: document, maximumSize: CGSize(width: 128, height: 128), scale: 1)
            let center = (64 * result.image.rowStride) + 64 * 4
            XCTAssertEqual(result.image.pixels[center + 3], 255)
            if retainsMips {
                XCTAssertNil(result.materialError)
                XCTAssertGreaterThan(
                    Int(result.image.pixels[center]), Int(result.image.pixels[center + 2]) + 50,
                    "BGRA preview readback must show the retained blue mip")
            } else {
                XCTAssertEqual(
                    result.materialError as? BakedMetalPreparationError, .invalidTexture("color missing mip chain"))
            }
        }
    }

    @MainActor
    func testPlainModelsUseTheirSmallerLevelsInFilePreviews() async throws {
        guard MTLCreateSystemDefaultDevice() != nil else { throw XCTSkip("No Metal device is available") }
        let color = image(side: 512, rgba: [255, 0, 0, 255])
        let fixture = try BakedMetalFixture.quad(color: color)
        let chain = try TextureMipChain(
            levels: [color, image(side: 256, rgba: [0, 255, 0, 255]), image(side: 128, rgba: [0, 0, 255, 255])],
            maximumSamplingLod: 2)
        let ordinary = IndexedMesh(
            vertices: fixture.geometry.vertices, indices: fixture.geometry.vertices.indices.map { UInt32($0) },
            nodeCount: 0, partCount: 0, warning: "")
        for hasLevels in [true, false] {
            let baked = MeshWithBakedTextures(
                geometry: fixture.geometry, metadata: fixture.metadata, tangents: fixture.tangents,
                textures: fixture.textures, mipmaps: SourceBakedMipmaps(color: hasLevels ? chain : nil),
                maximumSamplingLod: hasLevels ? 2 : 0)
            let document = FilePreviewDocument(mesh: ordinary, materials: .baked(baked), materialError: nil)
            let result = try await FilePreviewRenderer.render(
                document: document, maximumSize: CGSize(width: 128, height: 128), scale: 1)
            XCTAssertNil(result.materialError)
            let center = (64 * result.image.rowStride) + 64 * 4
            let blue = Int(result.image.pixels[center])
            let red = Int(result.image.pixels[center + 2])
            if hasLevels {
                XCTAssertGreaterThan(blue, red + 50, "A small preview must show the blue level")
            } else {
                XCTAssertGreaterThan(red, blue + 50, "Without levels, the red base stays")
            }
        }
    }

    func testRejectsSamplingBeyondThePlainMaps() throws {
        let fixture = try BakedMetalFixture.quad(color: image(side: 2, rgba: [255, 0, 0, 255]))
        for lod in [-1, 2, Double.nan] {
            let baked = MeshWithBakedTextures(
                geometry: fixture.geometry, metadata: fixture.metadata, tangents: fixture.tangents,
                textures: fixture.textures, maximumSamplingLod: lod)
            XCTAssertThrowsError(try TexturedRenderGeometry(bakedMesh: baked)) {
                XCTAssertEqual($0 as? TexturedRenderGeometryError, .invalidSamplingLod)
            }
        }
    }

    private func image(side: Int, rgba: [UInt8]) -> MeshTextureImage {
        BakedMetalFixture.image(Array(repeating: rgba, count: side * side).flatMap { $0 }, width: side, height: side)
    }
}
