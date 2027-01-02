---
id: reference-apply
noun: Applying a reference image
status: ruled
owner: system
cells:
  macos: "Apply writes the composed image and origin in one undo step; a stale sheet is refused with an error."
assertions:
  - kind: unit-test
    ref: "ReferenceCompositionStoreTests.testApplyCompletionPreviewUndoStaleAndStoppedTargets"
    platform: macos
---

Apply on @screen:reference.compose#apply either does all of its work or none of it.
