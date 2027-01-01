import SwiftUI

extension View {
    /// Submit with the action from the latest view update.
    ///
    /// A focused text field can keep the handler it had before another edit. That handler holds an outdated edit
    /// target, so the store ignores Return without an error. Use this wherever a submit action captures a target.
    @MainActor func onCurrentSubmit(_ action: @escaping @MainActor () -> Void) -> some View {
        modifier(CurrentSubmitModifier(action: action))
    }
}

@MainActor private final class CurrentSubmitAction {
    var run: @MainActor () -> Void = {}
}

@MainActor private struct CurrentSubmitModifier: ViewModifier {
    let action: @MainActor () -> Void
    @State private var current = CurrentSubmitAction()

    func body(content: Content) -> some View {
        current.run = action
        return content.onSubmit { [current] in current.run() }
    }
}
