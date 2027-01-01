import Dust3DDocument
import Dust3DEngine
import Foundation

/// GLB admission failures; original native errors remain `MeshLoadingError`.
public enum NativeGLBExportError: LocalizedError, Equatable {
    case invalidOutputBudget(Int)
    case invalidArchiveByteCount(Int)
    case unsupportedFormat(DocumentExportFormat)
    case invalidNativeOutput

    public var errorDescription: String? {
        switch self {
        case .invalidOutputBudget: "The GLB output limit must be positive and at most 256 MiB."
        case .invalidArchiveByteCount: "GLB export needs a nonempty Dust3D archive no larger than 64 MiB."
        case .unsupportedFormat: "This encoder supports GLB format only."
        case .invalidNativeOutput: "The engine returned an invalid or out-of-bounds GLB output."
        }
    }
}

/// Serial off-main GLB 2.0 export of unrigged models with their baked textures, including imported models.
/// The core rejects rigs instead of dropping them.
public actor NativeGLBExportEncoder: DocumentExportEncoding {
    /// The core's source archive limit for GLB export.
    static let maximumArchiveBytes = 64 * 1024 * 1024
    private let maximumOutputPayloadBytes: Int
    private let operation: any GLBExportOperation

    /// Create an encoder with a 64 MiB output limit. Construction does no native work.
    /// - Example: `DocumentExportFileService(encoder: NativeGLBExportEncoder())`.
    public init() {
        maximumOutputPayloadBytes = 64 * 1024 * 1024
        operation = NativeGLBExportOperation()
    }

    /// Create an encoder with an explicit output limit.
    /// - Parameter maximumOutputPayloadBytes: Positive byte limit for copied bytes and warning, at most 256 MiB.
    ///   Generation workspace is separate.
    /// - Throws: `NativeGLBExportError.invalidOutputBudget` before any native work.
    /// - Example: `try NativeGLBExportEncoder(maximumOutputPayloadBytes: 128 << 20)`.
    public init(maximumOutputPayloadBytes: Int) throws {
        try self.init(maximumOutputPayloadBytes: maximumOutputPayloadBytes, operation: NativeGLBExportOperation())
    }

    init(maximumOutputPayloadBytes: Int, operation: any GLBExportOperation) throws {
        guard (1...(256 * 1024 * 1024)).contains(maximumOutputPayloadBytes) else {
            throw NativeGLBExportError.invalidOutputBudget(maximumOutputPayloadBytes)
        }
        self.maximumOutputPayloadBytes = maximumOutputPayloadBytes
        self.operation = operation
    }

    /// Encode the captured archive and copy the result before releasing its native owner.
    /// - Parameters: archive is the exact complete source, up to 64 MiB; format must be `.glb`.
    /// - Returns: Owned GLB bytes and the original warning.
    /// - Throws: Admission or original native errors, or Swift cancellation. Cancelling the task asks the core to stop.
    /// - Example: `try await encoder.encode(archive: document.encoded(), format: .glb)`.
    public func encode(archive: Data, format: DocumentExportFormat) async throws -> DocumentExportArtifact {
        try Task.checkCancellation()
        guard format == .glb else { throw NativeGLBExportError.unsupportedFormat(format) }
        guard (1...Self.maximumArchiveBytes).contains(archive.count) else {
            throw NativeGLBExportError.invalidArchiveByteCount(archive.count)
        }
        let output = try await encodeCancellable(archive: archive)
        try Task.checkCancellation()
        try Self.validateCopiedOutput(
            bytes: output.bytes.count, warningBytes: output.warning.utf8.count, maximum: maximumOutputPayloadBytes)
        return output
    }

    private func encodeCancellable(archive: Data) async throws -> DocumentExportArtifact {
        var error = Dust3DError()
        guard let pointer = dust3d_cancellation_token_create(&error) else { throw MeshLoader.loadingError(error) }
        let token = NativeBakeCancellation(pointer)
        defer { token.close() }
        do {
            return try await withTaskCancellationHandler {
                try operation.encode(
                    archive: archive, maximumOutputPayloadBytes: maximumOutputPayloadBytes, cancellation: pointer)
            } onCancel: {
                token.cancel()
            }
        } catch let error as MeshLoadingError where error.status == DUST3D_STATUS_CANCELLED.rawValue && Task.isCancelled
        {
            throw CancellationError()
        }
    }

    static func validateCopiedOutput(bytes: Int, warningBytes: Int, maximum: Int) throws {
        guard bytes > 0, bytes <= maximum, (0...4096).contains(warningBytes), warningBytes <= maximum - bytes else {
            throw NativeGLBExportError.invalidNativeOutput
        }
    }
}

protocol GLBExportOperation: Sendable {
    func encode(archive: Data, maximumOutputPayloadBytes: Int, cancellation: OpaquePointer) throws
        -> DocumentExportArtifact
}

/// Borrowed views and destruction stay on this synchronous call stack.
struct NativeGLBExportOperation: GLBExportOperation {
    func encode(archive: Data, maximumOutputPayloadBytes: Int, cancellation: OpaquePointer) throws
        -> DocumentExportArtifact
    {
        var error = Dust3DError()
        let owner =
            try Dust3DDocument(data: archive).hasEmbeddedModelAssets
            ? Self.loadWithModels(archive, maximumOutputPayloadBytes, cancellation, &error)
            : Self.loadProcedural(archive, maximumOutputPayloadBytes, cancellation, &error)
        guard let owner else { throw MeshLoader.loadingError(error) }
        defer { dust3d_glb_export_destroy(owner) }
        let count = dust3d_glb_export_byte_count(owner)
        let payload = dust3d_glb_export_payload_bytes(owner)
        guard count > 0, count <= payload, payload <= maximumOutputPayloadBytes,
            let bytes = dust3d_glb_export_bytes(owner), let warning = dust3d_glb_export_warning(owner)
        else { throw NativeGLBExportError.invalidNativeOutput }
        try NativeGLBExportEncoder.validateCopiedOutput(
            bytes: count, warningBytes: strnlen(warning, 4097), maximum: maximumOutputPayloadBytes)
        guard let message = String(validatingCString: warning) else { throw NativeGLBExportError.invalidNativeOutput }
        return DocumentExportArtifact(bytes: Data(bytes: bytes, count: count), warning: message)
    }

    /// Imported models need their decoded images and a bake that follows the model's own UVs.
    private static func loadWithModels(
        _ archive: Data, _ maximumOutputPayloadBytes: Int, _ cancellation: OpaquePointer, _ error: inout Dust3DError
    ) throws -> OpaquePointer? {
        try SourceMeshBakeInput.withExportOptions(
            archive: archive, maximumOutputPayloadBytes: maximumOutputPayloadBytes, cancellation: cancellation
        ) { options in
            archive.withUnsafeBytes { bytes in
                dust3d_glb_export_load_source_textured(
                    bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count, &options, &error)
            }
        }
    }

    private static func loadProcedural(
        _ archive: Data, _ maximumOutputPayloadBytes: Int, _ cancellation: OpaquePointer, _ error: inout Dust3DError
    ) throws -> OpaquePointer? {
        try MeshBakedInput.withArchiveOptions(
            archive: archive, options: MeshBakeOptions(), cancellation: cancellation
        ) { bake in
            var options = Dust3DTexturedGlbExportOptions()
            options.struct_size = MemoryLayout<Dust3DTexturedGlbExportOptions>.size
            options.maximum_output_payload_bytes = maximumOutputPayloadBytes
            options.cancellation = cancellation
            options.bake = bake
            return archive.withUnsafeBytes { bytes in
                dust3d_glb_export_load_textured(
                    bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count, &options, &error)
            }
        }
    }
}
