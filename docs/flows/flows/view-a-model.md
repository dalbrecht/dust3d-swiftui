---
id: view-a-model
title: View a model
status: shipped
actors: [viewer]
entry: viewer.main
---

**Goal:** look at a .ds3 model without being able to change it.

---

```starboard-flow
@viewer.main
  #open-document -> @viewer.open

@viewer.open
  #open -> @viewer.main

@viewer.menu-bar
  #view-items -> @viewer.main
  #file-items -> @viewer.open
  #help-items -> @support.build-diagnostics
```

---

1. Choose @viewer.main#open-document, or drop a .ds3 file on the window.
2. Pick the model in @viewer.open#documents. @viewer.main#cancel-opening stops a long one.
3. Drag @viewer.main#viewport to orbit, or use the camera commands in @viewer.menu-bar#view-items.
4. If a file cannot be read, @viewer.main#error-message says why and @viewer.main#try-again reads it again.
