---
id: canvas-hover
noun: Canvas hover
status: ruled
owner: system
cells:
  macos: "A node can be picked anywhere inside its visible ring, in Front and in Side."
assertions:
  - kind: unit-test
    ref: "CanvasGraphHoverTests.testVisibleOutlineOutsideCenterAffordanceHoversInBothProfiles"
    platform: macos
  - kind: unit-test
    ref: "CanvasGraphHoverTests.testHiddenNodesAndTheirEdgesDoNotHover"
    platform: macos
---

On @screen:editor.main#canvas what you can see is what you can pick. Hidden nodes and their edges never take the pointer.
