---
id: animate-a-model
title: Animate a model
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** add an animation, tune it and play it.

---

```starboard-flow
@editor.main
  #animations -> @animation.list

@animation.list
  #new         -> @animation.edit
  #change-type -> @animation.edit
  #parameters  -> @animation.edit
  #export-wav  -> @files.export
  #export-glb  -> @files.export

@animation.edit
  #commit -> @animation.list
  #cancel -> @animation.list

@files.export
  #export -> @editor.main
```

---

1. Choose @editor.main#animations.
2. Choose @animation.list#new, pick a type in @animation.edit#stored-type and press @animation.edit#commit.
3. Select the animation and press @animation.list#play. Drag @animation.list#frame to hold one pose.
4. Change its timing with @animation.list#parameters. The draft in @animation.edit#timing is saved only by @animation.edit#commit.
5. Save its sound with @animation.list#export-wav, or the whole animated model with @animation.list#export-glb.
