---
id: rig-a-model
title: Rig a model
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** say which bone moves each edge and check the generated skeleton.

---

```starboard-flow
@editor.main
  #bone-edges   -> @rig.settings
  #preview-mode -> @rig.generated-rest

@rig.settings
  #generated -> @rig.generated-rest
```

---

1. Choose a template in @rig.settings#template.
2. Turn on @editor.main#bone-edges and pick edges on the canvas.
3. Choose a bone in @rig.settings#bones or @rig.settings#diagram and press @rig.settings#assign.
4. Use @rig.settings#select-unassigned to find the edges still without a bone.
5. Open @editor.main#preview-mode on Generated Rest. Pick a joint in @rig.generated-rest#joint to see its weights. Nothing there changes the document.
