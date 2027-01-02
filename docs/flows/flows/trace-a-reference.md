---
id: trace-a-reference
title: Trace a reference image
status: shipped
actors: [modeler]
entry: editor.main
---

**Goal:** put a front and side picture behind the canvas to draw over.

---

```starboard-flow
@editor.main
  #compose   -> @reference.compose
  #reference -> @reference.controls

@reference.compose
  #import-front -> @reference.import
  #import-side  -> @reference.import
  #apply        -> @editor.main

@reference.controls
  #menu -> @reference.import
  #drop -> @reference.compose

@reference.import
  #open -> @editor.main

@reference.import-source
  #open -> @reference.compose
```

---

1. Choose @editor.main#compose, or drop one or two images on the empty canvas.
2. Import each picture with @reference.compose#import-front and @reference.compose#import-side, choosing the file in @reference.import-source#files.
3. Drag over @reference.compose#front-crop and @reference.compose#side-crop to crop them. @reference.compose#composed-image shows the result.
4. Turn on @reference.compose#set-origin to center the document on the two profiles, then press @reference.compose#apply. It is one undo step.
5. A finished turnaround image needs no cropping: bring it in from @reference.controls#menu and pick it in @reference.import#files.
6. Later, fade or hide the picture with @reference.controls#opacity and @reference.controls#show.
