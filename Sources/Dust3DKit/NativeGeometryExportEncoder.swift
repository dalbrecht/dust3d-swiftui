import Foundation

/// Format routing over canonical owned encoders; no C++ adapter or engine owner is duplicated.
public struct NativeGeometryExportEncoder: DocumentExportEncoding {
    private let obj: any DocumentExportEncoding
    private let fbx: any DocumentExportEncoding
    private let glb: any DocumentExportEncoding

    /// Construct every format service without invoking native code.
    /// - Example: `DocumentExportFileService(encoder: NativeGeometryExportEncoder())`.
    public init() {
        obj = NativeOBJExportEncoder()
        fbx = NativeFBXExportEncoder()
        glb = NativeGLBExportEncoder()
    }

    init(obj: any DocumentExportEncoding, fbx: any DocumentExportEncoding, glb: any DocumentExportEncoding) {
        self.obj = obj
        self.fbx = fbx
        self.glb = glb
    }

    /// Route the exact captured archive to the requested original procedural format.
    /// - Parameters: archive is immutable source bytes; format selects OBJ, FBX or static GLB output.
    /// - Returns: Owned format bytes with the original warning.
    /// - Throws: Original selected encoder error or cancellation; never falls back to another format.
    /// - Example: `try await encoder.encode(archive: document.encoded(), format: .fbx)`.
    public func encode(archive: Data, format: DocumentExportFormat) async throws -> DocumentExportArtifact {
        switch format {
        case .obj: try await obj.encode(archive: archive, format: format)
        case .fbx, .fbxTextured: try await fbx.encode(archive: archive, format: format)
        case .glb: try await glb.encode(archive: archive, format: format)
        }
    }
}
