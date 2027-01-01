import Foundation

/// Files the animated model writer can produce.
enum AnimatedModelFormat: String, Sendable, CaseIterable {
    case fbx, glb

    /// The first bytes of every valid file: a signature and the format version.
    var header: Data {
        switch self {
        case .fbx: Data("Kaydara FBX Binary  \0\u{1a}\0".utf8) + Data([0xe8, 0x1c, 0, 0])
        case .glb: Data("glTF".utf8) + Data([2, 0, 0, 0])
        }
    }

    /// FBX needs at least one clip. GLB can hold a rig in its rest pose.
    var clipCounts: ClosedRange<Int> { self == .fbx ? 1...128 : 0...128 }
}

enum FishIdleFbxCopy {
    static func outputBudget(_ limits: FishIdleCopyLimits) -> Int {
        min(limits.nativeBytes, limits.swiftBytes, limits.combinedBytes / 2, 256 * 1024 * 1024)
    }

    static func copy(
        byteCount: Int, limits: FishIdleCopyLimits, format: AnimatedModelFormat = .fbx, read: (Int) throws -> Data
    ) throws -> Data {
        try Task.checkCancellation()
        guard byteCount <= outputBudget(limits) else { throw FishIdleCopyError.payloadLimit }
        let header = format.header
        guard byteCount > header.count else { throw FishIdleCopyError.nativeReceipt }
        let bytes = try read(byteCount)
        try Task.checkCancellation()
        guard bytes.count == byteCount, bytes.starts(with: header) else { throw FishIdleCopyError.nativeReceipt }
        return bytes
    }
}
