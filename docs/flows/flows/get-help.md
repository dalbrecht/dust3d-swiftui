---
id: get-help
title: Find a shortcut or report a problem
status: shipped
actors: [modeler]
entry: editor.menu-bar
---

**Goal:** look up a key, or collect what a bug report needs.

---

```starboard-flow
@editor.menu-bar
  #help-items   -> @support.shortcuts
  #help-items   -> @support.build-diagnostics
  #window-items -> @support.session-log
  #app-items    -> @support.about

@support.session-log
  #save -> @support.save-log

@support.save-log
  #save -> @support.session-log
```

---

1. Open Keyboard Shortcuts from @editor.menu-bar#help-items and type an action or a key in @support.shortcuts#search.
2. For a bug report, open Build Diagnostics and copy the values in @support.build-diagnostics#identity.
3. Open Session Log from @editor.menu-bar#window-items and press @support.session-log#save. Choose a place in @support.save-log#save.
4. @support.about#credits shows the license and the original Dust3D credits.
