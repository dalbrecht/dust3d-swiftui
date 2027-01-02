---
id: shape-a-part
title: Shape a part
status: shipped
actors: [modeler]
entry: editor.sidebar
---

**Goal:** give a part its role, cross-section and material.

---

```starboard-flow
@editor.sidebar
  #parts -> @inspector.part

@inspector.part
  #import-model -> @files.import-model

@files.import-model
  #open -> @inspector.part
```

---

1. Select the part in @editor.sidebar#parts.
2. Choose what it does in the mesh with @inspector.part#role.
3. Round, chamfer or subdivide it under @inspector.part#shape, and pick an outline with @inspector.part#preset.
4. To use a finished model in place of the tube, choose @inspector.part#import-model and pick the GLB in @files.import-model#files.
5. Set @inspector.part#metallic, @inspector.part#roughness and @inspector.part#glow. Each applied value is one undo step.
