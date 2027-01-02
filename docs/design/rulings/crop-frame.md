---
id: crop-frame
noun: Crop frame
status: ruled
owner: system
cells:
  macos: "Draw shows a plain frame, Adjust adds resize handles; drawing the preview never changes the crop."
assertions:
  - kind: unit-test
    ref: "ReferenceCropPreviewRenderingTests.testDrawAndAdjustRenderDistinctLightDarkAndMirroredPreviewsWithoutPublishingACrop"
    platform: macos
---

On @screen:reference.compose the @component:crop-frame looks different in Draw and Adjust, so the tool in use is visible without reading the control.
