---
id: edge-line
noun: Edge line
status: ruled
owner: system
cells:
  macos: "A line between two nodes that hovers by distance, yielding to a nearer node center."
assertions:
  - kind: unit-test
    ref: "CanvasGraphHoverTests.testOverlappingOutlinesRankNodeCentersAndCloserTaperedEdge"
    platform: macos
---

Where outlines overlap on @screen:editor.main#canvas, the closer of a node center and a @component:edge-line takes the pointer, so an edge between two large nodes can still be picked.
