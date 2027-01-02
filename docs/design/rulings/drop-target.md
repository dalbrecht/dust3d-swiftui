---
id: drop-target
noun: Drop target
status: ruled
owner: system
cells:
  macos: "Accent outline while a file is over the window; images are taken as references only on an empty canvas."
assertions:
  - kind: unit-test
    ref: "EditorDocumentDropTests.testCanvasDropPrefersReferenceImagesOnlyOnTheEmptyCanvas"
    platform: macos
---

The @component:drop-target on @screen:editor.main offers to open a document. One or two images become Front and Side sources for @screen:reference.compose, but only while the canvas is empty. The assertion covers what a drop does; the outline itself is checked by eye.
