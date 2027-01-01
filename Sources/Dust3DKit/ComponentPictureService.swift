import Dust3DDocument
import Dust3DEngine
import Foundation

/// Invalid component picture requests, separate from document and generation failures.
public enum ComponentPictureError: LocalizedError, Equatable, Sendable {
    case invalidSide(Int)
    case invalidGeometry

    public var errorDescription: String? {
        switch self {
        case .invalidSide(let side): return "The component picture size \(side) is not supported."
        case .invalidGeometry: return "The engine returned an invalid component preview."
        }
    }
}

/// Produces pictures without exposing native storage to the editor.
public protocol ComponentPictureServing: Sendable {
    /// Draw the requested components from one immutable archive.
    func pictures(data: Data, componentIDs: [String], side: Int) async throws -> [String: ComponentPicture]
}

/// Background component pictures with cooperative native cancellation.
public actor ComponentPictureService: ComponentPictureServing {
    /// The native batch accepts at most this many components for each generation.
    static let maximumBatch = 256
    private static let maximumOutputBytes = 64 * 1024 * 1024

    public init() {}

    /// Draw the requested components, including groups, disabled parts and cut faces.
    /// - Parameters:
    ///   - data: Complete archive bytes.
    ///   - componentIDs: Exact, distinct component identities. More than 256 need another generation.
    ///   - side: Pixel width and height in 16...256.
    /// - Returns: Pictures by component. Components without geometry are absent.
    /// - Throws: `ComponentPictureError`, original `MeshLoadingError` or `CancellationError`.
    /// - Note: An unreadable color image falls back to the component's color.
    /// - Example: `let pictures = try await service.pictures(data: archive, componentIDs: ids, side: 64)`.
    public func pictures(data: Data, componentIDs: [String], side: Int) async throws -> [String: ComponentPicture] {
        guard ComponentPictureRenderer.allowedSides.contains(side) else {
            throw ComponentPictureError.invalidSide(side)
        }
        var result: [String: ComponentPicture] = [:]
        for start in stride(from: 0, to: componentIDs.count, by: Self.maximumBatch) {
            try Task.checkCancellation()
            let ids = Array(componentIDs[start..<min(componentIDs.count, start + Self.maximumBatch)])
            let geometries = try await load(data: data, ids: ids)
            try draw(geometries, data: data, side: side, into: &result)
        }
        try Task.checkCancellation()
        return result
    }

    private func load(data: Data, ids: [String]) async throws -> [String: ComponentPictureGeometry] {
        var error = Dust3DError()
        guard let pointer = dust3d_cancellation_token_create(&error) else { throw MeshLoader.loadingError(error) }
        let token = NativeBakeCancellation(pointer)
        defer { token.close() }
        do {
            return try await withTaskCancellationHandler {
                try Self.loadBatch(data: data, ids: ids, cancellation: pointer)
            } onCancel: {
                token.cancel()
            }
        } catch let error as MeshLoadingError where error.status == DUST3D_STATUS_CANCELLED.rawValue && Task.isCancelled
        {
            throw CancellationError()
        }
    }

    private func draw(
        _ geometries: [String: ComponentPictureGeometry], data: Data, side: Int,
        into result: inout [String: ComponentPicture]
    ) throws {
        let byImage = Dictionary(grouping: geometries) { Self.identity($0.value.colorImageID) }
        let images = byImage.keys.contains { !$0.isEmpty } ? Self.imageReferences(data) : nil
        for (imageID, components) in byImage {
            // Only one decoded image is alive at a time.
            let image = try images.flatMap { try Self.decode(imageID, from: $0) }
            for (id, geometry) in components {
                try Task.checkCancellation()
                result[id] = try ComponentPictureRenderer.render(geometry, image: image, side: side)
            }
        }
    }

    private typealias Images = (document: Dust3DDocument, assets: [String: DocumentColorImageAsset])

    private static func imageReferences(_ data: Data) -> Images? {
        guard let document = try? Dust3DDocument(data: data) else { return nil }
        // One broken image must not take the others away, so each asset stands on its own.
        let usable = document.colorImageAssets().filter(\.canAssign).compactMap { asset in
            asset.imageID.map { (identity($0), asset) }
        }
        return (document, Dictionary(usable, uniquingKeysWith: { first, _ in first }))
    }

    private static func decode(_ imageID: String, from images: Images) throws -> MeshBakeImage? {
        let maximumEncodedBytes = 32 * 1024 * 1024
        guard let asset = images.assets[imageID], asset.encodedByteCount <= maximumEncodedBytes,
            let encoded = images.document.asset(named: asset.assetName)
        else { return nil }
        do {
            return try MeshPNGDecoder.decode(
                encoded, imageID: imageID, maximumEncodedBytes: maximumEncodedBytes,
                maximumDecodedBytes: 64 * 1024 * 1024)
        } catch let error as CancellationError {
            throw error
        } catch {
            return nil
        }
    }

    /// Archives write the same image identity with or without braces.
    private static func identity(_ source: String) -> String {
        source.trimmingCharacters(in: CharacterSet(charactersIn: "{}"))
    }

    private static func loadBatch(data: Data, ids: [String], cancellation: OpaquePointer) throws
        -> [String: ComponentPictureGeometry]
    {
        let keys = ids.map { $0.utf8.map { CChar(bitPattern: $0) } }
        let characters = keys.flatMap { $0 }
        var error = Dust3DError()
        let batch = data.withUnsafeBytes { bytes in
            characters.withUnsafeBufferPointer { storage in
                var offset = 0
                let requests = keys.map { key in
                    defer { offset += key.count }
                    return Dust3DComponentPreviewID(
                        bytes: storage.baseAddress.map { $0 + offset }, length: key.count)
                }
                return requests.withUnsafeBufferPointer {
                    dust3d_component_preview_batch_load(
                        bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count, $0.baseAddress, $0.count,
                        maximumOutputBytes, cancellation, &error)
                }
            }
        }
        guard let batch else { throw MeshLoader.loadingError(error) }
        defer { dust3d_component_preview_batch_destroy(batch) }
        guard dust3d_component_preview_batch_count(batch) == ids.count else {
            throw ComponentPictureError.invalidGeometry
        }
        var result: [String: ComponentPictureGeometry] = [:]
        for (index, id) in ids.enumerated() {
            try Task.checkCancellation()
            // A component without geometry keeps an empty slot.
            guard let preview = dust3d_component_preview_batch_at(batch, index) else { continue }
            result[id] = try copy(preview)
        }
        return result
    }

    private static func copy(_ preview: OpaquePointer) throws -> ComponentPictureGeometry {
        var result = ComponentPictureGeometry()
        result.colorImageID = dust3d_component_preview_color_image_id(preview).map { String(cString: $0) } ?? ""
        let outline = UnsafeBufferPointer(
            start: dust3d_component_preview_cut_face(preview), count: dust3d_component_preview_cut_face_count(preview))
        result.outline = outline.map { SIMD2($0.x, $0.y) }
        let vertices = UnsafeBufferPointer(
            start: dust3d_component_preview_vertices(preview), count: dust3d_component_preview_vertex_count(preview))
        result.positions = vertices.map { SIMD3($0.position.0, $0.position.1, $0.position.2) }
        result.colors = vertices.map { SIMD3($0.color.0, $0.color.1, $0.color.2) }
        let triangles = UnsafeBufferPointer(
            start: dust3d_component_preview_triangles(preview),
            count: dust3d_component_preview_triangle_count(preview))
        result.triangles = try triangles.map { triangle in
            let first = Int(triangle.indices.0)
            let second = Int(triangle.indices.1)
            let third = Int(triangle.indices.2)
            guard max(first, second, third) < vertices.count else { throw ComponentPictureError.invalidGeometry }
            let uvs: [SIMD2<Double>]? =
                triangle.has_uv == 0
                ? nil
                : [
                    SIMD2(triangle.uv.0.0, triangle.uv.0.1), SIMD2(triangle.uv.1.0, triangle.uv.1.1),
                    SIMD2(triangle.uv.2.0, triangle.uv.2.1),
                ]
            return ComponentPictureGeometry.Triangle(first: first, second: second, third: third, uvs: uvs)
        }
        return result
    }
}
