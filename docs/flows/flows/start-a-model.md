---
id: start-a-model
title: Start a model
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** go from an empty document to a first mesh, and keep it.

---

```starboard-flow
@editor.main
  #open-document -> @files.open
  #save          -> @files.save

@files.open
  #open -> @editor.main

@files.save
  #save -> @editor.main
```

---

1. A new document shows the card at @editor.main#get-started over an empty canvas.
2. Choose @editor.main#draw-first-node, then click on the canvas. Each click adds a node joined to the last.
3. To carry on with an older model instead, choose @editor.main#open-document and pick it in @files.open#documents.
4. The mesh appears in @editor.main#viewport as soon as the nodes make one. If an edit cannot be meshed, the last valid mesh stays and @editor.main#preview-notice says so.
5. Choose @editor.main#save, name the document in @files.save#name and press @files.save#save.
