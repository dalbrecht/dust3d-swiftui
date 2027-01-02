---
id: bone-assignment
noun: Assigning bones
status: ruled
owner: system
cells:
  macos: "Assigning a bone to the selected edges is one undo step and keeps the selection."
assertions:
  - kind: unit-test
    ref: "EdgeBoneAssignmentStoreTests.testFactoryAssignClearNoopOriginalErrorsAndExactUndoPreservePreviewAndOtherWindow"
    platform: macos
---

From @screen:rig.settings#assign. Another window on a different document is not affected.
