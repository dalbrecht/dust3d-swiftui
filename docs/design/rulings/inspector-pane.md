---
id: inspector-pane
noun: Inspector
status: ruled
owner: system
cells:
  macos: "A right pane that renders in the full editor window even with nothing selected."
assertions:
  - kind: unit-test
    ref: "EditorInspectorLayoutRenderingTests.testEmptyProductionEditorRendersNativeInspectorWithoutOpeningAProductApp"
    platform: macos
  - kind: unit-test
    ref: "InspectorVisibilityRenderingTests.testVisibilityControlsRenderBothStatesInLightAndDark"
    platform: macos
---

The @component:inspector-pane shows @screen:inspector.empty until something is selected, then the inspector for that selection. The assertions prove that the empty pane and the part visibility controls render (the controls in light and dark). They do not judge the layout.
