import XCTest

@testable import Dust3DEditor

@MainActor
final class EditorCommandsTests: XCTestCase {
    /// A window publishes new actions each time it updates. An app that reads them rebuilds the window each time, which
    /// publishes again without end (#717).
    func testOnlyTheMenusReadTheFocusedWindow() {
        func focusedValues(in value: Any) -> Int {
            Mirror(reflecting: value).children.count {
                String(describing: type(of: $0.value)).hasPrefix("FocusedValue<")
            }
        }
        XCTAssertEqual(focusedValues(in: Dust3DEditorApp()), 0)
        let commands = EditorCommands(
            applicationName: "Mote3D", pasteboard: EditorPasteboard(), replayWindows: WorkflowReplayWindows(),
            nativeUndoCommands: NativeUndoCommandState())
        XCTAssertGreaterThan(focusedValues(in: commands), 0)
    }
}
