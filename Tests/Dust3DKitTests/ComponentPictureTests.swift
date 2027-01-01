import Dust3DDocument
import Dust3DEngine
import Foundation
import XCTest

@testable import Dust3DKit

@MainActor
final class ComponentPictureTests: XCTestCase {
    private let side = 32

    private func fixture(_ name: String) throws -> Data {
        try Data(
            contentsOf: XCTUnwrap(
                Bundle.module.url(forResource: name, withExtension: "ds3", subdirectory: "Fixtures")))
    }

    /// A square that faces the picture's camera, drawn at a chosen distance.
    private func square(distance: Double, color: SIMD3<Double>, uvs: Bool = false) -> ComponentPictureGeometry {
        let right = SIMD3<Double>(0.5.squareRoot(), 0, -0.5.squareRoot())
        let up = SIMD3<Double>(-0.353_553_390_593, 0.866_025_403_784, -0.353_553_390_593)
        let toward = SIMD3<Double>(0.612_372_435_696, 0.5, 0.612_372_435_696)
        func rotated(_ x: Double, _ y: Double) -> SIMD3<Double> { right * x + up * y + toward * distance }
        var result = ComponentPictureGeometry()
        result.positions = [rotated(-1, -1), rotated(1, -1), rotated(1, 1), rotated(-1, 1)]
        result.colors = Array(repeating: color, count: 4)
        let corners = [SIMD2<Double>(0, 0.999), SIMD2(0.999, 0.999), SIMD2(0.999, 0), SIMD2(0, 0)]
        result.triangles = [[0, 1, 2], [0, 2, 3]].map { corner in
            .init(
                first: corner[0], second: corner[1], third: corner[2], uvs: uvs ? corner.map { corners[$0] } : nil)
        }
        return result
    }

    private func pixel(_ picture: ComponentPicture, x: Int, y: Int) -> [UInt8] {
        let start = picture.pixels.startIndex + (y * picture.side + x) * 4
        return Array(picture.pixels[start..<(start + 4)])
    }

    func testNearerFacesCoverFartherFacesInEitherOrder() throws {
        let near = square(distance: 1, color: [1, 0, 0])
        let far = square(distance: 0, color: [0, 0, 1])
        for (first, second) in [(near, far), (far, near)] {
            var both = first
            both.positions += second.positions
            both.colors += second.colors
            both.triangles += second.triangles.map {
                .init(first: $0.first + 4, second: $0.second + 4, third: $0.third + 4, uvs: nil)
            }
            let picture = try XCTUnwrap(ComponentPictureRenderer.render(both, image: nil, side: side))
            let center = pixel(picture, x: side / 2, y: side / 2)
            XCTAssertGreaterThan(center[0], 100)
            XCTAssertEqual(center[2], 0)
            XCTAssertEqual(center[3], 255)
            XCTAssertEqual(pixel(picture, x: 0, y: 0), [0, 0, 0, 0])
        }
    }

    func testColorImageKeepsItsTopRowAtTheTop() throws {
        let pixels = Data([0, 255, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 0, 0, 255, 255])
        let image = MeshBakeImage(imageID: "image", width: 2, height: 2, rowStride: 8, pixels: pixels)
        let geometry = square(distance: 0, color: [1, 0, 0], uvs: true)
        let picture = try XCTUnwrap(ComponentPictureRenderer.render(geometry, image: image, side: side))
        let top = pixel(picture, x: side / 2, y: side / 4)
        let bottom = pixel(picture, x: side / 2, y: side * 3 / 4)
        XCTAssertGreaterThan(top[1], 100)
        XCTAssertEqual(top[0], 0)
        XCTAssertEqual(top[2], 0)
        XCTAssertGreaterThan(bottom[2], 100)
        XCTAssertEqual(bottom[1], 0)
    }

    func testMissingOrFlatGeometryHasNoPicture() throws {
        XCTAssertNil(try ComponentPictureRenderer.render(ComponentPictureGeometry(), image: nil, side: side))
        var point = square(distance: 0, color: [1, 1, 1])
        point.positions = Array(repeating: .zero, count: 4)
        XCTAssertNil(try ComponentPictureRenderer.render(point, image: nil, side: side))
    }

    func testEveryAuthoredComponentGetsItsOwnPicture() async throws {
        let archive = try fixture("Sword")
        let components = try Dust3DDocument(data: archive).components()
        let pictures = try await ComponentPictureService().pictures(
            data: archive, componentIDs: components.map(\.id), side: side)
        XCTAssertEqual(Set(pictures.keys), Set(components.map(\.id)))
        XCTAssertEqual(Set(pictures.values.map(\.pixels)).count, components.count)
        for picture in pictures.values {
            XCTAssertEqual(picture.pixels.count, side * side * 4)
            let alpha = stride(from: 3, to: picture.pixels.count, by: 4).map { picture.pixels[$0] }
            XCTAssertTrue(alpha.contains { $0 > 0 })
            XCTAssertTrue(alpha.contains(0))
            XCTAssertEqual(picture.makeCGImage()?.width, side)
        }
    }

    func testBrokenImageReferenceLeavesOtherImagesAlone() async throws {
        let first = "{cccccccc-cccc-4ccc-8ccc-cccccccccccc}"
        let second = "{dddddddd-dddd-4ddd-8ddd-dddddddddddd}"
        let plain = try Dust3DDocument(data: fixture("RoundedCrossing"))
        let xml = String(decoding: plain.modelXML, as: UTF8.self).replacingOccurrences(
            of: "<component id=\"\(second)\"",
            with: "<component id=\"\(second)\" colorImageId=\"{kkkkkkkk-kkkk-kkkk-kkkk-kkkkkkkkkkkk}\"")
        XCTAssertNotEqual(Data(xml.utf8), plain.modelXML)
        let png = try XCTUnwrap(
            Data(
                base64Encoded:
                    "iVBORw0KGgoAAAANSUhEUgAAAAIAAAABAQMAAADO7O3JAAAABlBMVEX/AAAAAP9sof2OAAAAAnRSTlOAAToXZeUAAAAKSURBVHicY3AAAABCAEEpN/TvAAAAAElFTkSuQmCC"
            ))
        let textured = try Dust3DDocument(snapshotXML: Data(xml.utf8)).applying(
            .importComponentColorImage(id: first, imageID: "{iiiiiiii-iiii-iiii-iiii-iiiiiiiiiiii}", png: png))
        let service = ComponentPictureService()
        let before = try await service.pictures(data: plain.encoded(), componentIDs: [first, second], side: side)
        let after = try await service.pictures(data: textured.encoded(), componentIDs: [first, second], side: side)
        XCTAssertNotNil(after[first])
        XCTAssertNotEqual(after[first], before[first])
        XCTAssertEqual(after[second], before[second])
    }

    func testInvalidRequestsKeepTheirCause() async throws {
        let archive = try fixture("Capsule")
        let service = ComponentPictureService()
        for invalid in [0, 15, 257] {
            do {
                _ = try await service.pictures(data: archive, componentIDs: [], side: invalid)
                XCTFail("An unsupported size must reject")
            } catch let error as ComponentPictureError { XCTAssertEqual(error, .invalidSide(invalid)) }
        }
        do {
            _ = try await service.pictures(
                data: archive, componentIDs: ["{00000000-0000-4000-8000-0000000000ff}"], side: side)
            XCTFail("An unknown component must reject")
        } catch let error as MeshLoadingError { XCTAssertFalse(error.message.isEmpty) }
    }

    func testCancelledRequestDoesNotPublish() async throws {
        let archive = try fixture("Capsule")
        let ids = try Dust3DDocument(data: archive).components().map(\.id)
        let task = Task { @MainActor in
            try await ComponentPictureService().pictures(data: archive, componentIDs: ids, side: 32)
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Cancelled pictures must not publish")
        } catch is CancellationError {}
    }
}
