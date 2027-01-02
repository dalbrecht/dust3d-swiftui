---
id: canvas-keys
noun: Canvas keys
status: ruled
owner: system
cells:
  macos: "Single-letter canvas keys act only without modifiers, and never while text is being edited."
assertions:
  - kind: unit-test
    ref: "CanvasAddModeKeyTests.testModifiedKeysAndUnrelatedTextFallThrough"
    platform: macos
  - kind: unit-test
    ref: "GraphDeleteFocusTests.testEitherTextFocusSignalBlocksGraphDelete"
    platform: macos
  - kind: unit-test
    ref: "SelectionPropertiesTests.testSpaceKeyIsBareAndRepeatDoesNotPresentAgain"
    platform: macos
---

A, Delete and Space on @screen:editor.main#canvas belong to the canvas. Delete in a text field deletes text, and holding Space opens @screen:editor.component-properties once.
