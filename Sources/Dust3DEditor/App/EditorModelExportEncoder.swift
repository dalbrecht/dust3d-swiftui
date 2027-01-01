import Dust3DDocument
import Dust3DKit
import Foundation

/// Reasons a rigged document cannot be written, before any native work.
enum EditorModelExportError: LocalizedError, Equatable {
    case unknownRig(String)
    case tooManyAnimations(Int)

    var errorDescription: String? {
        switch self {
        case .unknownRig(let name): "Export does not know the rig type “\(name.prefix(64))”."
        case .tooManyAnimations(let count): "Export supports up to 128 animations. This model has \(count)."
        }
    }
}

/// Export routing for menus and the command line.
/// A rigged document exports as GLB or textured FBX with its rig and clips, as in Qt.
/// Everything else uses the shared encoders.
struct EditorModelExportEncoder: DocumentExportEncoding {
    private let geometry: any DocumentExportEncoding

    init(geometry: any DocumentExportEncoding = NativeGeometryExportEncoder()) { self.geometry = geometry }

    func encode(archive: Data, format: DocumentExportFormat) async throws -> DocumentExportArtifact {
        #if MOTE3D_EXPERIMENTAL_FISH_IDLE && MOTE3D_EXPERIMENTAL_GENERATED_RIG
            switch format {
            case .glb:
                if let artifact = try await rigged(archive: archive, format: .glb) { return artifact }
            case .fbxTextured:
                if let artifact = try await rigged(archive: archive, format: .fbx) { return artifact }
            case .obj, .fbx: break
            }
        #endif
        return try await geometry.encode(archive: archive, format: format)
    }

    #if MOTE3D_EXPERIMENTAL_FISH_IDLE && MOTE3D_EXPERIMENTAL_GENERATED_RIG
        private static let limits = FishIdleCopyLimits(
            nativeBytes: 256 * 1024 * 1024, swiftBytes: 128 * 1024 * 1024, combinedBytes: 256 * 1024 * 1024)

        /// Returns nil for a document without a rig.
        private func rigged(archive: Data, format: AnimatedModelFormat) async throws -> DocumentExportArtifact? {
            let document = try Dust3DDocument(data: archive)
            let settings = try document.rigSettings()
            guard let rigType = settings.sourceRigType, !rigType.isEmpty, settings.rigType != .disabled else {
                return nil
            }
            let animations = try document.animations()
            let matching = animations.filter { FishIdleCopyReceipt.supportsClipType($0.type, rigType: rigType) }
            if format == .fbx, matching.isEmpty {
                let artifact = try await geometry.encode(archive: archive, format: .fbxTextured)
                let note = "The FBX has no rig, because the model has no animation for it. GLB can hold the rig alone."
                return DocumentExportArtifact(
                    bytes: artifact.bytes,
                    warning: [artifact.warning, note].filter { !$0.isEmpty }.joined(separator: " "))
            }
            guard settings.rigType != nil else { throw EditorModelExportError.unknownRig(rigType) }
            guard matching.count <= 128 else { throw EditorModelExportError.tooManyAnimations(matching.count) }
            let bytes = try await ExperimentalFishIdleFbxService().encode(
                rig: GeneratedRigPreviewRequest(archive: archive, settings: settings), animations: matching,
                limits: Self.limits, format: format)
            return DocumentExportArtifact(bytes: bytes, warning: Self.omissionNote(animations, rigType: rigType))
        }

        /// Name clips made for a different rig, because the file cannot hold them.
        static func omissionNote(_ animations: [DocumentAnimation], rigType: String) -> String {
            let omitted = animations.filter { !FishIdleCopyReceipt.supportsClipType($0.type, rigType: rigType) }
            guard let first = omitted.first else { return "" }
            let name = first.name.flatMap { $0.isEmpty ? nil : $0 } ?? first.type ?? first.id
            let others = omitted.count == 1 ? "" : " and \(omitted.count - 1) more"
            return "Left out animations that do not fit the \(rigType) rig: \(name.prefix(200))\(others)."
        }
    #endif
}
