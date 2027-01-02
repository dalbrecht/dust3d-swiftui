---
id: generated-rest
noun: Generated rest retry
status: ruled
owner: system
cells:
  macos: "A failed rig preview keeps its original cause; a retry from an old attempt does nothing."
assertions:
  - kind: unit-test
    ref: "GeneratedRigPreviewSessionTests.testGenerationRetryRejectsObsoleteEpochAndPreservesOriginalError"
    platform: macos
---

On @screen:rig.generated-rest~failed the message includes the underlying reason, and @screen:rig.generated-rest#retry starts one new attempt.
