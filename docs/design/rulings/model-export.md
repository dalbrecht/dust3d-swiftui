---
id: model-export
noun: Exporting a model
status: ruled
owner: system
cells:
  macos: "Exports the document as it was when the export began, to the chosen place, leaving the source file alone."
assertions:
  - kind: unit-test
    ref: "EditorGeometryExportWorkflowTests.testShouldExportCapturedDocumentThroughChosenDestinationAndPreserveSource"
    platform: macos
  - kind: unit-test
    ref: "EditorGeometryExportWorkflowTests.testEscapeCannotCancelAReplacementExport"
    platform: macos
---

From @screen:files.export#export. One export runs at a time in a window, and cancelling an old one cannot stop a newer one.
