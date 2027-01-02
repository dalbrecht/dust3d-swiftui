---
id: export-a-model
title: Export a model
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** get the mesh out as OBJ, FBX or GLB.

---

```starboard-flow
@editor.main
  #export -> @files.export

@files.export
  #export -> @editor.main
```

---

1. Choose a format from @editor.main#export.
2. Name the file in @files.export#name and press @files.export#export.
3. @editor.main#export-progress shows the work. @editor.main#cancel-export stops it and writes nothing.
4. When it is done, @editor.main#show-in-finder reveals the file. Edits made meanwhile are not in the export.
