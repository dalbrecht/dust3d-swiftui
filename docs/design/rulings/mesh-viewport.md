---
id: mesh-viewport
noun: Mesh viewport
status: ruled
owner: system
cells:
  macos: "Bare arrow and F keys move the camera; keys with modifiers pass to the menus."
assertions:
  - kind: unit-test
    ref: "MeshViewportKeyboardTests.testPreviewConsumesUnmodifiedArrowAndFitKeys"
    platform: macos
  - kind: unit-test
    ref: "MeshViewportKeyboardTests.testModifiedAndUnrelatedKeysReachTheNextResponderWithoutChangingTheCamera"
    platform: macos
---

Every @component:mesh-viewport answers the same keys, in the editor at @screen:editor.main#viewport and in the viewer at @screen:viewer.main.
