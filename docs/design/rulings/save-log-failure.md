---
id: save-log-failure
noun: Saving the session log
status: ruled
owner: system
cells:
  macos: "A failed save shows its cause; cancelling the panel shows nothing."
assertions:
  - kind: unit-test
    ref: "EditorSessionDiagnosticsTests.testSaveLogFeedbackPreservesTheFailureAndIgnoresCancellation"
    platform: macos
---

From @screen:support.session-log through @screen:support.save-log.
