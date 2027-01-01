import Dust3DDocument
import Dust3DKit
import Foundation

enum PartModelError: Error, Equatable, LocalizedError {
    case invalidFile
    case tooLarge
    case noGeometry

    var errorDescription: String? {
        switch self {
        case .invalidFile: "Choose a regular GLB file on this Mac."
        case .tooLarge: "GLB files must be at most 32 MiB."
        case .noGeometry: "The GLB file contains no geometry to place on the part."
        }
    }
}

/// The store presents this with its own wording for document errors.
struct PartModelImportError: Error {
    let fileName: String
    let cause: any Error
}

protocol PartModelServing: Sendable {
    func importModel(url: URL) async throws -> Data
}

/// Reads one GLB and checks that the engine can draw it before the document changes.
actor PartModelService: PartModelServing {
    private static let maximumBytes = 32 * 1024 * 1024

    func importModel(url: URL) throws -> Data {
        try Task.checkCancellation()
        do {
            let glb = try read(url)
            try Task.checkCancellation()
            try Self.validate(glb)
            try Task.checkCancellation()
            return glb
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw PartModelImportError(fileName: url.lastPathComponent, cause: error)
        }
    }

    private func read(_ url: URL) throws -> Data {
        guard url.isFileURL else { throw PartModelError.invalidFile }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let properties = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard properties.isRegularFile == true else { throw PartModelError.invalidFile }
        guard let size = properties.fileSize, size <= Self.maximumBytes else { throw PartModelError.tooLarge }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var glb = Data()
        // Read at most one byte beyond the limit to detect growth after the size check.
        while glb.count <= Self.maximumBytes {
            try Task.checkCancellation()
            let remaining = Self.maximumBytes + 1 - glb.count
            let chunk = try handle.read(upToCount: min(64 * 1024, remaining)) ?? Data()
            if chunk.isEmpty { break }
            glb.append(chunk)
        }
        guard glb.count <= Self.maximumBytes else { throw PartModelError.tooLarge }
        return glb
    }

    /// Place the model on a plain two-node part, so unrelated problems in the open document cannot reject it.
    static func validate(_ glb: Data) throws {
        let part = "{aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa}"
        let nodes = ["{11111111-1111-4111-8111-111111111111}", "{22222222-2222-4222-8222-222222222222}"]
        let commands: [DocumentCommand] = [
            .addNode(
                id: nodes[0], partID: part, componentID: "{cccccccc-cccc-4ccc-8ccc-cccccccccccc}",
                position: .init(x: 0.5, y: 0.2, z: 0.5), radius: 0.15),
            .addNode(
                id: nodes[1], partID: part, componentID: nil,
                position: .init(x: 0.5, y: 0.8, z: 0.5), radius: 0.15),
            .addEdge(id: "{33333333-3333-4333-8333-333333333333}", from: nodes[0], to: nodes[1]),
            .importPartModel(id: part, modelID: "{44444444-4444-4444-8444-444444444444}", glb: glb),
        ]
        let probe = try commands.reduce(Dust3DDocument(data: Dust3DDocument.emptyArchive())) { try $0.applying($1) }
        guard try ImportedMaterialRenderLoader.loadIfPresent(data: probe.encoded()) != nil else {
            throw PartModelError.noGeometry
        }
    }
}
