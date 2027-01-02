---
id: bring-in-dust3d-nodes
title: Bring in Dust3D nodes
status: shipped
actors: [modeler]
entry: editor.menu-bar
---

**Goal:** reuse node data copied out of the original Dust3D.

---

```starboard-flow
@editor.menu-bar
  #edit-items -> @files.paste-xml

@files.paste-xml
  #open -> @editor.main
```

---

1. Choose Paste Nodes from Dust3D XML File in @editor.menu-bar#edit-items.
2. Pick the file in @files.paste-xml#files and press @files.paste-xml#open.
3. The nodes land on @editor.main#canvas as one undo step.
