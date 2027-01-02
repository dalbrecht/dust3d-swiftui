import Dust3DEngine
import Foundation
import XCTest

@testable import Dust3DKit

private final class RecordedGLBEncoding: GLBExportOperation, @unchecked Sendable {
    private let lock = NSLock()
    private let result: Result<DocumentExportArtifact, MeshLoadingError>
    private let cancels: Bool
    private var calls: [(Data, Int, Bool)] = []

    init(_ result: Result<DocumentExportArtifact, MeshLoadingError>, cancels: Bool = false) {
        self.result = result
        self.cancels = cancels
    }

    func encode(archive: Data, maximumOutputPayloadBytes: Int, cancellation: OpaquePointer) throws
        -> DocumentExportArtifact
    {
        lock.withLock { calls.append((archive, maximumOutputPayloadBytes, Thread.isMainThread)) }
        if cancels { withUnsafeCurrentTask { $0?.cancel() } }
        return try result.get()
    }

    var recorded: [(Data, Int, Bool)] { lock.withLock { calls } }
}

private enum GLBGateError: Error { case timedOut, missingCancellation }

private struct GatedGLBEncoding: GLBExportOperation {
    let started: AsyncStream<Void>.Continuation
    let proceed: DispatchSemaphore

    func encode(archive: Data, maximumOutputPayloadBytes: Int, cancellation: OpaquePointer) throws
        -> DocumentExportArtifact
    {
        started.yield(())
        started.finish()
        guard proceed.wait(timeout: .now() + 5) == .success else { throw GLBGateError.timedOut }
        guard dust3d_cancellation_token_is_cancelled(cancellation) == 1 else { throw GLBGateError.missingCancellation }
        return .init(bytes: Data([1]), warning: "")
    }
}

@MainActor
final class NativeGLBExportEncoderTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        try Data(
            contentsOf: XCTUnwrap(
                Bundle.module.url(forResource: name, withExtension: "ds3", subdirectory: "Fixtures")))
    }

    func testInvalidRequestsRejectBeforeNativeWork() async throws {
        let operation = RecordedGLBEncoding(.success(.init(bytes: Data([1]), warning: "")))
        for invalid in [0, -1, 256 * 1024 * 1024 + 1, Int.max] {
            XCTAssertThrowsError(try NativeGLBExportEncoder(maximumOutputPayloadBytes: invalid, operation: operation)) {
                XCTAssertEqual($0 as? NativeGLBExportError, .invalidOutputBudget(invalid))
            }
        }
        let encoder = try NativeGLBExportEncoder(maximumOutputPayloadBytes: 1024, operation: operation)
        do {
            _ = try await encoder.encode(archive: Data([1]), format: .obj)
            XCTFail("A different format must not be substituted")
        } catch let error as NativeGLBExportError { XCTAssertEqual(error, .unsupportedFormat(.obj)) }
        for count in [0, NativeGLBExportEncoder.maximumArchiveBytes + 1] {
            do {
                _ = try await encoder.encode(archive: Data(count: count), format: .glb)
                XCTFail("An empty or oversized archive must reject")
            } catch let error as NativeGLBExportError { XCTAssertEqual(error, .invalidArchiveByteCount(count)) }
        }
        XCTAssertTrue(operation.recorded.isEmpty)
    }

    func testOwnedBytesBudgetAndWarningRemainOffMainThread() async throws {
        let expected = DocumentExportArtifact(bytes: Data([1, 2]), warning: "original GLB warning")
        let operation = RecordedGLBEncoding(.success(expected))
        let encoder = try NativeGLBExportEncoder(maximumOutputPayloadBytes: 1024, operation: operation)
        let result = try await encoder.encode(archive: Data([7, 8]), format: .glb)
        XCTAssertEqual(result, expected)
        XCTAssertEqual(operation.recorded.count, 1)
        let call = try XCTUnwrap(operation.recorded.first)
        XCTAssertEqual(call.0, Data([7, 8]))
        XCTAssertEqual(call.1, 1024)
        XCTAssertFalse(call.2)
    }

    func testInvalidOutputCannotPublish() async throws {
        for bytes in [Data(), Data([1]), Data([1, 2, 3])] {
            let encoder = try NativeGLBExportEncoder(
                maximumOutputPayloadBytes: 2,
                operation: RecordedGLBEncoding(.success(.init(bytes: bytes, warning: "keep"))))
            do {
                _ = try await encoder.encode(archive: Data([1]), format: .glb)
                XCTFail("Output beyond the limit must not publish")
            } catch let error as NativeGLBExportError { XCTAssertEqual(error, .invalidNativeOutput) }
        }
    }

    func testRequestedCancellationConvertsAndOtherFailuresSurvive() async throws {
        let cancelledStatus = DUST3D_STATUS_CANCELLED.rawValue
        for (status, cancels) in [(cancelledStatus, true), (cancelledStatus, false), (UInt32(3), true)] {
            let original = MeshLoadingError(status: status, message: "original native diagnosis")
            let operation = RecordedGLBEncoding(.failure(original), cancels: cancels)
            let encoder = try NativeGLBExportEncoder(maximumOutputPayloadBytes: 1024, operation: operation)
            let task = Task { try await encoder.encode(archive: Data([1]), format: .glb) }
            do {
                _ = try await task.value
                XCTFail("Expected the native operation to stop")
            } catch is CancellationError {
                XCTAssertEqual(status, cancelledStatus)
                XCTAssertTrue(cancels)
            } catch let error as MeshLoadingError {
                XCTAssertFalse(status == cancelledStatus && cancels)
                XCTAssertEqual(error.status, original.status)
                XCTAssertEqual(error.message, original.message)
            }
        }
    }

    func testActiveCancellationReachesNativeTokenAndCannotPublish() async throws {
        let (started, continuation) = AsyncStream<Void>.makeStream()
        let proceed = DispatchSemaphore(value: 0)
        let encoder = try NativeGLBExportEncoder(
            maximumOutputPayloadBytes: 1024, operation: GatedGLBEncoding(started: continuation, proceed: proceed))
        let task = Task { try await encoder.encode(archive: Data([1]), format: .glb) }
        var iterator = started.makeAsyncIterator()
        let entered: Void? = await iterator.next()
        XCTAssertNotNil(entered)
        task.cancel()
        proceed.signal()
        do {
            _ = try await task.value
            XCTFail("Cancelled output must not be published")
        } catch is CancellationError {}
    }

    func testCapsuleExportsCompleteGLBTriangles() async throws {
        let archive = try fixture("Capsule")
        let output = try await NativeGeometryExportEncoder().encode(archive: archive, format: .glb)
        XCTAssertTrue(output.warning.isEmpty)
        let bytes = [UInt8](output.bytes)
        func word(_ offset: Int) -> Int { (0..<4).reduce(0) { $0 | Int(bytes[offset + $1]) << (8 * $1) } }
        XCTAssertEqual(Array(bytes.prefix(4)), Array("glTF".utf8))
        XCTAssertEqual(word(4), 2)
        XCTAssertEqual(word(8), bytes.count)
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(bytes[20..<(20 + word(12))])) as? [String: Any])
        let meshes = try XCTUnwrap(json["meshes"] as? [[String: Any]])
        let primitive = try XCTUnwrap((meshes.first?["primitives"] as? [[String: Any]])?.first)
        let position = try XCTUnwrap((primitive["attributes"] as? [String: Any])?["POSITION"] as? Int)
        let accessors = try XCTUnwrap(json["accessors"] as? [[String: Any]])
        let corners = try XCTUnwrap(accessors[position]["count"] as? Int)
        let mesh = try MeshLoader.load(data: archive)
        XCTAssertEqual(corners, mesh.vertices.count)
        XCTAssertGreaterThan(corners, 0)
    }

    func testMaterialChannelsExportAsEmbeddedTextures() async throws {
        let output = try await NativeGLBExportEncoder().encode(archive: fixture("Sword"), format: .glb)
        XCTAssertTrue(output.warning.isEmpty, output.warning)
        let bytes = [UInt8](output.bytes)
        let length = (0..<4).reduce(0) { $0 | Int(bytes[12 + $1]) << (8 * $1) }
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(bytes[20..<(20 + length)])) as? [String: Any])
        let material = try XCTUnwrap((json["materials"] as? [[String: Any]])?.first)
        let surface = try XCTUnwrap(material["pbrMetallicRoughness"] as? [String: Any])
        XCTAssertNotNil(surface["baseColorTexture"])
        XCTAssertNotNil(surface["metallicRoughnessTexture"])
        let images = try XCTUnwrap(json["images"] as? [[String: Any]])
        XCTAssertGreaterThanOrEqual(images.count, 2)
        XCTAssertTrue(images.allSatisfy { $0["mimeType"] as? String == "image/png" })
    }

    func testImportedModelExportsWithItsSurface() async throws {
        let archive = try fixture("ImportedSurface")
        let output = try await NativeGeometryExportEncoder().encode(archive: archive, format: .glb)
        XCTAssertFalse(output.warning.contains("not yet"), output.warning)
        let bytes = [UInt8](output.bytes)
        let length = (0..<4).reduce(0) { $0 | Int(bytes[12 + $1]) << (8 * $1) }
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(bytes[20..<(20 + length)])) as? [String: Any])
        let material = try XCTUnwrap((json["materials"] as? [[String: Any]])?.first)
        XCTAssertEqual(material["alphaMode"] as? String, "MASK")
        XCTAssertEqual(material["doubleSided"] as? Bool, true)
        let surface = try XCTUnwrap(material["pbrMetallicRoughness"] as? [String: Any])
        XCTAssertNotNil(surface["baseColorTexture"])
    }

    func testImportedModelExportsAsTexturedFBX() async throws {
        let archive = try fixture("ImportedSurface")
        let output = try await NativeGeometryExportEncoder().encode(archive: archive, format: .fbxTextured)
        XCTAssertFalse(output.warning.contains("not yet"), output.warning)
        XCTAssertTrue(output.bytes.starts(with: Data("Kaydara FBX Binary".utf8)))
        XCTAssertNotNil(output.bytes.range(of: Data([0x89, 0x50, 0x4E, 0x47])), "The color map must be embedded")
    }
}
