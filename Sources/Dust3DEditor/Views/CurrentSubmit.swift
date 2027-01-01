import SwiftUI

extension View {
    /// Keep a focused text field usable when another edit lands before Return.
    ///
    /// A focused field can keep the submit handler it had before that edit. The handler holds an outdated edit
    /// target, so the store ignores Return without an error. The inspectors also disable their controls while an edit
    /// runs, which takes focus from the field. This submits with the action from the latest view update and stays
    /// enabled while `editorIsWorking` is set. Apply it directly to the text field.
    @MainActor func onCurrentSubmit(_ action: @escaping @MainActor () -> Void) -> some View {
        modifier(CurrentSubmitModifier(action: action))
    }
}

extension EnvironmentValues {
    /// Whether an edit is running, set by the inspector that disables its controls for it.
    var editorIsWorking: Bool {
        get { self[EditorIsWorkingKey.self] }
        set { self[EditorIsWorkingKey.self] = newValue }
    }
}

private struct EditorIsWorkingKey: EnvironmentKey {
    static let defaultValue = false
}

@MainActor private final class CurrentSubmitState {
    var run: @MainActor () -> Void = {}
    var isEnabledWhileWorking = false

    /// Release focus when the field's own edit runs, so Undo reaches the document afterwards.
    func submit() {
        isEnabledWhileWorking = false
        run()
    }
}

@MainActor private struct CurrentSubmitModifier: ViewModifier {
    let action: @MainActor () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.editorIsWorking) private var isWorking
    @State private var current = CurrentSubmitState()

    func body(content: Content) -> some View {
        current.run = action
        if !isWorking { current.isEnabledWhileWorking = isEnabled }
        let field = content.onSubmit { [current] in current.submit() }
        return field.environment(\.isEnabled, isWorking ? current.isEnabledWhileWorking : isEnabled)
    }
}
