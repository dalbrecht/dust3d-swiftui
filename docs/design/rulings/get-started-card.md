---
id: get-started-card
noun: Get Started card
status: ruled
owner: system
cells:
  macos: "Shown only over an empty document that loaded; its buttons change nothing until the work is committed."
assertions:
  - kind: unit-test
    ref: "EditorGetStartedTests.testOnlyAcceptedEmptySourceAdmitsTheCardAndRetainedActions"
    platform: macos
  - kind: unit-test
    ref: "EditorGetStartedTests.testOpenComposeAndDrawFirstNodeDoNotWriteBeforeCommit"
    platform: macos
---

The @component:get-started-card on @screen:editor.main~get-started goes away when a document fails to load, has a reference image or has any content. Draw First Node (@screen:editor.main#draw-first-node), Compose Reference Image and Open Document leave the file and the undo history untouched.
