---
id: status-strip
noun: Status strip
status: ruled
owner: system
cells:
  macos: "A full-width row that says what went wrong in the original words, next to its recovery action."
assertions:
  - kind: unit-test
    ref: "EditorPreviewSessionStoreTests.testGenerationFailureKeepsLastMeshAndRetrySeparatesCacheIssue"
    platform: macos
  - kind: unit-test
    ref: "PreviewDiagnosticNoticeRenderingTests.testOptionalDiagnosticsRenderAtPreviewWidthInBothAppearances"
    platform: macos
---

When a preview fails, the last good mesh stays up, a @component:status-strip gives the cause, and Retry is offered. Saving still works.
