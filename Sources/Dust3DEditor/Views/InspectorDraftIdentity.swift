import Dust3DEditorModel
import Foundation

/// The identity of inspector fields that hold unapplied drafts.
///
/// It omits the document revision and constraints, so an unrelated edit keeps a half-typed value. Drafts still go when
/// the document, selection or edited components change. Actions must capture a current edit target of their own.
struct InspectorDraftIdentity: Hashable {
    private let document: UUID
    private let selection: Int
    private let components: [Data]

    init(snapshot: EditorSnapshot, componentIDs: [String]) {
        document = snapshot.documentIdentity
        selection = snapshot.selectionRevision
        components = componentIDs.map { Data($0.utf8) }
    }
}
