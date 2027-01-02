---
id: node-marker
noun: Node marker
status: ruled
owner: system
cells:
  macos: "Solid center plus a ring that follows the node radius; hovered and selected rings are heavier and never touch the center."
assertions:
  - kind: unit-test
    ref: "CanvasNodeMarkerGeometryTests.testSmallestHoveredRingClearsTheOpaqueCenter"
    platform: macos
  - kind: unit-test
    ref: "CanvasNodeMarkerGeometryTests.testNormalAndLargeDiametersRetainTheirOutlineSizes"
    platform: macos
---

A @component:node-marker on @screen:editor.main#canvas is @token:node-marker-center wide at its center, with a ring of @token:node-marker-ring, @token:node-marker-ring-selected or @token:node-marker-ring-hovered around it. However small the radius, the hovered ring stays outside the opaque center.
