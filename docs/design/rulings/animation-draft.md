---
id: animation-draft
noun: New animation
status: ruled
owner: system
cells:
  macos: "Create saves exactly the values on show, once, and can no longer be cancelled after it starts."
assertions:
  - kind: unit-test
    ref: "EditorAnimationAuthoringWorkflowTests.testCreationCommitsDisplayedDefaultsOnceAndCannotBeCancelledAfterAdmission"
    platform: macos
---

On @screen:animation.edit the defaults a person sees are the values that @screen:animation.edit#commit stores.
