---
id: organize-components
title: Organize components
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** group, order and find the pieces of a model.

---

```starboard-flow
@editor.main
  #lists  -> @editor.sidebar
  #canvas -> @editor.component-properties

@editor.sidebar
  #components -> @inspector.component
  #parts      -> @inspector.part
  #nodes      -> @inspector.node
  #edges      -> @inspector.edge

@editor.component-properties
  #done -> @editor.main
```

---

1. Find a node with @editor.sidebar#search-nodes, or select rows in @editor.sidebar#components.
2. Group, reorder or delete the selected rows from @editor.sidebar#component-actions.
3. Drag a row onto a group. Nothing moves until @editor.sidebar#move is pressed; @editor.sidebar#cancel-move leaves the tree as it was.
4. Press Space on @editor.main#canvas to edit the owning component in @editor.component-properties#properties.
