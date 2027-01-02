---
id: spoken-errors
noun: Spoken errors
status: ruled
owner: split
cells:
  macos: "VoiceOver speaks an error once, only for the window in use."
assertions:
  - kind: unit-test
    ref: "EditorErrorAnnouncementTests.testOnlyActiveDocumentErrorsWithoutAnExportAnnouncementAreSpoken"
    platform: macos
  - kind: unit-test
    ref: "ViewerErrorAnnouncementTests.testOnlyNewVisibleErrorsSpeakWhileTheirViewerWindowIsActive"
    platform: macos
  - kind: unit-test
    ref: "ReferenceCompositionErrorAnnouncementTests.testOnlyNewErrorsInTheActiveSheetAreAnnounced"
    platform: macos
---

macOS owns the speech. Mote3D decides what is worth saying on @screen:editor.main, @screen:viewer.main and @screen:reference.compose, and does not repeat an error that the export status has already spoken.
