---
id: side-by-side
noun: Side by Side canvas
status: ruled
owner: system
cells:
  macos: "Front on the left and Side on the right, always; leaving returns to the profile being edited."
assertions:
  - kind: unit-test
    ref: "CanvasProfileWorkspaceTests.testDualProfileKeepsFixedSlotsAndReturnsToActiveSingleProfile"
    platform: macos
---

@screen:editor.main#side-by-side opens the second profile. On @screen:editor.main~side-by-side the two profiles never swap places when the active one changes.
