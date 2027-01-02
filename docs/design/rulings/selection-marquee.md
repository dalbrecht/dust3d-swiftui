---
id: selection-marquee
noun: Selection marquee
status: ruled
owner: system
cells:
  macos: "Dashed rectangle or lasso while dragging; letting go commits once, losing focus cancels it."
assertions:
  - kind: unit-test
    ref: "GraphSelectionSubtractionStoreTests.testNativeLassoUsesPressModifiersAndInvalidationRetiresThePath"
    platform: macos
---

A @component:selection-marquee uses the modifier keys held when the drag began, not the ones held when it ends. If the canvas loses focus mid-drag, the path goes away and nothing is selected.
