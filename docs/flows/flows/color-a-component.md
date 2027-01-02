---
id: color-a-component
title: Color and wrap components
status: shipped
actors: [modeler]
entry: editor.sidebar
---

**Goal:** give components color, texture, stitching or a wrapped surface.

---

```starboard-flow
@editor.sidebar
  #components -> @inspector.component

@inspector.component
  #import-image   -> @files.import-texture
  #clear-wrapping -> @inspector.clear-wrapping

@files.import-texture
  #open -> @inspector.component

@inspector.clear-wrapping
  #clear -> @inspector.component

@editor.main
  #selected -> @inspector.components

@inspector.components
  #clear-wrapping -> @inspector.clear-wrapping
```

---

1. Select a component in @editor.sidebar#components.
2. Type a color in @inspector.component#color-value/value, try it with @inspector.component#preview-color, then apply it.
3. For a picture instead, choose @inspector.component#import-image and pick a file in @files.import-texture#files.
4. On a group, pick Skin or Cloth in @inspector.component#wrap-mode.
5. To undo all of that wrapping, choose @inspector.component#clear-wrapping and confirm with @inspector.clear-wrapping#clear.
6. With several components selected, @inspector.components#colors and @inspector.components#mesh change them together.
