import Dust3DEngine
import Foundation

extension MeshLoader {
    /// Bake imported and procedural surfaces into independently owned output.
    /// This synchronous CPU entry point belongs on a background actor/task.
    /// - Parameters:
    ///   - data: Complete `.ds3` bytes, at most 256 MiB.
    ///   - modelImages: Source-matched imported-model decoded images, without factors applied.
    ///   - images: Decoded procedural component images, keyed by engine identity.
    ///   - options: Dimensions and independent retained-data quotas.
    /// - Returns: Copied geometry, material policy, packed UVs and textures with a sampling LOD clamp.
    /// - Throws: SourceMeshBakeError, MeshLoadingError preserving native cause, or CancellationError.
    /// - Example: `let result = try MeshLoader.loadSourceBaked(data: archive, modelImages: decoded)`.
    public static func loadSourceBaked(
        data: Data, modelImages: [SourceMeshBakeImage] = [], images: [MeshBakeImage] = [],
        options: SourceMeshBakeOptions = SourceMeshBakeOptions()
    ) throws -> SourceBakedMesh {
        try loadSourceBaked(data: data, modelImages: modelImages, images: images, options: options, cancellation: nil)
    }

    static func loadSourceBaked(
        data: Data, modelImages: [SourceMeshBakeImage], images: [MeshBakeImage],
        options: SourceMeshBakeOptions, cancellation: OpaquePointer?
    ) throws -> SourceBakedMesh {
        try Task.checkCancellation()
        try SourceMeshBakeInput.validate(dataCount: data.count, options: options)
        var error = Dust3DError()
        let owner = try SourceMeshBakeInput.withOptions(
            modelImages: modelImages, images: images, options: options, cancellation: cancellation
        ) { native in
            data.withUnsafeBytes {
                let bytes = $0.bindMemory(to: UInt8.self).baseAddress
                if options.maximumMipLevels == 0 {
                    return dust3d_source_baked_mesh_load(bytes, $0.count, &native, &error)
                }
                var mip = Dust3DSourceBakeMipOptions()
                mip.struct_size = MemoryLayout<Dust3DSourceBakeMipOptions>.size
                mip.source = native
                mip.maximum_levels = options.maximumMipLevels
                return dust3d_source_baked_mesh_load_with_mips(bytes, $0.count, &mip, &error)
            }
        }
        guard let owner else { throw loadingError(error) }
        defer { dust3d_source_baked_mesh_destroy(owner) }
        try Task.checkCancellation()
        return try SourceBakedCopy.copy(owner, options: options)
    }
}
