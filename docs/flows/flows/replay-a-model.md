---
id: replay-a-model
title: Replay how a model was built
status: shipped
actors: [modeler]
entry: editor.menu-bar
---

**Goal:** watch the steps and branch off one of them.

---

```starboard-flow
@editor.menu-bar
  #window-items -> @replay.main

@replay.main
  #open-step -> @editor.main
```

---

1. Choose Replay Steps in @editor.menu-bar#window-items.
2. Press @replay.main#play, or step with @replay.main#previous and @replay.main#next.
3. @replay.main#stage draws the model at that step and @replay.main#step says what changed.
4. Press @replay.main#open-step to continue from there in a new document. The original does not change.
