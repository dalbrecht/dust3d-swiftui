---
id: bone-diagram
noun: Bone diagram
status: ruled
owner: system
cells:
  macos: "Front and Side fit the whole skeleton upright; the chosen bone is matched by exact name."
assertions:
  - kind: unit-test
    ref: "RigTemplateDiagramLayoutTests.testFrontAndSideFitAndPreserveTheAuthoredVerticalDirection"
    platform: macos
  - kind: unit-test
    ref: "RigTemplateDiagramLayoutTests.testHighlightUsesExactNamesAndInvalidViewportProducesNoLines"
    platform: macos
---

The @component:bone-diagram on @screen:rig.settings#diagram draws every template bone inside its frame, with the chosen bone in @token:bone-diagram-chosen.
