---
id: shape-nodes
title: Shape nodes and edges
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** place, size and connect nodes exactly.

---

```starboard-flow
@editor.main
  #inspector-section -> @inspector.empty
  #selected          -> @inspector.node
  #selected          -> @inspector.nodes
  #selected          -> @inspector.edge
  #selected          -> @inspector.graph
```

---

1. With nothing selected, @inspector.empty#placement places nodes from the keyboard and @inspector.empty#origin sets the document origin.
2. Click a node on @editor.main#canvas. Type its position and radius in @inspector.node#geometry and press @inspector.node#apply.
3. Drag around several nodes, then move or scale them with @inspector.nodes#transform/move and @inspector.nodes#transform/scale.
4. Click an edge to split it with @inspector.edge#midpoint or turn it with @inspector.edge#reverse.
5. With nodes and edges selected together, @inspector.graph#reverse acts on the edges only.
