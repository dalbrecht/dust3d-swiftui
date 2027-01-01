import SwiftUI

extension View {
    /// Keep a focused text field usable when another edit lands before Return.
    ///
    /// A focused field can keep the submit handler it had before that edit. The handler holds an outdated edit
    /// target, so the store ignores Return without an error. The inspectors also disable their controls while an edit
    /// runs, which takes focus from the field. This submits with the action from the latest view update, stays enabled
    /// while another edit runs, and holds a Return pressed during that edit until the store can accept it.
    ///
    /// Apply it directly to the text field. The inspector must put its `EditorStore` in the environment.
    @MainActor func onCurrentSubmit(_ action: @escaping @MainActor () -> Void) -> some View {
        modifier(CurrentSubmitModifier(action: action))
    }
}

/// The document and selection that a held Return belongs to.
private struct SubmitScope: Equatable {
    let document: UUID?
    let selection: Int?

    @MainActor init(store: EditorStore?) {
        document = store?.snapshot?.documentIdentity
        selection = store?.snapshot?.selectionRevision
    }
}

@MainActor private final class CurrentSubmitState {
    var run: @MainActor () -> Void = {}
    var isEnabledWhileWorking = false
}

@MainActor private struct CurrentSubmitModifier: ViewModifier {
    let action: @MainActor () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(EditorStore.self) private var store: EditorStore?
    @State private var current = CurrentSubmitState()
    @State private var held: SubmitScope?

    func body(content: Content) -> some View {
        let isWorking = store?.isWorking == true
        current.run = action
        if !isWorking { current.isEnabledWhileWorking = isEnabled }
        let staysEnabled = isWorking ? current.isEnabledWhileWorking && held == nil : isEnabled
        let field = content.onSubmit { submit() }.onChange(of: isWorking) { _, _ in submitHeld() }
        return field.environment(\.isEnabled, staysEnabled)
    }

    private func submit() {
        if store?.isWorking == true {
            held = SubmitScope(store: store)
            return
        }
        // Release focus while the field's own edit runs, so Undo reaches the document afterwards.
        current.isEnabledWhileWorking = false
        current.run()
    }

    /// Submit a held Return once, unless the inspector now shows another selection or document.
    private func submitHeld() {
        guard let scope = held, store?.isWorking != true else { return }
        held = nil
        if scope == SubmitScope(store: store) { submit() }
    }
}
