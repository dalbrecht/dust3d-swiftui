import CoreGraphics
import Dust3DDocument
import Dust3DEditorModel
import Dust3DKit
import Foundation
import Observation
import os

/// Sidebar pictures of components. They never change the document and may trail the latest edit.
@MainActor @Observable
final class ComponentPictures {
    /// A changed request cancels the previous one through the sidebar's task.
    struct Request: Equatable {
        let documentIdentity: UUID?
        let preview: DocumentPreviewIdentity?
        let isPreviewBusy: Bool

        @MainActor init(store: EditorStore) {
            documentIdentity = store.snapshot?.documentIdentity
            preview = store.snapshot?.previewIdentity
            isPreviewBusy = store.isGenerating || store.isUpdatingMaterials
        }
    }

    /// Pixels for a 28-point picture on a 2x display.
    static let pixelSide = 56
    private static let logger = Logger(subsystem: "com.dalbrecht.mote3d", category: "component-pictures")

    private(set) var images: [String: CGImage] = [:]
    @ObservationIgnored private var documentIdentity: UUID?
    @ObservationIgnored private var finished: DocumentPreviewIdentity?
    @ObservationIgnored private let service: any ComponentPictureServing
    @ObservationIgnored private let delay: Duration

    init(service: any ComponentPictureServing = ComponentPictureService(), delay: Duration = .milliseconds(500)) {
        self.service = service
        self.delay = delay
    }

    /// Redraw after the main preview settles. The engine serves one generation at a time,
    /// so the delay keeps pictures behind a run of quick edits.
    func refresh(_ snapshot: EditorSnapshot?, isPreviewBusy: Bool) async {
        if snapshot?.documentIdentity != documentIdentity {
            documentIdentity = snapshot?.documentIdentity
            finished = nil
            images = [:]
        }
        guard let snapshot, !isPreviewBusy, finished != snapshot.previewIdentity else { return }
        do {
            try await Task.sleep(for: delay)
            // The engine accepts only complete component identities and rejects the whole batch otherwise.
            let ids = snapshot.componentTree.rows.map(\.id).filter { [36, 38].contains($0.utf8.count) }
            let pictures = try await service.pictures(
                data: snapshot.document.encoded(), componentIDs: ids, side: Self.pixelSide)
            guard !Task.isCancelled, documentIdentity == snapshot.documentIdentity else { return }
            images = pictures.compactMapValues { $0.makeCGImage() }
        } catch {
            guard !Task.isCancelled, documentIdentity == snapshot.documentIdentity else { return }
            // Symbols are better than pictures of an older model.
            images = [:]
            Self.logger.error("Component pictures failed: \(error.localizedDescription, privacy: .private)")
        }
        finished = snapshot.previewIdentity
    }
}
