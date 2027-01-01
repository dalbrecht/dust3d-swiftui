import Dust3DEngine
import Foundation

package enum SourceMeshBakeInput {
    static func validate(dataCount: Int, options: SourceMeshBakeOptions) throws {
        let maximum = 256 * 1024 * 1024
        guard dataCount >= 0,
            [
                options.maximumSamplerPayloadBytes, options.maximumAtlasPayloadBytes,
                options.maximumNativePayloadBytes,
            ].allSatisfy({ (0...maximum).contains($0) }),
            (1...maximum).contains(options.maximumCopiedPayloadBytes),
            (1...maximum).contains(options.maximumInputImageBytes),
            (0...100_000).contains(options.maximumChartCount),
            (0...1_000_000_000).contains(options.maximumRasterSamples),
            (0...14).contains(options.maximumMipLevels)
        else { throw SourceMeshBakeError.invalidLimits }
        try MeshBakedInput.validate(dataCount: dataCount, options: options.bake)
    }

    static func validateImages(_ models: [SourceMeshBakeImage], legacy: [MeshBakeImage], maximumBytes: Int) throws {
        guard models.count <= 10000, legacy.count <= 10000 else { throw SourceMeshBakeError.invalidInputImage }
        var remaining = maximumBytes
        // Bound actual caller storage, including padding, before any NSData bridging.
        for count in models.map({ $0.pixels.count }) + legacy.map({ $0.pixels.count }) {
            guard count <= remaining else { throw SourceMeshBakeError.inputLimitExceeded }
            remaining -= count
        }
        var keys: Set<[UInt8]> = []
        for image in models {
            try Task.checkCancellation()
            guard (1...128).contains(image.modelID.utf8.count) else { throw SourceMeshBakeError.invalidInputImage }
            let key = Array(image.modelID.utf8)
            guard (1...128).contains(key.count), !key.contains(0), keys.insert(key).inserted,
                (1...8192).contains(image.width), (1...8192).contains(image.height)
            else { throw SourceMeshBakeError.invalidInputImage }
            let rowBytes = image.width * 4
            guard image.rowStride >= rowBytes, image.pixels.count >= rowBytes,
                image.height == 1 || image.rowStride <= (image.pixels.count - rowBytes) / (image.height - 1)
            else { throw SourceMeshBakeError.invalidInputImage }
        }
    }

    /// Lend native options with pinned image views for one synchronous native call.
    static func withOptions<Result>(
        modelImages: [SourceMeshBakeImage], images: [MeshBakeImage], options: SourceMeshBakeOptions,
        cancellation: OpaquePointer?, _ body: (inout Dust3DSourceBakeOptions) throws -> Result
    ) throws -> Result {
        try validateImages(modelImages, legacy: images, maximumBytes: options.maximumInputImageBytes)
        var legacy = try MeshBakedInput.descriptors(images)
        // Immutable NSData pins all pixel/identity pointers until the synchronous C call ends.
        let legacyPixels = images.map { $0.pixels as NSData }
        let modelPixels = modelImages.map { $0.pixels as NSData }
        let identities = modelImages.map { Data($0.modelID.utf8) as NSData }
        for index in legacy.indices {
            legacy[index].pixels = legacyPixels[index].bytes.assumingMemoryBound(to: UInt8.self)
        }
        let models = modelImages.enumerated().map { index, image in
            var value = Dust3DModelBakeImage()
            value.model_id = identities[index].bytes.assumingMemoryBound(to: CChar.self)
            value.model_id_length = identities[index].length
            value.image.width = image.width
            value.image.height = image.height
            value.image.row_stride = image.rowStride
            value.image.byte_count = image.pixels.count
            value.image.pixels = modelPixels[index].bytes.assumingMemoryBound(to: UInt8.self)
            return value
        }
        return try withExtendedLifetime((legacyPixels, modelPixels, identities)) {
            try legacy.withUnsafeBufferPointer { legacyViews in
                try models.withUnsafeBufferPointer { modelViews in
                    var native = Self.native(options, cancellation: cancellation)
                    native.legacy.images = legacyViews.baseAddress
                    native.legacy.image_count = legacyViews.count
                    native.model_images = modelViews.baseAddress
                    native.model_image_count = modelViews.count
                    return try body(&native)
                }
            }
        }
    }

    /// Decode an archive's model and component images and lend bake options for one native file export.
    package static func withArchiveOptions<Result>(
        archive: Data, cancellation: OpaquePointer, _ body: (inout Dust3DSourceBakeOptions) throws -> Result
    ) throws -> Result {
        // A file saved by Qt holds each model texture twice, so allow more input than the preview does.
        let maximum = 256 * 1024 * 1024
        let options = SourceMeshBakeOptions(maximumSamplerPayloadBytes: maximum, maximumInputImageBytes: maximum)
        let prepared = try ArchiveSourceImagePreparation.load(
            data: archive, options: options,
            limits: ArchiveSourceTextureLimits(
                materials: ImportedMaterialOptions(
                    maximumNativePayloadBytes: maximum, maximumCopiedPayloadBytes: maximum),
                textures: ArchiveTextureLimits()))
        try Task.checkCancellation()
        return try withOptions(
            modelImages: prepared.models, images: prepared.legacy, options: options, cancellation: cancellation, body)
    }

    /// Lend textured export options for an unrigged archive with imported models.
    static func withExportOptions<Result>(
        archive: Data, maximumOutputPayloadBytes: Int, cancellation: OpaquePointer,
        _ body: (inout Dust3DSourceTexturedExportOptions) throws -> Result
    ) throws -> Result {
        try withArchiveOptions(archive: archive, cancellation: cancellation) { bake in
            var native = Dust3DSourceTexturedExportOptions()
            native.struct_size = MemoryLayout<Dust3DSourceTexturedExportOptions>.size
            native.maximum_output_payload_bytes = maximumOutputPayloadBytes
            native.cancellation = cancellation
            native.bake = bake
            return try body(&native)
        }
    }

    static func native(_ options: SourceMeshBakeOptions, cancellation: OpaquePointer?) -> Dust3DSourceBakeOptions {
        var value = Dust3DSourceBakeOptions()
        value.struct_size = MemoryLayout<Dust3DSourceBakeOptions>.size
        value.legacy.struct_size = MemoryLayout<Dust3DBakeOptions>.size
        value.legacy.color_size = options.bake.colorSize
        value.legacy.normal_size = options.bake.normalSize
        value.legacy.material_size = options.bake.materialSize
        value.legacy.atlas_texture_size = options.bake.atlasTextureSize
        value.legacy.maximum_uv_payload_bytes = options.bake.maximumMetadataPayloadBytes
        value.legacy.maximum_bake_payload_bytes = options.bake.maximumBakePayloadBytes
        value.legacy.maximum_spatial_grid_entries = options.bake.maximumSpatialGridEntries
        value.legacy.cancellation = cancellation
        value.maximum_sampler_payload_bytes = options.maximumSamplerPayloadBytes
        value.maximum_atlas_payload_bytes = options.maximumAtlasPayloadBytes
        value.maximum_output_payload_bytes = options.maximumNativePayloadBytes
        value.maximum_chart_count = options.maximumChartCount
        value.maximum_raster_samples = options.maximumRasterSamples
        return value
    }
}
