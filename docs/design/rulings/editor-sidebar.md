---
id: editor-sidebar
noun: Sidebar
status: ruled
owner: system
cells:
  macos: "Opening a group shows its children and a path back, without changing the document."
assertions:
  - kind: unit-test
    ref: "ComponentGroupBrowseTests.testPrimaryActivationBrowsesFromTheFullTreeAndRetiresOldRows"
    platform: macos
---

In the @component:editor-sidebar, opening a row in @screen:editor.sidebar#components browses into that group. Browsing is a view change: it adds no undo step. Rows kept from before a move stop working.
