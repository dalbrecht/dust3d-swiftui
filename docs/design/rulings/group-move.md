---
id: group-move
noun: Moving into a group
status: ruled
owner: system
cells:
  macos: "Dropping rows on a group asks first, then moves them together as one undo step."
assertions:
  - kind: unit-test
    ref: "ComponentGroupDropConfirmationTests.testGroupDropStagesThenMovesExactBlockWithOneUndo"
    platform: macos
---

Dropping on a group in @screen:editor.sidebar#components sets @screen:editor.sidebar~confirming-move and changes nothing until it is confirmed. Starboard warns that drag is the only way to reach this confirmation. That is true of the sidebar; Move to Parent on @screen:inspector.component does the same job without a drag.
